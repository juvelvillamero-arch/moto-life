class_name CircuitRaceManager
extends Node3D
## Phase 4+ Realistic Race Manager for both Motocross (dirt, ramps, berms, hills, mud)
## and Professional Circuit GP (Catmull-Rom smooth asphalt tracks, grooved tire marks,
## continuous red/white kerbs, starting grids, covered grandstands, glazed pit building,
## pedestrian skybridge, sponsor walls, rolling mountains, MultiMesh batched foliage,
## tire wear, brake heat, pit service, and 3 AI opponents).

signal race_state_changed(state_name: String, banner_text: String)
signal race_telemetry(data: Dictionary)
signal race_finished(results: Dictionary)

enum RaceState { IDLE, WAITING_FOR_PLAYERS, COUNTDOWN, RACING, FINISHED }

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var player_bike: MotorcycleController = $PlayerBike
@onready var ai_bike_1: MotorcycleController = $AIBike1
@onready var ai_bike_2: MotorcycleController = $AIBike2
@onready var ai_bike_3: MotorcycleController = $AIBike3
@onready var camera_rig: MotorcycleCamera = $CameraRig
@onready var race_hud: RaceHUD = $RaceHUD

var state: RaceState = RaceState.IDLE
var active_mode: int = RaceSession.RaceMode.MOTOCROSS
var active_layout: int = 0
var total_laps: int = 3
var difficulty: int = 0
var use_tire_wear: bool = true
var use_brake_temp: bool = true

var _world_container: Node3D
var _detail_props_container: Node3D
var _track_points: Array[Vector3] = []
var _track_dirs: Array[Vector3] = []
var _track_widths: Array[float] = []
var _jump_crest_indices: Array[int] = []
var _checkpoint_indices: Array[int] = []
var _checkpoint_visuals: Array[MeshInstance3D] = []

var _racers: Array[Dictionary] = []
var _countdown_timer: float = 0.0
var _countdown_step: int = 0
var _race_elapsed_s: float = 0.0
var _results_sent: bool = false

const AI_META: Array[Dictionary] = [
	{"name": "J. Dela Cruz #24", "lane": -1.8, "primary": Color(0.14, 0.45, 0.88), "accent": Color(0.95, 0.96, 0.98)},
	{"name": "M. Reyes #08", "lane": 0.0, "primary": Color(0.10, 0.68, 0.36), "accent": Color(0.92, 0.80, 0.14)},
	{"name": "K. Bautista #77", "lane": 1.8, "primary": Color(0.84, 0.16, 0.16), "accent": Color(0.12, 0.13, 0.16)},
]


func _ready() -> void:
	_ensure_nodes()
	active_mode = int(RaceSession.active_mode)
	active_layout = RaceSession.selected_layout_index
	total_laps = RaceSession.selected_laps
	difficulty = RaceSession.selected_difficulty
	use_tire_wear = RaceSession.enable_tire_wear
	use_brake_temp = RaceSession.enable_brake_temp

	_rebuild_track()
	_setup_racers()
	GameSettings.settings_changed.connect(_apply_graphics)
	NetworkManager.map_load_progress.connect(_on_mp_map_load_progress)
	NetworkManager.match_countdown_started.connect(_on_mp_countdown_started)
	_apply_graphics()


func _ensure_nodes() -> void:
	if world_env == null:
		world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if sun_light == null:
		sun_light = get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if player_bike == null:
		player_bike = get_node_or_null("PlayerBike") as MotorcycleController
	if ai_bike_1 == null:
		ai_bike_1 = get_node_or_null("AIBike1") as MotorcycleController
	if ai_bike_2 == null:
		ai_bike_2 = get_node_or_null("AIBike2") as MotorcycleController
	if ai_bike_3 == null:
		ai_bike_3 = get_node_or_null("AIBike3") as MotorcycleController
	if camera_rig == null:
		camera_rig = get_node_or_null("CameraRig") as MotorcycleCamera
	if race_hud == null:
		race_hud = get_node_or_null("RaceHUD") as RaceHUD


func _apply_graphics() -> void:
	var preset: int = int(GameSettings.graphics_preset)
	if sun_light:
		sun_light.shadow_enabled = preset != GameSettings.GraphicsPreset.LOW
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if preset == GameSettings.GraphicsPreset.HIGH else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun_light.directional_shadow_max_distance = 140.0 if preset == GameSettings.GraphicsPreset.HIGH else 80.0
	if world_env and world_env.environment:
		var env: Environment = world_env.environment
		env.fog_enabled = preset != GameSettings.GraphicsPreset.LOW
		env.glow_enabled = preset != GameSettings.GraphicsPreset.LOW
		env.glow_intensity = 0.45
		env.ssao_enabled = (preset == GameSettings.GraphicsPreset.HIGH) and not OS.has_feature("mobile")
	if _detail_props_container:
		_detail_props_container.visible = preset != GameSettings.GraphicsPreset.LOW


func get_layout_names(mode: int) -> Array[String]:
	if mode == RaceSession.RaceMode.MOTOCROSS:
		return ["Pampanga Lahar MX Park", "Cordillera Ridge Scramble"]
	return ["Clark International GP", "Batangas Speed Circuit"]


func get_track_points() -> Array[Vector3]:
	return _track_points


func get_jump_marker_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for idx in _jump_crest_indices:
		if idx >= 0 and idx < _track_points.size():
			pts.append(_track_points[idx])
	return pts


func configure_and_preview(mode: int, layout_idx: int, laps: int, diff: int, tire_wear: bool, brake_temp: bool) -> void:
	_ensure_nodes()
	active_mode = mode
	active_layout = layout_idx
	total_laps = clampi(laps, 1, 8)
	difficulty = clampi(diff, 0, 2)
	use_tire_wear = tire_wear
	use_brake_temp = brake_temp

	RaceSession.active_mode = mode as RaceSession.RaceMode
	RaceSession.selected_layout_index = layout_idx
	RaceSession.selected_laps = total_laps
	RaceSession.selected_difficulty = difficulty
	RaceSession.enable_tire_wear = tire_wear
	RaceSession.enable_brake_temp = brake_temp

	_rebuild_track()
	_setup_racers()
	_apply_graphics()


func start_race(mode: int, layout_idx: int, laps: int, diff: int, tire_wear: bool, brake_temp: bool) -> void:
	configure_and_preview(mode, layout_idx, laps, diff, tire_wear, brake_temp)
	_race_elapsed_s = 0.0
	_results_sent = false
	_update_checkpoint_highlights()
	if NetworkManager.is_online_match and not NetworkManager.is_match_countdown_started():
		state = RaceState.WAITING_FOR_PLAYERS
		var counts := NetworkManager.get_map_load_counts()
		race_state_changed.emit("WAITING", _format_waiting_banner(int(counts["loaded"]), int(counts["total"]), counts["waiting_names"]))
		NetworkManager.notify_map_loaded()
	else:
		_begin_grid_countdown()


func _begin_grid_countdown() -> void:
	state = RaceState.COUNTDOWN
	_countdown_timer = 1.0
	_countdown_step = 0
	race_state_changed.emit("COUNTDOWN", "GRID READY — LIGHTS OUT IN 3")


func _format_waiting_banner(loaded_count: int, total_count: int, waiting_names: Array) -> String:
	if waiting_names.is_empty():
		return "ALL RIDERS ON TRACK (%d/%d) — STARTING COUNTDOWN..." % [loaded_count, total_count]
	return "WAITING FOR RIDERS ON TRACK (%d/%d): %s" % [loaded_count, total_count, ", ".join(waiting_names)]


func _on_mp_map_load_progress(loaded_count: int, total_count: int, waiting_names: Array) -> void:
	if state == RaceState.WAITING_FOR_PLAYERS:
		race_state_changed.emit("WAITING", _format_waiting_banner(loaded_count, total_count, waiting_names))


func _on_mp_countdown_started() -> void:
	if state == RaceState.WAITING_FOR_PLAYERS:
		_begin_grid_countdown()


func abort_to_lobby() -> void:
	_ensure_nodes()
	state = RaceState.IDLE
	_race_elapsed_s = 0.0
	_results_sent = false
	_setup_racers()
	race_state_changed.emit("IDLE", "")


func _physics_process(delta: float) -> void:
	if state == RaceState.IDLE:
		_hold_all_at_grid()
		return

	if state == RaceState.WAITING_FOR_PLAYERS:
		_hold_all_at_grid()
		_emit_hud_telemetry()
		return

	if state == RaceState.COUNTDOWN:
		_hold_all_at_grid()
		_countdown_timer -= delta
		if _countdown_timer <= 0.0:
			_countdown_step += 1
			if _countdown_step == 1:
				_countdown_timer = 1.0
				race_state_changed.emit("COUNTDOWN", "READY — 2")
			elif _countdown_step == 2:
				_countdown_timer = 1.0
				race_state_changed.emit("COUNTDOWN", "SET — 1")
			else:
				state = RaceState.RACING
				race_state_changed.emit("RACING", "GO! GO! GO!")
				_release_ai_brakes_for_launch()
		_emit_hud_telemetry()
		return

	if state == RaceState.RACING:
		_race_elapsed_s += delta
		if _race_elapsed_s > 2.2 and _race_elapsed_s < 2.6:
			race_state_changed.emit("RACING", "")

		_update_remote_racers(delta)
		_update_ai_drivers(delta)
		_update_checkpoints_and_laps()
		_emit_hud_telemetry()

		if NetworkManager.is_online_match and _racers.size() > 0 and player_bike != null:
			var lap_prog_m: float = float(int(_racers[0]["next_cp_slot"])) * (225.0)
			var total_prog_m: float = float(int(_racers[0]["lap"]) - 1) * 1800.0 + lap_prog_m
			NetworkManager.send_live_telemetry(
				player_bike.global_position,
				player_bike.global_rotation.y,
				player_bike.speed_kmh,
				player_bike.engine_rpm,
				total_prog_m,
				int(_racers[0]["lap"])
			)

		if _racers.size() > 0 and _racers[0]["finished"] and not _results_sent:
			_finish_race_for_player()


func _hold_all_at_grid() -> void:
	for r in _racers:
		var bike: MotorcycleController = r["bike"]
		if bike == null:
			continue
		if bike.is_ai_controlled:
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 1.0
			bike.ai_rear_brake = 1.0
			bike.ai_steer = 0.0
		var gp: Vector3 = r["grid_pos"]
		var gy: float = r["grid_yaw"]
		var max_drift := 0.12 if state == RaceState.WAITING_FOR_PLAYERS else 0.35
		if bike.global_position.distance_to(gp) > max_drift:
			bike.reset_to_grid(gp, gy)


func _setup_racers() -> void:
	_ensure_nodes()
	_racers.clear()
	if _track_points.is_empty():
		return

	var bikes: Array[MotorcycleController] = [player_bike, ai_bike_1, ai_bike_2, ai_bike_3]
	var remote_peers: Array[Dictionary] = []
	if NetworkManager.is_online_match:
		remote_peers = NetworkManager.get_remote_peers_list()
	var n: int = _track_points.size()
	var start_idx: int = (n - 6) % n

	for i in range(bikes.size()):
		var bike: MotorcycleController = bikes[i]
		if bike == null:
			continue

		var is_ai: bool = (i > 0)
		var is_remote_peer: bool = (i > 0) and (i - 1 < remote_peers.size())
		bike.is_ai_controlled = is_ai
		bike.is_remote_puppet = is_remote_peer
		bike.freeze = is_remote_peer

		# Staggered MotoGP Grid behind Start/Finish line
		var row: int = i / 2
		var col: int = i % 2
		var wp_back: int = (start_idx - row * 4 + n) % n
		var wp_next: int = (wp_back + 1) % n
		var base_pt: Vector3 = _track_points[wp_back]
		var fwd: Vector3 = (_track_points[wp_next] - base_pt).normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var lat_offset: float = (-2.1 if col == 0 else 2.1) if i > 0 else 0.0
		var grid_yaw: float = atan2(-fwd.x, -fwd.z)

		var racer_display_name: String = ""
		var remote_uid_key: String = ""
		if not is_ai:
			var p_spec: MotorcycleSpec = GarageManager.build_modified_spec()
			if p_spec == null:
				p_spec = GarageManager.get_base_spec("kalye_125")
			bike.enable_tire_wear = use_tire_wear and (active_mode == RaceSession.RaceMode.CIRCUIT_GP)
			bike.enable_brake_temp = use_brake_temp and (active_mode == RaceSession.RaceMode.CIRCUIT_GP)
			bike.setup_vehicle(
				GarageManager.active_bike_id,
				GarageManager.get_active_config(),
				p_spec,
				GarageManager.get_active_exhaust_profile()
			)
			var p_base: MotorcycleSpec = GarageManager.get_base_spec()
			racer_display_name = "You (%s)" % (p_base.display_name if p_base else p_spec.display_name)
		elif is_remote_peer:
			var peer_info: Dictionary = remote_peers[i - 1]
			var r_bike_id: String = str(peer_info.get("bikeId", "gp_150"))
			var r_spec: MotorcycleSpec = GarageManager.get_base_spec(r_bike_id)
			var r_cfg: Dictionary = peer_info.get("config", GarageManager._create_default_config(r_bike_id))
			var p_uid: String = str(peer_info.get("uid", "")).strip_edges()
			remote_uid_key = str(peer_info.get("id", "")) if NetworkManager.transport_mode == NetworkManager.TransportMode.ENET else (p_uid if p_uid != "" else str(peer_info.get("id", "")))
			racer_display_name = "%s (Online)" % str(peer_info.get("riderTag", "Online Rival"))
			bike.enable_tire_wear = false
			bike.enable_brake_temp = false
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 0.0
			bike.ai_rear_brake = 0.0
			bike.ai_steer = 0.0
			bike.setup_vehicle(r_bike_id, r_cfg, r_spec, difficulty)
		else:
			var ai_cfg: Dictionary = _build_ai_vehicle(i - 1)
			racer_display_name = AI_META[i - 1]["name"]
			bike.enable_tire_wear = false
			bike.enable_brake_temp = false
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 1.0
			bike.ai_rear_brake = 1.0
			bike.ai_steer = 0.0
			bike.setup_vehicle(ai_cfg["bike_id"], ai_cfg["config"], ai_cfg["spec"], difficulty)

		var ride_h: float = maxf(0.45, (bike.spec.rear_rest_length_m + bike.spec.wheel_radius_rear_m - 0.06) if bike.spec else 0.50)
		var grid_pos: Vector3 = base_pt + right * lat_offset + Vector3(0.0, ride_h, 0.0)
		bike.reset_to_grid(grid_pos, grid_yaw)

		var first_cp: int = _checkpoint_indices[1] if _checkpoint_indices.size() > 1 else 0
		_racers.append({
			"bike": bike,
			"name": racer_display_name,
			"is_ai": is_ai and not is_remote_peer,
			"is_remote_peer": is_remote_peer,
			"remote_uid": remote_uid_key,
			"color": Color(0.96, 0.22, 0.18) if not is_ai else AI_META[i - 1]["primary"],
			"lane_offset": 0.0 if not is_ai else float(AI_META[i - 1]["lane"]),
			"grid_pos": grid_pos,
			"grid_yaw": grid_yaw,
			"lap": 1,
			"next_cp_slot": 1,
			"lap_start_s": 0.0,
			"best_lap_s": -1.0,
			"last_lap_s": -1.0,
			"finished": false,
			"finish_time_s": -1.0,
			"wp_idx": wp_back,
			"stuck_timer": 0.0,
			"next_cp_wp": first_cp,
		})


func _update_remote_racers(delta: float) -> void:
	if not NetworkManager.is_online_match or _track_points.is_empty():
		return
	var n: int = _track_points.size()
	var remote_peers := NetworkManager.get_remote_peers_list()
	var now_ms: int = Time.get_ticks_msec()
	for r in _racers:
		if not bool(r.get("is_remote_peer", false)):
			continue
		var bike: MotorcycleController = r["bike"]
		if bike == null:
			continue
		var target_uid := str(r.get("remote_uid", ""))
		var matched: Dictionary = {}
		for p in remote_peers:
			var p_uid: String = str(p.get("uid", "")).strip_edges()
			var p_key: String = str(p.get("id", "")) if NetworkManager.transport_mode == NetworkManager.TransportMode.ENET else (p_uid if p_uid != "" else str(p.get("id", "")))
			if p_key == target_uid:
				matched = p
				break
		if matched.is_empty():
			continue

		var r_spd_kmh: float = maxf(0.0, float(matched.get("speedKmh", 0.0)))
		var r_spd_mps: float = r_spd_kmh / 3.6
		var r_rpm: float = float(matched.get("rpm", 1650.0))
		var r_yaw: float = float(matched.get("yaw", bike.global_rotation.y))
		var r_yaw_rate: float = float(matched.get("yawRate", 0.0))
		var r_braking: bool = bool(matched.get("brakeActive", false))
		var rx_ms: int = int(matched.get("lastRxMsec", 0))
		var age_s: float = clampf(float(now_ms - rx_ms) / 1000.0, 0.0, 0.70) if rx_ms > 0 else 0.0

		var target_pos: Vector3
		var target_yaw: float = r_yaw
		var pred_vel: Vector3 = Vector3(-sin(r_yaw), 0.0, -cos(r_yaw)) * r_spd_mps
		if typeof(matched.get("pos")) == TYPE_VECTOR3 and (matched["pos"] as Vector3) != Vector3.ZERO:
			var rpos: Vector3 = matched["pos"]
			var raw_vel: Variant = matched.get("vel", Vector3.ZERO)
			if typeof(raw_vel) == TYPE_VECTOR3 and (raw_vel as Vector3).length() > 0.8:
				var rv: Vector3 = raw_vel
				# Blend measured velocity with heading velocity so extrapolation stays on the rider's line
				pred_vel = rv.lerp(pred_vel, 0.35)
			target_pos = rpos + pred_vel * age_s
			target_yaw = r_yaw + r_yaw_rate * age_s * 0.45
		else:
			var prog_m: float = float(matched.get("progressM", 0.0)) + r_spd_mps * age_s
			var lap_len: float = 1200.0 if active_mode == RaceSession.RaceMode.MOTOCROSS else 1800.0
			var approx_wp: int = int(floor((fmod(prog_m, lap_len) / lap_len) * float(n))) % n
			target_pos = _track_points[approx_wp] + Vector3(0.0, 0.44, 0.0)
			var fwd: Vector3 = _track_dirs[approx_wp]
			target_yaw = atan2(-fwd.x, -fwd.z)
			pred_vel = fwd * r_spd_mps

		var dist_err: float = bike.global_position.distance_to(target_pos)
		if dist_err > 35.0:
			bike.global_position = target_pos
			bike.global_rotation.y = target_yaw
		else:
			var stepped_pos: Vector3 = bike.global_position + pred_vel * delta
			bike.global_position = stepped_pos.lerp(target_pos, clampf(delta * 6.5, 0.0, 1.0))
			bike.global_rotation.y = lerp_angle(bike.global_rotation.y, target_yaw, clampf(delta * 8.5, 0.0, 1.0))

		var lat_accel: float = r_spd_mps * r_yaw_rate
		var target_lean_deg: float = clampf(rad_to_deg(atan2(-lat_accel, 9.81)) * 1.15, -48.0, 48.0)
		bike.set_remote_puppet_telemetry(r_spd_kmh, r_rpm, target_lean_deg, r_braking, delta)
		if matched.has("lap"):
			r["lap"] = maxi(1, int(matched.get("lap", r["lap"])))


func _build_ai_vehicle(ai_idx: int) -> Dictionary:
	var bike_id: String = "mx_250" if active_mode == RaceSession.RaceMode.MOTOCROSS else "gp_150"
	if active_mode == RaceSession.RaceMode.CIRCUIT_GP and ai_idx == 1:
		bike_id = "bullets_150"

	var base_spec: MotorcycleSpec = GarageManager.get_base_spec(bike_id)
	var ai_spec: MotorcycleSpec = base_spec.duplicate() as MotorcycleSpec
	ai_spec.manual_gear_ratios = base_spec.manual_gear_ratios.duplicate()
	var mult: float = 0.90 + float(difficulty) * 0.10 + float(ai_idx) * 0.025
	ai_spec.peak_torque_nm *= mult
	ai_spec.max_lean_angle_deg = clampf(ai_spec.max_lean_angle_deg + float(difficulty) * 2.5, 38.0, 56.0)
	ai_spec.tire_longitudinal_grip *= (0.98 + float(difficulty) * 0.06)
	ai_spec.tire_lateral_grip *= (1.02 + float(difficulty) * 0.06)

	var cfg: Dictionary = GarageManager._create_default_config(bike_id)
	var meta: Dictionary = AI_META[ai_idx % AI_META.size()]
	cfg["primary_hex"] = (meta["primary"] as Color).to_html(false)
	cfg["accent_hex"] = (meta["accent"] as Color).to_html(false)
	cfg["livery"] = (ai_idx % 3) + 1
	return {"bike_id": bike_id, "spec": ai_spec, "config": cfg}


func _release_ai_brakes_for_launch() -> void:
	for r in _racers:
		if not bool(r.get("is_ai", false)):
			continue
		var bike: MotorcycleController = r["bike"]
		if bike == null:
			continue
		bike.freeze = false
		bike.sleeping = false
		bike.ai_front_brake = 0.0
		bike.ai_rear_brake = 0.0
		bike.ai_throttle = 0.88


func _update_ai_drivers(delta: float) -> void:
	var n: int = _track_points.size()
	if n < 12:
		return

	var pace_cap: float = 0.86 if difficulty == 0 else (0.94 if difficulty == 1 else 1.00)

	for r in _racers:
		if not bool(r.get("is_ai", false)):
			continue
		var bike: MotorcycleController = r["bike"]
		if bike == null or bike.is_crashed:
			continue
		bike.freeze = false
		bike.sleeping = false

		if bool(r["finished"]):
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 0.6
			bike.ai_rear_brake = 0.5
			bike.ai_steer = 0.0
			continue

		var cur_wp: int = int(r["wp_idx"]) % n
		var best_wp: int = cur_wp
		var best_dist: float = bike.global_position.distance_squared_to(_track_points[cur_wp])
		for step in range(-4, 14):
			var cand: int = (cur_wp + step + n) % n
			var d2: float = bike.global_position.distance_squared_to(_track_points[cand])
			if d2 < best_dist:
				best_dist = d2
				best_wp = cand
		r["wp_idx"] = best_wp

		var look_wp: int = (best_wp + 9) % n
		var fwd_wp: Vector3 = _track_dirs[look_wp]
		var right_wp: Vector3 = fwd_wp.cross(Vector3.UP).normalized()
		var target_pt: Vector3 = _track_points[look_wp] + right_wp * float(r["lane_offset"])

		var to_target: Vector3 = target_pt - bike.global_position
		var flat_to: Vector3 = Vector3(to_target.x, 0.0, to_target.z).normalized()
		var bike_fwd: Vector3 = -bike.global_transform.basis.z
		var flat_bike: Vector3 = Vector3(bike_fwd.x, 0.0, bike_fwd.z).normalized()

		if flat_to.length_squared() > 0.001 and flat_bike.length_squared() > 0.001:
			var signed_yaw: float = flat_bike.signed_angle_to(flat_to, Vector3.UP)
			bike.ai_steer = clampf(-signed_yaw * 2.2, -1.0, 1.0)
		else:
			bike.ai_steer = 0.0

		var ahead_dir: Vector3 = _track_dirs[(best_wp + 16) % n]
		var cur_dir: Vector3 = _track_dirs[best_wp]
		var turn_rad: float = Vector2(cur_dir.x, cur_dir.z).angle_to(Vector2(ahead_dir.x, ahead_dir.z))
		var corner_severity: float = clampf(absf(turn_rad) / 0.85, 0.0, 1.0)
		var max_straight_kmh: float = (108.0 if active_mode == RaceSession.RaceMode.MOTOCROSS else 148.0) * pace_cap
		var target_speed_kmh: float = lerpf(max_straight_kmh, 58.0 * pace_cap, corner_severity)

		if bike.speed_kmh > target_speed_kmh + 12.0:
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 0.65
			bike.ai_rear_brake = 0.40
		elif bike.speed_kmh > target_speed_kmh:
			bike.ai_throttle = 0.28
			bike.ai_front_brake = 0.12
			bike.ai_rear_brake = 0.08
		else:
			bike.ai_throttle = pace_cap
			bike.ai_front_brake = 0.0
			bike.ai_rear_brake = 0.0

		if bike.speed_kmh < 4.0:
			r["stuck_timer"] = float(r["stuck_timer"]) + delta
			if float(r["stuck_timer"]) > 2.2:
				r["stuck_timer"] = 0.0
				var rec_wp: int = (best_wp + 2) % n
				var rec_dir: Vector3 = _track_dirs[rec_wp]
				var rec_h: float = maxf(0.50, (bike.spec.rear_rest_length_m + bike.spec.wheel_radius_rear_m - 0.06) if bike.spec else 0.54)
				bike.reset_to_grid(_track_points[rec_wp] + Vector3(0.0, rec_h, 0.0), atan2(-rec_dir.x, -rec_dir.z))
				bike.linear_velocity = rec_dir * 8.5
		else:
			r["stuck_timer"] = 0.0


func _update_checkpoints_and_laps() -> void:
	if _checkpoint_indices.is_empty():
		return

	var num_cps: int = _checkpoint_indices.size()
	for idx in range(_racers.size()):
		var r: Dictionary = _racers[idx]
		if r["finished"]:
			continue
		var bike: MotorcycleController = r["bike"]
		if bike == null:
			continue

		var slot: int = int(r["next_cp_slot"])
		var cp_wp: int = _checkpoint_indices[slot]
		var cp_pos: Vector3 = _track_points[cp_wp]
		var cp_dir: Vector3 = _track_dirs[cp_wp]
		var cp_right: Vector3 = cp_dir.cross(Vector3.UP).normalized()
		var cp_w: float = _track_widths[cp_wp]

		var rel: Vector3 = bike.global_position - cp_pos
		var fwd_dist: float = rel.dot(cp_dir)
		var lat_dist: float = absf(rel.dot(cp_right))
		var flat_dist: float = Vector2(rel.x, rel.z).length()

		var crossed: bool = (absf(fwd_dist) < 8.5 and lat_dist < cp_w * 1.15) or (flat_dist < cp_w * 0.85)
		if crossed:
			if slot == 0:
				var lap_time: float = _race_elapsed_s - float(r["lap_start_s"])
				r["last_lap_s"] = lap_time
				if float(r["best_lap_s"]) < 0.0 or lap_time < float(r["best_lap_s"]):
					r["best_lap_s"] = lap_time
				r["lap_start_s"] = _race_elapsed_s

				if int(r["lap"]) >= total_laps:
					r["finished"] = true
					r["finish_time_s"] = _race_elapsed_s
				else:
					r["lap"] = int(r["lap"]) + 1
					r["next_cp_slot"] = 1
			else:
				r["next_cp_slot"] = (slot + 1) % num_cps

			if idx == 0:
				_update_checkpoint_highlights()


func _update_checkpoint_highlights() -> void:
	if _racers.is_empty():
		return
	var next_slot: int = int(_racers[0]["next_cp_slot"])
	for i in range(_checkpoint_visuals.size()):
		var mesh: MeshInstance3D = _checkpoint_visuals[i]
		if mesh == null:
			continue
		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			continue
		if i == 0:
			mat.albedo_color = Color(0.96, 0.96, 0.98, 0.14)
			mat.emission = Color(0.95, 0.65, 0.2)
			mat.emission_energy_multiplier = 0.8 if i == next_slot else 0.15
		elif i == next_slot:
			mat.albedo_color = Color(0.18, 0.92, 0.45, 0.22)
			mat.emission = Color(0.18, 0.92, 0.45)
			mat.emission_energy_multiplier = 1.2
		else:
			mat.albedo_color = Color(0.25, 0.52, 0.85, 0.05)
			mat.emission = Color(0.25, 0.52, 0.85)
			mat.emission_energy_multiplier = 0.05


func _compute_standings() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for i in range(_racers.size()):
		var r: Dictionary = _racers[i]
		var bike: MotorcycleController = r["bike"]
		var slot: int = int(r["next_cp_slot"])
		var cp_wp: int = _checkpoint_indices[slot] if _checkpoint_indices.size() > 0 else 0
		var dist_cp: float = bike.global_position.distance_to(_track_points[cp_wp]) if bike else 9999.0
		var effective_cp: int = (_checkpoint_indices.size() - 1) if slot == 0 else (slot - 1)
		var score: float = float(int(r["lap"]) * 10000 + effective_cp * 500) - dist_cp
		list.append({
			"racer_idx": i,
			"name": r["name"],
			"is_player": (i == 0),
			"lap": int(r["lap"]),
			"finished": bool(r["finished"]),
			"finish_time_s": float(r["finish_time_s"]),
			"best_lap_s": float(r["best_lap_s"]),
			"score": score,
		})

	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["finished"] and b["finished"]:
			return float(a["finish_time_s"]) < float(b["finish_time_s"])
		if a["finished"] != b["finished"]:
			return bool(a["finished"])
		return float(a["score"]) > float(b["score"])
	)
	return list


func _emit_hud_telemetry() -> void:
	if _racers.is_empty() or player_bike == null:
		return
	var p: Dictionary = _racers[0]
	var standings: Array[Dictionary] = _compute_standings()
	var player_pos: int = 1
	for i in range(standings.size()):
		if standings[i]["is_player"]:
			player_pos = i + 1
			break

	var num_cps: int = max(1, _checkpoint_indices.size())
	var next_slot: int = int(p["next_cp_slot"])
	var cp_cleared: int = (num_cps - 1) if next_slot == 0 else max(0, next_slot - 1)

	var map_racers: Array[Dictionary] = []
	for i in range(_racers.size()):
		var b: MotorcycleController = _racers[i]["bike"]
		if b:
			map_racers.append({
				"pos": Vector2(b.global_position.x, b.global_position.z),
				"is_player": (i == 0),
				"color": _racers[i]["color"],
			})

	race_telemetry.emit({
		"speed_kmh": player_bike.speed_kmh,
		"rpm": player_bike.engine_rpm,
		"max_rpm": player_bike.spec.max_rpm if player_bike.spec else 10000.0,
		"gear": player_bike.current_gear,
		"cvt_ratio": player_bike.cvt_ratio,
		"lean_deg": player_bike.lean_angle_deg,
		"elapsed_s": _race_elapsed_s,
		"current_lap_s": _race_elapsed_s - float(p["lap_start_s"]),
		"best_lap_s": float(p["best_lap_s"]),
		"lap": int(p["lap"]),
		"total_laps": total_laps,
		"position": player_pos,
		"total_racers": _racers.size(),
		"cp_cleared": cp_cleared,
		"cp_total": num_cps,
		"tire_health": player_bike.tire_health,
		"brake_temp_c": player_bike.brake_temp_c,
		"surface": player_bike.current_surface,
		"in_pit": player_bike.in_pit_lane,
		"is_crashed": player_bike.is_crashed,
		"mode": active_mode,
		"tire_wear_enabled": use_tire_wear and (active_mode == RaceSession.RaceMode.CIRCUIT_GP),
		"brake_temp_enabled": use_brake_temp and (active_mode == RaceSession.RaceMode.CIRCUIT_GP),
		"map_racers": map_racers,
	})


func _finish_race_for_player() -> void:
	_results_sent = true
	state = RaceState.FINISHED

	var standings: Array[Dictionary] = _compute_standings()
	var player_pos: int = 1
	for i in range(standings.size()):
		if standings[i]["is_player"]:
			player_pos = i + 1
			break

	var is_bet_match: bool = NetworkManager.is_online_match and NetworkManager.active_match_bet_mc > 0
	var reward_mc: int = 0
	if not is_bet_match:
		var pos_base: Array[int] = [1400, 900, 550, 320]
		reward_mc = int(round(float(pos_base[clampi(player_pos - 1, 0, 3)]) * (0.85 + float(total_laps) * 0.25) * (1.0 + float(difficulty) * 0.35)))
		var mode_str: String = "Motocross" if active_mode == RaceSession.RaceMode.MOTOCROSS else "Circuit GP"
		GarageManager.award_mc(reward_mc, "%s P%d Payout" % [mode_str, player_pos])

	if NetworkManager.is_online_match and player_bike != null:
		var total_dist_m: float = float(total_laps) * (1200.0 if active_mode == RaceSession.RaceMode.MOTOCROSS else 1800.0)
		NetworkManager.report_race_finish(maxf(4.0, _race_elapsed_s), player_bike.speed_kmh, 0.0, false, total_dist_m)

	var layout_lbl: String = get_layout_names(active_mode)[clampi(active_layout, 0, 1)]
	var mode_prefix: String = "MOTOCROSS" if active_mode == RaceSession.RaceMode.MOTOCROSS else "CIRCUIT"
	var transport_suffix: String = "SOLO"
	if NetworkManager.is_online_match:
		transport_suffix = "CLOUD" if NetworkManager.is_cloud_transport() else "LAN"
	var log_mode := "%s_%s" % [mode_prefix, transport_suffix]
	var opp_names: PackedStringArray = []
	for st in standings:
		if not bool(st.get("is_player", false)) and opp_names.size() < 3:
			opp_names.append(str(st.get("name", "Rider")))
	var opp_summary := ("Field: " + ", ".join(opp_names)) if not opp_names.is_empty() else "Track Field"
	var bet_mc := NetworkManager.active_match_bet_mc if is_bet_match else 0
	var p_count := maxi(1, NetworkManager.peers.size()) if NetworkManager.is_online_match else maxi(1, standings.size())
	var log_entry := WalletManager.record_match_log({
		"mode": log_mode,
		"trackLabel": "%s (%dL)" % [layout_lbl, total_laps],
		"bikeId": GarageManager.active_bike_id,
		"roomCode": NetworkManager.room_code if NetworkManager.is_online_match else "",
		"rank": player_pos,
		"playerCount": p_count,
		"won": (player_pos == 1),
		"falseStart": false,
		"elapsedTimeS": maxf(0.0, _race_elapsed_s),
		"trapSpeedKmh": player_bike.speed_kmh if player_bike else 0.0,
		"betMc": bet_mc,
		"prizeMc": reward_mc,
		"netMc": reward_mc - bet_mc,
		"opponentsSummary": opp_summary,
	})
	FirebaseClient.save_cloud_match_log(log_entry)

	race_state_changed.emit("FINISHED", "CHECKERED FLAG — P%d!" % player_pos)
	race_finished.emit({
		"match_id": str(log_entry.get("matchId", "")),
		"mode": active_mode,
		"layout_name": layout_lbl,
		"position": player_pos,
		"reward_mc": reward_mc,
		"bet_active": is_bet_match,
		"bet_mc": NetworkManager.active_match_bet_mc,
		"pot_mc": NetworkManager.active_match_pot_mc,
		"total_time_s": _race_elapsed_s,
		"best_lap_s": float(_racers[0]["best_lap_s"]),
		"standings": standings,
	})


# =============================================================================
# CONTINUOUS SPLINE EXTRUSION, MUGELLO GP CIRCUIT & MOTOCROSS BUILDER
# =============================================================================
func _rebuild_track() -> void:
	if _world_container:
		remove_child(_world_container)
		_world_container.queue_free()
	_world_container = Node3D.new()
	_world_container.name = "TrackWorld"
	add_child(_world_container)

	_detail_props_container = Node3D.new()
	_detail_props_container.name = "DetailProps"
	_world_container.add_child(_detail_props_container)

	_track_points.clear()
	_track_dirs.clear()
	_track_widths.clear()
	_jump_crest_indices.clear()
	_checkpoint_indices.clear()
	_checkpoint_visuals.clear()

	_build_base_terrain()

	var is_gp: bool = (active_mode == RaceSession.RaceMode.CIRCUIT_GP)
	var control_pts: Array[Vector3] = _get_control_points(active_mode, active_layout)
	_track_points = _catmull_rom_closed(control_pts, 28)

	if not is_gp:
		_apply_motocross_height_profile()

	var n: int = _track_points.size()
	var width_m: float = 12.5 if not is_gp else 14.5
	for i in range(n):
		var p0: Vector3 = _track_points[i]
		var p1: Vector3 = _track_points[(i + 1) % n]
		var d: Vector3 = (p1 - p0).normalized()
		_track_dirs.append(d)
		_track_widths.append(width_m)

	var road_mat: Material = ProceduralPBR.make_track_asphalt_material(Color(0.24, 0.25, 0.27), 0.70) if is_gp else ProceduralPBR.make_dirt_material(Color(0.48, 0.31, 0.19), false)
	_build_continuous_road_mesh(width_m, road_mat, "asphalt" if is_gp else "dirt")

	if is_gp:
		_build_continuous_gp_kerbs(width_m)
		_build_start_grid_and_line(width_m)
		_build_gp_stadium_architecture(width_m)
		_build_gp_pit_lane()
		_build_sponsor_walls(width_m)
	else:
		_build_motocross_features(width_m)

	_build_start_finish_gantry(width_m, is_gp)
	_build_distant_mountains()
	_build_batched_trees_and_barriers(width_m, is_gp)
	ObjectPool.ensure_skidmark_ring(_world_container)

	var cp_count: int = 8
	for c in range(cp_count):
		var cp_wp: int = int(floor(float(c) * float(n) / float(cp_count))) % n
		_checkpoint_indices.append(cp_wp)
		_build_checkpoint_gate(cp_wp, c == 0)


func _apply_motocross_height_profile() -> void:
	var n: int = _track_points.size()
	if n < 60:
		return

	# Four big-air Motocross launch kickers & tabletops + deep rhythm whoops for real airtime
	var jump_centers: Array[int] = [
		int(round(float(n) * 0.14)),
		int(round(float(n) * 0.37)),
		int(round(float(n) * 0.56)),
		int(round(float(n) * 0.80)),
	]
	var jump_heights: Array[float] = [4.8, 6.2, 5.4, 5.8]

	for j_idx in range(jump_centers.size()):
		var c: int = jump_centers[j_idx]
		var peak_h: float = jump_heights[j_idx]
		_jump_crest_indices.append(c)
		# Steep kicker launch ramp (-6..0 -> ~24 deg angle!), crisp lip (+1), and long smooth downslope landing (+2..+14)
		for offset in range(-6, 15):
			var wp: int = (c + offset + n) % n
			var h_add: float = 0.0
			if offset <= 0:
				var u: float = float(offset + 6) / 6.0 # 0 -> 1
				h_add = peak_h * pow(u, 1.32)
			elif offset == 1:
				h_add = peak_h * 0.96
			else:
				var u: float = float(offset - 1) / 13.0 # 0 -> 1
				h_add = peak_h * 0.96 * (0.5 + 0.5 * cos(u * PI))
			_track_points[wp].y += h_add

	# Pronounced rhythm whoop rollers around ~67% lap
	var whoop_center: int = int(round(float(n) * 0.67))
	for offset in range(-7, 8):
		var wp: int = (whoop_center + offset + n) % n
		var env: float = 0.5 + 0.5 * cos((float(offset) / 7.5) * PI)
		var wave: float = 0.5 - 0.5 * cos(float(offset + 7) * 1.25)
		_track_points[wp].y += env * wave * 1.15


func _build_continuous_road_mesh(width_m: float, mat: Material, group_name: String) -> void:
	var n: int = _track_points.size()
	var is_dirt: bool = (group_name == "dirt")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w: float = width_m * 0.5
	var v_accum: float = 0.0
	var left_pts: Array[Vector3] = []
	var right_pts: Array[Vector3] = []
	var left_skirt_pts: Array[Vector3] = []
	var right_skirt_pts: Array[Vector3] = []
	var v_coords: Array[float] = []

	for i in range(n):
		var p: Vector3 = _track_points[i]
		var d: Vector3 = _track_dirs[i]
		var flat_d: Vector3 = Vector3(d.x, 0.0, d.z).normalized()
		if flat_d.length_squared() < 0.001:
			flat_d = Vector3.FORWARD
		var r: Vector3 = flat_d.cross(Vector3.UP).normalized()

		var bank_l: float = 0.0
		var bank_r: float = 0.0
		if is_dirt:
			var d_prev: Vector3 = _track_dirs[(i - 3 + n) % n]
			var d_next: Vector3 = _track_dirs[(i + 3) % n]
			var turn: float = Vector2(d_prev.x, d_prev.z).angle_to(Vector2(d_next.x, d_next.z))
			var bank_amt: float = clampf(absf(turn) * 2.1, 0.0, 1.05)
			if turn > 0.05:
				bank_l = bank_amt
			elif turn < -0.05:
				bank_r = bank_amt

		var lp: Vector3 = p - r * half_w + Vector3(0.0, 0.02 + bank_l, 0.0)
		var rp: Vector3 = p + r * half_w + Vector3(0.0, 0.02 + bank_r, 0.0)
		left_pts.append(lp)
		right_pts.append(rp)
		if is_dirt:
			left_skirt_pts.append(Vector3(lp.x - r.x * 10.5, -0.85, lp.z - r.z * 10.5))
			right_skirt_pts.append(Vector3(rp.x + r.x * 10.5, -0.85, rp.z + r.z * 10.5))
		v_coords.append(v_accum)
		v_accum += p.distance_to(_track_points[(i + 1) % n]) * 0.12

	var uv2_scale: float = 0.42
	for i in range(n):
		var nxt: int = (i + 1) % n
		var v0: float = v_coords[i]
		var v1: float = v_accum if nxt == 0 else v_coords[nxt]
		var l0: Vector3 = left_pts[i]
		var r0: Vector3 = right_pts[i]
		var l1: Vector3 = left_pts[nxt]
		var r1: Vector3 = right_pts[nxt]

		# Main track surface
		st.set_uv(Vector2(0.0, v0)); st.set_uv2(Vector2(l0.x, l0.z) * uv2_scale); st.add_vertex(l0)
		st.set_uv(Vector2(0.0, v1)); st.set_uv2(Vector2(l1.x, l1.z) * uv2_scale); st.add_vertex(l1)
		st.set_uv(Vector2(1.0, v0)); st.set_uv2(Vector2(r0.x, r0.z) * uv2_scale); st.add_vertex(r0)

		st.set_uv(Vector2(1.0, v0)); st.set_uv2(Vector2(r0.x, r0.z) * uv2_scale); st.add_vertex(r0)
		st.set_uv(Vector2(0.0, v1)); st.set_uv2(Vector2(l1.x, l1.z) * uv2_scale); st.add_vertex(l1)
		st.set_uv(Vector2(1.0, v1)); st.set_uv2(Vector2(r1.x, r1.z) * uv2_scale); st.add_vertex(r1)

		# Continuous sloped earth side embankments on Motocross so hills & jumps never look cut out or floating
		if is_dirt:
			var sl0: Vector3 = left_skirt_pts[i]
			var sl1: Vector3 = left_skirt_pts[nxt]
			var sr0: Vector3 = right_skirt_pts[i]
			var sr1: Vector3 = right_skirt_pts[nxt]

			st.set_uv(Vector2(-0.5, v0)); st.set_uv2(Vector2(sl0.x, sl0.z) * uv2_scale); st.add_vertex(sl0)
			st.set_uv(Vector2(-0.5, v1)); st.set_uv2(Vector2(sl1.x, sl1.z) * uv2_scale); st.add_vertex(sl1)
			st.set_uv(Vector2(0.0, v0)); st.set_uv2(Vector2(l0.x, l0.z) * uv2_scale); st.add_vertex(l0)

			st.set_uv(Vector2(0.0, v0)); st.set_uv2(Vector2(l0.x, l0.z) * uv2_scale); st.add_vertex(l0)
			st.set_uv(Vector2(-0.5, v1)); st.set_uv2(Vector2(sl1.x, sl1.z) * uv2_scale); st.add_vertex(sl1)
			st.set_uv(Vector2(0.0, v1)); st.set_uv2(Vector2(l1.x, l1.z) * uv2_scale); st.add_vertex(l1)

			st.set_uv(Vector2(1.0, v0)); st.set_uv2(Vector2(r0.x, r0.z) * uv2_scale); st.add_vertex(r0)
			st.set_uv(Vector2(1.0, v1)); st.set_uv2(Vector2(r1.x, r1.z) * uv2_scale); st.add_vertex(r1)
			st.set_uv(Vector2(1.5, v0)); st.set_uv2(Vector2(sr0.x, sr0.z) * uv2_scale); st.add_vertex(sr0)

			st.set_uv(Vector2(1.5, v0)); st.set_uv2(Vector2(sr0.x, sr0.z) * uv2_scale); st.add_vertex(sr0)
			st.set_uv(Vector2(1.0, v1)); st.set_uv2(Vector2(r1.x, r1.z) * uv2_scale); st.add_vertex(r1)
			st.set_uv(Vector2(1.5, v1)); st.set_uv2(Vector2(sr1.x, sr1.z) * uv2_scale); st.add_vertex(sr1)

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()

	var sb := StaticBody3D.new()
	sb.name = "ContinuousTrackSurface"
	sb.add_to_group(group_name)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	sb.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	sb.add_child(col)
	_world_container.add_child(sb)


func _build_continuous_gp_kerbs(width_m: float) -> void:
	var n: int = _track_points.size()
	var mat_kerb: StandardMaterial3D = ProceduralPBR.make_kerb_material()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w: float = width_m * 0.5
	var kerb_w: float = 1.25
	var has_tris: bool = false

	for i in range(n):
		var nxt: int = (i + 1) % n
		var d_prev: Vector3 = _track_dirs[(i - 2 + n) % n]
		var d_next: Vector3 = _track_dirs[(i + 2) % n]
		var turn: float = Vector2(d_prev.x, d_prev.z).angle_to(Vector2(d_next.x, d_next.z))
		if absf(turn) < 0.045:
			continue
		has_tris = true
		var side: float = signf(turn)
		var r0: Vector3 = _track_dirs[i].cross(Vector3.UP).normalized()
		var r1: Vector3 = _track_dirs[nxt].cross(Vector3.UP).normalized()

		for edge_sign in [-1.0, 1.0]:
			if edge_sign != side and absf(turn) < 0.08:
				continue
			var inner0: Vector3 = _track_points[i] + r0 * (edge_sign * half_w) + Vector3(0.0, 0.032, 0.0)
			var outer0: Vector3 = _track_points[i] + r0 * (edge_sign * (half_w + kerb_w)) + Vector3(0.0, 0.068, 0.0)
			var inner1: Vector3 = _track_points[nxt] + r1 * (edge_sign * half_w) + Vector3(0.0, 0.032, 0.0)
			var outer1: Vector3 = _track_points[nxt] + r1 * (edge_sign * (half_w + kerb_w)) + Vector3(0.0, 0.068, 0.0)
			var v0: float = float(i) * 0.6
			var v1: float = float(i + 1) * 0.6

			if edge_sign > 0.0:
				st.set_uv(Vector2(0.0, v0)); st.add_vertex(inner0)
				st.set_uv(Vector2(0.0, v1)); st.add_vertex(inner1)
				st.set_uv(Vector2(1.0, v0)); st.add_vertex(outer0)
				st.set_uv(Vector2(1.0, v0)); st.add_vertex(outer0)
				st.set_uv(Vector2(0.0, v1)); st.add_vertex(inner1)
				st.set_uv(Vector2(1.0, v1)); st.add_vertex(outer1)
			else:
				st.set_uv(Vector2(1.0, v0)); st.add_vertex(outer0)
				st.set_uv(Vector2(1.0, v1)); st.add_vertex(outer1)
				st.set_uv(Vector2(0.0, v0)); st.add_vertex(inner0)
				st.set_uv(Vector2(0.0, v0)); st.add_vertex(inner0)
				st.set_uv(Vector2(1.0, v1)); st.add_vertex(outer1)
				st.set_uv(Vector2(0.0, v1)); st.add_vertex(inner1)

	if not has_tris:
		return
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "ContinuousKerbs"
	mi.mesh = st.commit()
	mi.material_override = mat_kerb
	_world_container.add_child(mi)


func _build_start_grid_and_line(width_m: float) -> void:
	var n: int = _track_points.size()
	var mat_checker: StandardMaterial3D = ProceduralPBR.make_checkered_material()
	var mat_white: StandardMaterial3D = _make_mat(Color(0.92, 0.94, 0.96), 0.55)

	# Checkered Start/Finish Line at index 0
	var p0: Vector3 = _track_points[0]
	var d0: Vector3 = _track_dirs[0]
	var line := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(width_m - 0.8, 0.02, 1.4)
	line.mesh = lm
	line.transform = Transform3D(Basis.looking_at(d0, Vector3.UP), p0 + Vector3(0.0, 0.015, 0.0))
	line.material_override = mat_checker
	_world_container.add_child(line)

	# Painted white U-shaped Starting Grid Boxes ahead of and behind start
	for slot_row in range(4):
		var wp_idx: int = (n - 4 - slot_row * 4 + n) % n
		var gp: Vector3 = _track_points[wp_idx]
		var gd: Vector3 = _track_dirs[wp_idx]
		var gr: Vector3 = gd.cross(Vector3.UP).normalized()
		var g_basis: Basis = Basis.looking_at(gd, Vector3.UP)
		for lane_x in [-2.6, 0.0, 2.6]:
			if (slot_row + int(round(lane_x))) % 2 == 0:
				continue
			var box_center: Vector3 = gp + gr * lane_x + Vector3(0.0, 0.016, 0.0)
			var front_bar := MeshInstance3D.new()
			var fb := BoxMesh.new()
			fb.size = Vector3(1.5, 0.015, 0.14)
			front_bar.mesh = fb
			front_bar.transform = Transform3D(g_basis, box_center + gd * 1.1)
			front_bar.material_override = mat_white
			_world_container.add_child(front_bar)
			for side in [-0.7, 0.7]:
				var arm := MeshInstance3D.new()
				var ab := BoxMesh.new()
				ab.size = Vector3(0.12, 0.015, 1.2)
				arm.mesh = ab
				arm.transform = Transform3D(g_basis, box_center + gr * side + gd * 0.55)
				arm.material_override = mat_white
				_world_container.add_child(arm)


func _build_gp_stadium_architecture(width_m: float) -> void:
	# Main straight grandstand (left) & Glazed Multi-Story Pit Complex (right) + Skybridge
	var n: int = _track_points.size()
	var p_ref: Vector3 = _track_points[0]
	var d_ref: Vector3 = _track_dirs[0]
	var r_ref: Vector3 = d_ref.cross(Vector3.UP).normalized()
	var basis: Basis = Basis.looking_at(d_ref, Vector3.UP)

	var mat_conc: StandardMaterial3D = ProceduralPBR.make_concrete_material(Color(0.42, 0.45, 0.50))
	var mat_crowd: StandardMaterial3D = ProceduralPBR.make_crowd_material()
	var mat_pit_bldg: StandardMaterial3D = ProceduralPBR.make_pit_building_material()
	var mat_red_fascia: StandardMaterial3D = _make_mat(Color(0.86, 0.14, 0.14), 0.42)
	var mat_roof: StandardMaterial3D = _make_mat(Color(0.84, 0.86, 0.90), 0.45)

	# 1. Left Covered Grandstand with Tiered Spectator Crowd & Red Fascia Roof (like screenshot!)
	var gs_center: Vector3 = p_ref - r_ref * (width_m * 0.5 + 16.0) - d_ref * 12.0
	var gs_root := Node3D.new()
	gs_root.name = "MainGrandstand"
	gs_root.transform = Transform3D(basis, gs_center)
	_detail_props_container.add_child(gs_root)

	gs_root.add_child(_box_node(Vector3(14.0, 2.2, 86.0), Vector3(0.0, 1.1, 0.0), mat_conc))
	var crowd_slope := _box_node(Vector3(12.5, 0.6, 84.0), Vector3(0.8, 5.2, 0.0), mat_crowd)
	crowd_slope.rotation.z = deg_to_rad(-24.0)
	gs_root.add_child(crowd_slope)
	gs_root.add_child(_box_node(Vector3(0.8, 1.4, 86.0), Vector3(7.2, 2.7, 0.0), mat_red_fascia))
	var roof := _box_node(Vector3(16.0, 0.6, 88.0), Vector3(-1.0, 12.5, 0.0), mat_roof)
	roof.rotation.z = deg_to_rad(-6.0)
	gs_root.add_child(roof)

	# 2. Right Multi-Story Glazed Pit Complex & Paddock Tents (like screenshot!)
	var pit_bldg_pos: Vector3 = p_ref + r_ref * (width_m * 0.5 + 21.0) - d_ref * 8.0
	var pit_root := Node3D.new()
	pit_root.name = "PitComplexBuilding"
	pit_root.transform = Transform3D(basis, pit_bldg_pos)
	_detail_props_container.add_child(pit_root)
	pit_root.add_child(_box_node(Vector3(14.0, 14.5, 92.0), Vector3(0.0, 7.25, 0.0), mat_pit_bldg))
	pit_root.add_child(_box_node(Vector3(15.2, 1.2, 93.0), Vector3(0.0, 14.8, 0.0), mat_conc))

	# Paddock Team Canopies (White/Red/Blue tents beside pit wall)
	var tent_colors: Array[Color] = [Color(0.92, 0.94, 0.96), Color(0.85, 0.16, 0.14), Color(0.14, 0.42, 0.86)]
	for t in range(4):
		var t_pos: Vector3 = p_ref + r_ref * (width_m * 0.5 + 9.0) + d_ref * (-30.0 + float(t) * 14.0)
		var tent := _box_node(Vector3(6.5, 3.2, 9.5), Vector3.ZERO, _make_mat(tent_colors[t % tent_colors.size()], 0.65))
		tent.transform = Transform3D(basis, t_pos + Vector3(0.0, 1.6, 0.0))
		_detail_props_container.add_child(tent)

	# 3. Pedestrian Crossover Skybridge further down the main straight (index +9)
	var br_idx: int = 9 % n
	var br_p: Vector3 = _track_points[br_idx]
	var br_d: Vector3 = _track_dirs[br_idx]
	var br_root := Node3D.new()
	br_root.name = "CrossoverSkybridge"
	br_root.transform = Transform3D(Basis.looking_at(br_d, Vector3.UP), br_p)
	_detail_props_container.add_child(br_root)

	var bridge_span: float = width_m + 18.0
	for sx in [-bridge_span * 0.5, bridge_span * 0.5]:
		br_root.add_child(_box_node(Vector3(1.1, 10.0, 2.2), Vector3(sx, 5.0, 0.0), mat_conc))
	br_root.add_child(_box_node(Vector3(bridge_span + 4.0, 2.6, 3.2), Vector3(0.0, 9.2, 0.0), mat_roof))
	br_root.add_child(_box_node(Vector3(bridge_span + 4.2, 0.45, 3.3), Vector3(0.0, 10.4, 0.0), mat_red_fascia))


func _build_sponsor_walls(width_m: float) -> void:
	# Continuous low-profile sponsor banner walls lining straight & major corners
	var n: int = _track_points.size()
	var mat_sponsor: StandardMaterial3D = ProceduralPBR.make_sponsor_banner_material()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wall_offset: float = width_m * 0.5 + 3.2
	var wall_h: float = 1.28
	for i in range(n):
		var nxt: int = (i + 1) % n
		var r0: Vector3 = _track_dirs[i].cross(Vector3.UP).normalized()
		var r1: Vector3 = _track_dirs[nxt].cross(Vector3.UP).normalized()
		for side in [-1.0, 1.0]:
			# Keep pit-lane entry clear on right side along main straight (0..18)
			if side > 0.0 and (i < 16 or i > n - 10):
				continue
			var b0: Vector3 = _track_points[i] + r0 * (side * wall_offset)
			var b1: Vector3 = _track_points[nxt] + r1 * (side * wall_offset)
			var t0: Vector3 = b0 + Vector3(0.0, wall_h, 0.0)
			var t1: Vector3 = b1 + Vector3(0.0, wall_h, 0.0)
			var u0: float = float(i) * 0.5
			var u1: float = float(i + 1) * 0.5
			if side < 0.0:
				st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
				st.set_uv(Vector2(u0, 0.0)); st.add_vertex(t0)
				st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
				st.set_uv(Vector2(u0, 0.0)); st.add_vertex(t0)
				st.set_uv(Vector2(u1, 0.0)); st.add_vertex(t1)
				st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
			else:
				st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
				st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
				st.set_uv(Vector2(u0, 0.0)); st.add_vertex(t0)
				st.set_uv(Vector2(u0, 0.0)); st.add_vertex(t0)
				st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
				st.set_uv(Vector2(u1, 0.0)); st.add_vertex(t1)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "SponsorWalls"
	mi.mesh = st.commit()
	mi.material_override = mat_sponsor
	_world_container.add_child(mi)


func _build_motocross_features(width_m: float) -> void:
	var n: int = _track_points.size()
	var mat_mud := ProceduralPBR.make_dirt_material(Color(0.20, 0.14, 0.09), true)
	var mat_stake := _make_mat(Color(0.95, 0.44, 0.10), 0.55)

	# Continuous flush mud strips following spline curvature (zero Z-fighting or cut-out boxes)
	var mud_ranges: Array[Vector2i] = [
		Vector2i(int(round(float(n) * 0.28)), int(round(float(n) * 0.34))),
		Vector2i(int(round(float(n) * 0.88)), int(round(float(n) * 0.94))),
	]
	for rng_wp in mud_ranges:
		_build_flush_mud_zone(rng_wp.x, rng_wp.y, width_m * 0.78, mat_mud)

	# Trackside orange jump markers flanking sculpted MX crests
	for crest_wp in _jump_crest_indices:
		var mid: Vector3 = _track_points[crest_wp]
		var d: Vector3 = _track_dirs[crest_wp]
		var flat_d: Vector3 = Vector3(d.x, 0.0, d.z).normalized()
		var right: Vector3 = flat_d.cross(Vector3.UP).normalized()
		_add_jump_markers(mid, right, width_m)

	# Clean course boundary stakes on outer curves for visual flow
	for i in range(0, n, 6):
		var d_prev: Vector3 = _track_dirs[(i - 2 + n) % n]
		var d_cur: Vector3 = _track_dirs[i]
		var turn: float = Vector2(d_prev.x, d_prev.z).angle_to(Vector2(d_cur.x, d_cur.z))
		if absf(turn) > 0.06:
			var flat_d: Vector3 = Vector3(d_cur.x, 0.0, d_cur.z).normalized()
			var right: Vector3 = flat_d.cross(Vector3.UP).normalized()
			var outer_side: float = -signf(turn) * (width_m * 0.5 + 0.6)
			var post := _box_node(Vector3(0.18, 1.05, 0.18), _track_points[i] + right * outer_side + Vector3(0.0, 0.52, 0.0), mat_stake)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_detail_props_container.add_child(post)


func _build_flush_mud_zone(start_wp: int, end_wp: int, mud_w: float, mat_mud: Material) -> void:
	var n: int = _track_points.size()
	if end_wp <= start_wp or n < 10:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = mud_w * 0.5
	var total_steps: int = end_wp - start_wp
	for step in range(total_steps):
		var i0: int = (start_wp + step) % n
		var i1: int = (start_wp + step + 1) % n
		var t0: float = sin(float(step) / float(total_steps) * PI)
		var t1: float = sin(float(step + 1) / float(total_steps) * PI)
		var y0: float = 0.045 * clampf(t0 * 1.8, 0.15, 1.0)
		var y1: float = 0.045 * clampf(t1 * 1.8, 0.15, 1.0)
		var r0: Vector3 = Vector3(_track_dirs[i0].x, 0.0, _track_dirs[i0].z).normalized().cross(Vector3.UP).normalized()
		var r1: Vector3 = Vector3(_track_dirs[i1].x, 0.0, _track_dirs[i1].z).normalized().cross(Vector3.UP).normalized()
		var l0: Vector3 = _track_points[i0] - r0 * hw + Vector3(0.0, y0, 0.0)
		var rr0: Vector3 = _track_points[i0] + r0 * hw + Vector3(0.0, y0, 0.0)
		var l1: Vector3 = _track_points[i1] - r1 * hw + Vector3(0.0, y1, 0.0)
		var rr1: Vector3 = _track_points[i1] + r1 * hw + Vector3(0.0, y1, 0.0)

		st.set_uv(Vector2(0.0, float(step))); st.add_vertex(l0)
		st.set_uv(Vector2(0.0, float(step + 1))); st.add_vertex(l1)
		st.set_uv(Vector2(1.0, float(step))); st.add_vertex(rr0)
		st.set_uv(Vector2(1.0, float(step))); st.add_vertex(rr0)
		st.set_uv(Vector2(0.0, float(step + 1))); st.add_vertex(l1)
		st.set_uv(Vector2(1.0, float(step + 1))); st.add_vertex(rr1)

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var sb := StaticBody3D.new()
	sb.name = "MudZone_%d" % start_wp
	sb.add_to_group("mud")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat_mud
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	sb.add_child(col)
	_world_container.add_child(sb)


func _build_distant_mountains() -> void:
	var mat_hill := _make_mat(Color(0.16, 0.32, 0.19), 0.95)
	var mat_far_hill := _make_mat(Color(0.24, 0.38, 0.32), 0.96)
	var center := Vector3(72.0, 0.0, -25.0)
	for i in range(18):
		var ang: float = float(i) * TAU / 18.0
		var dist: float = 285.0 + float((i * 37) % 90)
		var h: float = 26.0 + float((i * 23) % 34)
		var w: float = 95.0 + float((i * 19) % 45)
		var pos: Vector3 = center + Vector3(cos(ang) * dist, h * 0.32 - 2.0, sin(ang) * dist)
		var hill := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 1.4
		sm.radial_segments = 10
		sm.rings = 5
		hill.mesh = sm
		hill.position = pos
		hill.scale = Vector3(w, h, w * 0.75)
		hill.rotation.y = ang
		hill.material_override = mat_far_hill if (i % 2 == 0) else mat_hill
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_container.add_child(hill)


func _build_batched_trees_and_barriers(width_m: float, is_gp: bool) -> void:
	var n: int = _track_points.size()
	if n < 12:
		return
	var lod_scale: float = GameSettings.get_lod_distance_scale()

	# MultiMesh batched trees (1 draw call for trunks + 1 draw call for crowns!)
	var tree_transforms: Array[Transform3D] = []
	var tire_transforms: Array[Transform3D] = []

	for i in range(0, n, 4):
		var p: Vector3 = _track_points[i]
		var d: Vector3 = _track_dirs[i]
		var r: Vector3 = d.cross(Vector3.UP).normalized()
		for side in [-1.0, 1.0]:
			if side > 0.0 and is_gp and (i < 16 or i > n - 10):
				continue
			var dist_out: float = width_m * 0.5 + 14.0 + float((i * 7) % 12)
			var tp: Vector3 = p + r * (side * dist_out)
			var sc: float = 0.85 + float((i * 13) % 45) * 0.01
			tree_transforms.append(Transform3D(Basis().scaled(Vector3(sc, sc, sc)), tp))

		if is_gp:
			var prev_d: Vector3 = _track_dirs[(i - 2 + n) % n]
			var turn: float = Vector2(prev_d.x, prev_d.z).angle_to(Vector2(d.x, d.z))
			if absf(turn) > 0.06:
				var outer: float = -signf(turn) * (width_m * 0.5 + 2.2)
				tire_transforms.append(Transform3D(Basis(), p + r * outer + Vector3(0.0, 0.25, 0.0)))
				tire_transforms.append(Transform3D(Basis(), p + r * outer + Vector3(0.0, 0.62, 0.0)))

	if tree_transforms.size() > 0:
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.16
		trunk_mesh.bottom_radius = 0.28
		trunk_mesh.height = 4.6
		trunk_mesh.radial_segments = 6
		var mm_trunk := MultiMeshInstance3D.new()
		mm_trunk.name = "TreeTrunksMM"
		var mm1 := MultiMesh.new()
		mm1.transform_format = MultiMesh.TRANSFORM_3D
		mm1.mesh = trunk_mesh
		mm1.instance_count = tree_transforms.size()
		for idx in range(tree_transforms.size()):
			var xf: Transform3D = tree_transforms[idx]
			xf.origin.y += 2.2
			mm1.set_instance_transform(idx, xf)
		mm_trunk.multimesh = mm1
		mm_trunk.material_override = _make_mat(Color(0.32, 0.22, 0.13), 0.95)
		mm_trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_trunk.visibility_range_end = 155.0 * lod_scale
		mm_trunk.visibility_range_end_margin = 16.0
		_detail_props_container.add_child(mm_trunk)

		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 2.6
		crown_mesh.height = 2.2
		crown_mesh.radial_segments = 8
		crown_mesh.rings = 4
		var mm_crown := MultiMeshInstance3D.new()
		mm_crown.name = "TreeCrownsMM"
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = crown_mesh
		mm2.instance_count = tree_transforms.size()
		for idx in range(tree_transforms.size()):
			var xf: Transform3D = tree_transforms[idx]
			xf.origin.y += 4.9
			mm2.set_instance_transform(idx, xf)
		mm_crown.multimesh = mm2
		mm_crown.material_override = _make_mat(Color(0.14, 0.36, 0.15), 0.90)
		mm_crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_crown.visibility_range_end = 175.0 * lod_scale
		mm_crown.visibility_range_end_margin = 18.0
		_detail_props_container.add_child(mm_crown)

	if tire_transforms.size() > 0:
		var tm := TorusMesh.new()
		tm.outer_radius = 0.48
		tm.inner_radius = 0.22
		tm.rings = 10
		var mm_tires := MultiMeshInstance3D.new()
		mm_tires.name = "TireBarriersMM"
		var mmt := MultiMesh.new()
		mmt.transform_format = MultiMesh.TRANSFORM_3D
		mmt.mesh = tm
		mmt.instance_count = tire_transforms.size()
		for idx in range(tire_transforms.size()):
			mmt.set_instance_transform(idx, tire_transforms[idx])
		mm_tires.multimesh = mmt
		mm_tires.material_override = _make_mat(Color(0.08, 0.08, 0.10), 0.85)
		mm_tires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_tires.visibility_range_end = 125.0 * lod_scale
		mm_tires.visibility_range_end_margin = 12.0
		_detail_props_container.add_child(mm_tires)


func _build_base_terrain() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "OfftrackGround"
	ground_body.add_to_group("dirt")
	var col := CollisionShape3D.new()
	var box_col := BoxShape3D.new()
	box_col.size = Vector3(1300.0, 1.0, 1300.0)
	col.shape = box_col
	ground_body.position = Vector3(0.0, -0.58, 0.0)
	ground_body.add_child(col)

	var mesh := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(1300.0, 1.0, 1300.0)
	mesh.mesh = m
	if active_mode == RaceSession.RaceMode.CIRCUIT_GP:
		mesh.material_override = ProceduralPBR.make_grass_material(Color(0.22, 0.36, 0.16))
	else:
		mesh.material_override = ProceduralPBR.make_dirt_material(Color(0.32, 0.26, 0.16), false)
	ground_body.add_child(mesh)
	_world_container.add_child(ground_body)


func _add_track_box(xf: Transform3D, box_size: Vector3, mat: StandardMaterial3D, group_name: String) -> void:
	var sb := StaticBody3D.new()
	sb.transform = xf
	sb.add_to_group(group_name)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	_world_container.add_child(sb)


func _add_jump_markers(mid: Vector3, right: Vector3, width_m: float) -> void:
	var marker_mat := _make_mat(Color(0.96, 0.52, 0.10), 0.35)
	marker_mat.emission_enabled = true
	marker_mat.emission = Color(0.96, 0.45, 0.08)
	marker_mat.emission_energy_multiplier = 1.4
	for side in [-1.0, 1.0]:
		var post := _box_node(Vector3(0.42, 3.0, 0.42), mid + right * (side * (width_m * 0.5 + 0.5)) + Vector3(0.0, 1.4, 0.0), marker_mat)
		_world_container.add_child(post)


func _build_start_finish_gantry(width_m: float, is_gp: bool) -> void:
	if _track_points.is_empty():
		return
	var p: Vector3 = _track_points[0]
	var d: Vector3 = _track_dirs[0]
	var arch := Node3D.new()
	arch.name = "StartFinishGantry"
	arch.transform = Transform3D(Basis.looking_at(d, Vector3.UP), p)

	var pillar_mat := _make_mat(Color(0.20, 0.22, 0.26), 0.42)
	var banner_mat: Material = ProceduralPBR.make_sponsor_banner_material() if is_gp else _make_mat(Color(0.92, 0.35, 0.08), 0.4)
	var half_span: float = width_m * 0.5 + 1.4
	for sx in [-half_span, half_span]:
		arch.add_child(_box_node(Vector3(0.65, 6.4, 0.65), Vector3(sx, 3.2, 0.0), pillar_mat))
	arch.add_child(_box_node(Vector3(half_span * 2.0 + 1.0, 1.45, 0.75), Vector3(0.0, 5.7, 0.0), banner_mat))

	# Starting Lights Pod Row
	var pod_mat := _make_mat(Color(0.07, 0.08, 0.10), 0.4)
	arch.add_child(_box_node(Vector3(4.6, 0.55, 0.42), Vector3(0.0, 4.75, 0.15), pod_mat))
	var red_light := _make_mat(Color(0.92, 0.14, 0.14), 0.3)
	red_light.emission_enabled = true
	red_light.emission = Color(0.95, 0.12, 0.12)
	red_light.emission_energy_multiplier = 1.6 if state == RaceState.COUNTDOWN else 0.15
	for l_i in range(5):
		arch.add_child(_box_node(Vector3(0.32, 0.32, 0.12), Vector3(-1.6 + float(l_i) * 0.8, 4.75, 0.34), red_light))

	_world_container.add_child(arch)


func _build_gp_pit_lane() -> void:
	var n: int = _track_points.size()
	if n < 24:
		return
	var mat_pit := ProceduralPBR.make_asphalt_material(Color(0.17, 0.24, 0.32), 0.76)
	var pit_sign_mat := _make_mat(Color(0.16, 0.72, 0.96), 0.4)
	pit_sign_mat.emission_enabled = true
	pit_sign_mat.emission = Color(0.16, 0.72, 0.96)
	pit_sign_mat.emission_energy_multiplier = 1.1

	for i in range(n - 10, n + 16):
		var idx: int = (i + n) % n
		var p0: Vector3 = _track_points[idx]
		var p1: Vector3 = _track_points[(idx + 1) % n]
		var d: Vector3 = _track_dirs[idx]
		var r: Vector3 = d.cross(Vector3.UP).normalized()
		var seg_len: float = maxf(1.5, p0.distance_to(p1))
		var pit_mid: Vector3 = (p0 + p1) * 0.5 + r * 11.6 - Vector3(0.0, 0.35, 0.0)
		var sb := StaticBody3D.new()
		sb.transform = Transform3D(Basis.looking_at(d, Vector3.UP), pit_mid)
		sb.add_to_group("asphalt")
		sb.add_to_group("pit_lane")
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(7.2, 0.7, seg_len + 0.8)
		col.shape = shape
		sb.add_child(col)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(7.2, 0.7, seg_len + 0.8)
		mi.mesh = bm
		mi.material_override = mat_pit
		sb.add_child(mi)
		_world_container.add_child(sb)

		if idx == 4:
			var arch := _box_node(Vector3(7.4, 0.65, 0.4), pit_mid + Vector3(0.0, 3.8, 0.0), pit_sign_mat)
			arch.transform = Transform3D(Basis.looking_at(d, Vector3.UP), pit_mid + Vector3(0.0, 3.8, 0.0))
			_world_container.add_child(arch)


func _build_checkpoint_gate(wp_idx: int, is_start_finish: bool) -> void:
	var p: Vector3 = _track_points[wp_idx]
	var d: Vector3 = _track_dirs[wp_idx]
	var w: float = _track_widths[wp_idx]
	var xf := Transform3D(Basis.looking_at(d, Vector3.UP), p)
	var gate := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(w, 2.8, 0.16)
	gate.mesh = gm
	gate.transform = Transform3D(xf.basis, p + Vector3(0.0, 1.4, 0.0))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.albedo_color = Color(0.25, 0.52, 0.85, 0.06) if not is_start_finish else Color(0.95, 0.95, 0.95, 0.12)
	gate.material_override = mat
	_world_container.add_child(gate)
	_checkpoint_visuals.append(gate)


func _box_node(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	return mi


func _make_mat(col: Color, rough: float, transparent: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _get_control_points(mode: int, layout_idx: int) -> Array[Vector3]:
	if mode == RaceSession.RaceMode.MOTOCROSS:
		if layout_idx == 1:
			return [
				Vector3(0, 0.0, 20), Vector3(0, 0.0, -45), Vector3(24, 3.0, -95),
				Vector3(78, 5.5, -90), Vector3(105, 3.5, -35), Vector3(68, 1.2, 5),
				Vector3(98, 2.2, 55), Vector3(58, 1.5, 108), Vector3(-12, 0.5, 95),
				Vector3(-18, 0.0, 58),
			]
		return [
			Vector3(0, 0.0, 22), Vector3(0, 0.0, -55), Vector3(38, 1.8, -110),
			Vector3(95, 2.5, -82), Vector3(82, 1.2, -18), Vector3(115, 0.4, 36),
			Vector3(65, 0.8, 96), Vector3(6, 0.2, 88),
		]

	if layout_idx == 1:
		return [
			Vector3(0, 0.0, 45), Vector3(0, 0.0, -85), Vector3(34, 0.0, -145),
			Vector3(108, 1.2, -140), Vector3(138, 1.8, -75), Vector3(94, 0.6, -24),
			Vector3(128, 0.0, 42), Vector3(82, 0.0, 106), Vector3(14, 0.0, 102),
		]

	return [
		Vector3(0, 0.0, 55), Vector3(0, 0.0, -115), Vector3(46, 0.0, -172),
		Vector3(128, 0.0, -162), Vector3(156, 0.0, -92), Vector3(106, 0.0, -32),
		Vector3(145, 0.0, 38), Vector3(92, 0.0, 114), Vector3(18, 0.0, 112),
	]


func _catmull_rom_closed(pts: Array[Vector3], steps_per_seg: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var n: int = pts.size()
	if n < 3:
		return pts.duplicate()
	for i in range(n):
		var p0: Vector3 = pts[(i - 1 + n) % n]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[(i + 1) % n]
		var p3: Vector3 = pts[(i + 2) % n]
		for s in range(steps_per_seg):
			var t: float = float(s) / float(steps_per_seg)
			var t2: float = t * t
			var t3: float = t2 * t
			var q: Vector3 = 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			out.append(q)
	return out
