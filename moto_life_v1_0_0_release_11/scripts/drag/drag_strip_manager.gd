class_name DragStripManager
extends Node3D
## Manages the Phase 3 Drag Racing Strip (201m, 402m, 805m, 1000m, 2000m),
## 3D Christmas Tree starting lights, false-start detection, reaction time,
## 0-60/0-100 km/h splits, trap speed, and side-by-side AI opponent racing.

signal race_state_changed(state_name: String, banner_text: String)
signal race_telemetry(data: Dictionary)
signal race_finished(results: Dictionary)

enum RaceState { IDLE, WAITING_FOR_PLAYERS, COUNTDOWN, RACING, FALSE_START, FINISHED }

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var player_bike: MotorcycleController = $PlayerBike
@onready var ai_bike: MotorcycleController = $AIBike
@onready var camera_rig: MotorcycleCamera = $CameraRig
@onready var drag_hud: DragHUD = $DragHUD

var selected_distance_m: int = 402
var selected_ai_difficulty: int = 0
var state: RaceState = RaceState.IDLE

var _strip_container: Node3D
var _finish_arch: Node3D
var _bulb_mats: Dictionary = {} # "amber1", "amber2", "amber3", "green", "red" -> StandardMaterial3D

var _countdown_timer: float = 0.0
var _countdown_step: int = 0
var _race_elapsed_s: float = 0.0

var _player_reacted: bool = false
var _player_reaction_s: float = -1.0
var _player_t60_s: float = -1.0
var _player_t100_s: float = -1.0
var _player_et_s: float = -1.0
var _player_trap_kmh: float = 0.0

var _ai_data: Dictionary = {}
var _ai_et_s: float = -1.0
var _ai_trap_kmh: float = 0.0
var _ai_launched: bool = false
var _results_sent: bool = false


func _ready() -> void:
	_ensure_nodes()
	_build_drag_strip()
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
	if ai_bike == null:
		ai_bike = get_node_or_null("AIBike") as MotorcycleController
	if camera_rig == null:
		camera_rig = get_node_or_null("CameraRig") as MotorcycleCamera
	if drag_hud == null:
		drag_hud = get_node_or_null("DragHUD") as DragHUD


func _apply_graphics() -> void:
	if sun_light:
		sun_light.shadow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
	if world_env and world_env.environment:
		world_env.environment.fog_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		world_env.environment.glow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		world_env.environment.glow_intensity = 0.55


func start_race(distance_m: int, ai_difficulty: int) -> void:
	_ensure_nodes()
	selected_distance_m = distance_m
	selected_ai_difficulty = ai_difficulty
	_setup_racers()

	if _finish_arch:
		_finish_arch.position = Vector3(0.0, 0.0, -float(selected_distance_m))

	_reset_timers_and_lights()
	if NetworkManager.is_online_match and not NetworkManager.is_match_countdown_started():
		state = RaceState.WAITING_FOR_PLAYERS
		var counts := NetworkManager.get_map_load_counts()
		race_state_changed.emit("WAITING", _format_waiting_banner(int(counts["loaded"]), int(counts["total"]), counts["waiting_names"]))
		NetworkManager.notify_map_loaded()
	else:
		_begin_tree_countdown()


func _begin_tree_countdown() -> void:
	state = RaceState.COUNTDOWN
	_countdown_timer = 0.75
	_countdown_step = 0
	race_state_changed.emit("COUNTDOWN", "STAGE AT THE LINE — WAIT FOR GREEN")


func _format_waiting_banner(loaded_count: int, total_count: int, waiting_names: Array) -> String:
	if waiting_names.is_empty():
		return "ALL RIDERS ON MAP (%d/%d) — STARTING COUNTDOWN..." % [loaded_count, total_count]
	return "WAITING FOR RIDERS ON MAP (%d/%d): %s" % [loaded_count, total_count, ", ".join(waiting_names)]


func _on_mp_map_load_progress(loaded_count: int, total_count: int, waiting_names: Array) -> void:
	if state == RaceState.WAITING_FOR_PLAYERS:
		race_state_changed.emit("WAITING", _format_waiting_banner(loaded_count, total_count, waiting_names))


func _on_mp_countdown_started() -> void:
	if state == RaceState.WAITING_FOR_PLAYERS:
		_begin_tree_countdown()


func abort_to_lobby() -> void:
	_ensure_nodes()
	state = RaceState.IDLE
	_reset_timers_and_lights()
	_setup_racers()
	race_state_changed.emit("IDLE", "")


func _setup_racers() -> void:
	_ensure_nodes()
	if player_bike == null or ai_bike == null:
		return

	var p_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	if p_spec == null:
		p_spec = GarageManager.get_base_spec("kalye_125")
	player_bike.is_ai_controlled = false
	player_bike.setup_vehicle(GarageManager.active_bike_id, GarageManager.get_active_config(), p_spec, GarageManager.get_active_exhaust_profile())
	player_bike.reset_to_grid(Vector3(-2.2, 0.36, 0.0), 0.0)

	var remote_peers: Array[Dictionary] = []
	if NetworkManager.is_online_match:
		remote_peers = NetworkManager.get_remote_peers_list()
	if NetworkManager.is_online_match and not remote_peers.is_empty():
		var rival: Dictionary = remote_peers[0]
		var rival_bike_id: String = str(rival.get("bikeId", "kalye_125"))
		var r_spec: MotorcycleSpec = GarageManager.get_base_spec(rival_bike_id)
		var r_cfg: Dictionary = rival.get("config", GarageManager._create_default_config(rival_bike_id))
		_ai_data = {
			"label": "%s (%s)" % [str(rival.get("riderTag", "Online Rival")), str(rival.get("playerId", "ONLINE"))],
			"bike_id": rival_bike_id,
			"reward_mc": 2800,
			"is_remote_player": true,
		}
		ai_bike.is_ai_controlled = true
		ai_bike.is_remote_puppet = true
		ai_bike.freeze = true
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 0.0
		ai_bike.ai_rear_brake = 0.0
		ai_bike.setup_vehicle(rival_bike_id, r_cfg, r_spec, 1)
		ai_bike.reset_to_grid(Vector3(2.2, 0.36, 0.0), 0.0)
	else:
		ai_bike.is_remote_puppet = false
		ai_bike.freeze = false
		_ai_data = DragRecords.build_ai_opponent(selected_ai_difficulty, selected_distance_m)
		ai_bike.is_ai_controlled = true
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 1.0
		ai_bike.ai_rear_brake = 1.0
		ai_bike.ai_steer = 0.0
		ai_bike.setup_vehicle(_ai_data["bike_id"], _ai_data["config"], _ai_data["spec"], selected_ai_difficulty)
		ai_bike.reset_to_grid(Vector3(2.2, 0.36, 0.0), 0.0)


func _reset_timers_and_lights() -> void:
	_race_elapsed_s = 0.0
	_player_reacted = false
	_player_reaction_s = -1.0
	_player_t60_s = -1.0
	_player_t100_s = -1.0
	_player_et_s = -1.0
	_player_trap_kmh = 0.0
	_ai_et_s = -1.0
	_ai_trap_kmh = 0.0
	_ai_launched = false
	_results_sent = false
	_set_all_bulbs(false, false, false, false, false)


func _physics_process(delta: float) -> void:
	if state == RaceState.IDLE:
		# Hold both bikes calmly at starting line while lobby is open
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 1.0
		ai_bike.ai_rear_brake = 1.0
		return

	var player_dist_m: float = maxf(0.0, -player_bike.global_position.z)
	var is_remote_rival: bool = bool(_ai_data.get("is_remote_player", false))
	if is_remote_rival:
		var remote_list := NetworkManager.get_remote_peers_list()
		if not remote_list.is_empty():
			var rival: Dictionary = remote_list[0]
			var r_spd_kmh: float = maxf(0.0, float(rival.get("speedKmh", 0.0)))
			var r_spd_mps: float = r_spd_kmh / 3.6
			var r_rpm: float = float(rival.get("rpm", 1650.0))
			var r_braking: bool = bool(rival.get("brakeActive", false))
			var remote_prog: float = maxf(0.0, float(rival.get("progressM", 0.0)))
			var target_y: float = 0.36
			if typeof(rival.get("pos")) == TYPE_VECTOR3 and (rival["pos"] as Vector3) != Vector3.ZERO:
				var rpos: Vector3 = rival["pos"]
				target_y = clampf(rpos.y, 0.25, 4.0)
				remote_prog = maxf(remote_prog, -rpos.z)

			var r_finish: float = float(rival.get("finishTimeS", -1.0))
			if r_finish > 0.0 and _ai_et_s < 0.0:
				_ai_et_s = r_finish
				_ai_trap_kmh = float(rival.get("trapSpeedKmh", r_spd_kmh))

			if (state == RaceState.WAITING_FOR_PLAYERS or state == RaceState.COUNTDOWN) and remote_prog < 0.2 and r_spd_kmh < 2.5:
				ai_bike.global_position = Vector3(2.2, 0.36, 0.0)
				ai_bike.set_remote_puppet_telemetry(0.0, r_rpm, 0.0, true, delta)
			else:
				var rx_ms: int = int(rival.get("lastRxMsec", 0))
				var age_s: float = clampf(float(Time.get_ticks_msec() - rx_ms) / 1000.0, 0.0, 0.75) if rx_ms > 0 else 0.0
				if state == RaceState.FINISHED or r_finish > 0.0:
					age_s = minf(age_s, 0.25)
				var predicted_prog: float = remote_prog + r_spd_mps * age_s
				var target_z: float = -predicted_prog
				var cur_z: float = ai_bike.global_position.z
				# Advance smoothly at reported velocity between packets, then gently correct drift
				var adv_z: float = cur_z - (ai_bike.speed_mps * delta)
				var err_z: float = target_z - adv_z
				var blend_rate: float = 12.0 if absf(err_z) > 28.0 else 5.5
				var next_z: float = lerpf(adv_z, target_z, clampf(delta * blend_rate, 0.0, 1.0))
				# Prevent backward micro-jitter during forward drag run
				if state == RaceState.RACING and next_z > cur_z:
					next_z = cur_z
				var next_y: float = lerpf(ai_bike.global_position.y, target_y, clampf(delta * 10.0, 0.0, 1.0))
				ai_bike.global_position = Vector3(2.2, next_y, next_z)
				ai_bike.set_remote_puppet_telemetry(r_spd_kmh, r_rpm, 0.0, r_braking, delta)

	var ai_dist_m: float = maxf(0.0, -ai_bike.global_position.z)

	if state == RaceState.WAITING_FOR_PLAYERS:
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 1.0
		ai_bike.ai_rear_brake = 1.0
		if absf(player_bike.global_position.z) > 0.15 or absf(player_bike.global_position.x - (-2.2)) > 0.25:
			player_bike.reset_to_grid(Vector3(-2.2, 0.36, 0.0), 0.0)
		race_telemetry.emit({
			"state": state,
			"elapsed_s": 0.0,
			"player_dist_m": 0.0,
			"ai_dist_m": 0.0,
			"target_dist_m": selected_distance_m,
			"speed_kmh": 0.0,
			"rpm": player_bike.engine_rpm,
			"max_rpm": player_bike.spec.max_rpm if player_bike.spec else 8800.0,
			"gear": player_bike.current_gear,
			"cvt_ratio": player_bike.cvt_ratio,
			"lean_deg": player_bike.lean_angle_deg,
		})
		return

	if state == RaceState.COUNTDOWN:
		# Keep AI firmly staged until green light
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 1.0
		ai_bike.ai_rear_brake = 1.0

		if NetworkManager.is_online_match:
			NetworkManager.send_live_telemetry(player_bike.global_position, player_bike.global_rotation.y, player_bike.speed_kmh, player_bike.engine_rpm, player_dist_m, 1)

		# False-start detection: crossing start beam (> 0.35m) before Green
		if -player_bike.global_position.z > 0.35:
			state = RaceState.FALSE_START
			_set_all_bulbs(false, false, false, false, true)
			race_state_changed.emit("FALSE_START", "FALSE START — JUMPED THE LIGHT!")
			_finish_with_false_start()
			return

		_countdown_timer -= delta
		if _countdown_timer <= 0.0:
			_countdown_step += 1
			match _countdown_step:
				1:
					_set_all_bulbs(true, false, false, false, false)
					_countdown_timer = 0.55
					race_state_changed.emit("COUNTDOWN", "READY...")
				2:
					_set_all_bulbs(true, true, false, false, false)
					_countdown_timer = 0.55
					race_state_changed.emit("COUNTDOWN", "SET...")
				3:
					_set_all_bulbs(true, true, true, false, false)
					_countdown_timer = 0.55
					race_state_changed.emit("COUNTDOWN", "WAIT FOR GREEN...")
				4:
					_set_all_bulbs(false, false, false, true, false)
					state = RaceState.RACING
					_race_elapsed_s = 0.0
					race_state_changed.emit("RACING", "GO!")

	elif state == RaceState.RACING:
		_race_elapsed_s += delta

		# Player reaction time, 0-60, 0-100 splits
		if not _player_reacted and (player_dist_m > 0.15 or player_bike.speed_kmh > 2.0):
			_player_reacted = true
			_player_reaction_s = _race_elapsed_s

		if _player_t60_s < 0.0 and player_bike.speed_kmh >= 60.0:
			_player_t60_s = _race_elapsed_s
		if _player_t100_s < 0.0 and player_bike.speed_kmh >= 100.0:
			_player_t100_s = _race_elapsed_s

		if NetworkManager.is_online_match:
			NetworkManager.send_live_telemetry(player_bike.global_position, player_bike.global_rotation.y, player_bike.speed_kmh, player_bike.engine_rpm, player_dist_m, 1)

		if not is_remote_rival:
			# AI Launch & Straight-Line Lane Control
			var ai_delay: float = float(_ai_data.get("reaction_delay", 0.25))
			if not _ai_launched and _race_elapsed_s >= ai_delay:
				_ai_launched = true

			if _ai_launched and _ai_et_s < 0.0:
				ai_bike.ai_front_brake = 0.0
				ai_bike.ai_rear_brake = 0.0
				ai_bike.ai_throttle = float(_ai_data.get("throttle_cap", 0.95))
				# Keep AI centered in right lane X = +2.2
				var lane_err: float = 2.2 - ai_bike.global_position.x
				var heading_err: float = ai_bike.global_rotation.y
				ai_bike.ai_steer = clampf(lane_err * 0.28 + heading_err * 1.4, -0.4, 0.4)
			elif _ai_et_s >= 0.0:
				# AI crossed finish: coast & brake smoothly
				ai_bike.ai_throttle = 0.0
				ai_bike.ai_front_brake = 0.75
				ai_bike.ai_rear_brake = 0.65
				ai_bike.ai_steer = clampf((2.2 - ai_bike.global_position.x) * 0.2, -0.3, 0.3)

		# Keep player inside strip safety boundary (soft clamp if crossing center barrier extremes)
		if player_dist_m >= float(selected_distance_m) and _player_et_s < 0.0:
			_player_et_s = _race_elapsed_s
			_player_trap_kmh = player_bike.speed_kmh

		if not is_remote_rival and ai_dist_m >= float(selected_distance_m) and _ai_et_s < 0.0:
			_ai_et_s = _race_elapsed_s
			_ai_trap_kmh = ai_bike.speed_kmh

		if _player_et_s >= 0.0 and not _results_sent:
			_finalize_race()

	elif state == RaceState.FINISHED:
		# Slow AI down cleanly in shutdown area
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 0.65
		ai_bike.ai_rear_brake = 0.65

	race_telemetry.emit({
		"state": state,
		"elapsed_s": _race_elapsed_s,
		"player_dist_m": player_dist_m,
		"ai_dist_m": ai_dist_m,
		"target_dist_m": selected_distance_m,
		"speed_kmh": player_bike.speed_kmh,
		"rpm": player_bike.engine_rpm,
		"max_rpm": player_bike.spec.max_rpm if player_bike.spec else 8800.0,
		"gear": player_bike.current_gear,
		"cvt_ratio": player_bike.cvt_ratio,
		"lean_deg": player_bike.lean_angle_deg,
	})


func _build_drag_match_mode() -> String:
	if NetworkManager.is_online_match:
		return "DRAG_CLOUD" if NetworkManager.is_cloud_transport() else "DRAG_LAN"
	return "DRAG_SOLO"


func _build_drag_opponents_summary(est_ai_et: float) -> String:
	if NetworkManager.is_online_match and NetworkManager.peers.size() > 1:
		var my_key := NetworkManager.get_my_peer_key()
		var names: PackedStringArray = []
		for k in NetworkManager.peers.keys():
			if str(k) == my_key:
				continue
			var p: Dictionary = NetworkManager.peers[k]
			var tag := str(p.get("riderTag", "Rider"))
			var fet := float(p.get("finishTimeS", -1.0))
			if fet > 0.0:
				names.append("%s (%.2fs)" % [tag, fet])
			else:
				names.append(tag)
		if not names.is_empty():
			return "vs " + ", ".join(names)
	var rival_lbl := str(_ai_data.get("label", "AI Opponent"))
	if est_ai_et > 0.0:
		return "vs %s (%.2fs)" % [rival_lbl, est_ai_et]
	return "vs %s" % rival_lbl


func _finish_with_false_start() -> void:
	_results_sent = true
	if NetworkManager.is_online_match:
		NetworkManager.report_race_finish(-1.0, 0.0, 0.0, true, float(selected_distance_m))

	var is_bet_match := NetworkManager.is_online_match and NetworkManager.active_match_bet_mc > 0
	var bet_mc := NetworkManager.active_match_bet_mc if is_bet_match else 0
	var p_count := maxi(2, NetworkManager.peers.size()) if NetworkManager.is_online_match else 2
	var log_entry := WalletManager.record_match_log({
		"mode": _build_drag_match_mode(),
		"trackLabel": "%dm Drag Strip" % selected_distance_m,
		"bikeId": GarageManager.active_bike_id,
		"roomCode": NetworkManager.room_code if NetworkManager.is_online_match else "",
		"rank": p_count,
		"playerCount": p_count,
		"won": false,
		"falseStart": true,
		"elapsedTimeS": 0.0,
		"trapSpeedKmh": 0.0,
		"betMc": bet_mc,
		"prizeMc": 0,
		"netMc": -bet_mc,
		"opponentsSummary": _build_drag_opponents_summary(-1.0),
	})
	FirebaseClient.save_cloud_match_log(log_entry)

	race_finished.emit({
		"match_id": str(log_entry.get("matchId", "")),
		"false_start": true,
		"won": false,
		"distance_m": selected_distance_m,
		"player_et_s": -1.0,
		"player_trap_kmh": 0.0,
		"reaction_s": -1.0,
		"t0_60": -1.0,
		"t0_100": -1.0,
		"ai_et_s": -1.0,
		"ai_trap_kmh": 0.0,
		"ai_label": str(_ai_data.get("label", "AI Opponent")),
		"reward_mc": 0,
		"bet_active": is_bet_match,
		"bet_mc": NetworkManager.active_match_bet_mc,
		"pot_mc": NetworkManager.active_match_pot_mc,
		"new_record": false,
	})


func _finalize_race() -> void:
	_results_sent = true
	state = RaceState.FINISHED

	var won: bool = (_ai_et_s < 0.0) or (_player_et_s <= _ai_et_s)
	var est_ai_et: float = _ai_et_s
	var est_ai_trap: float = _ai_trap_kmh
	if est_ai_et < 0.0:
		if bool(_ai_data.get("is_remote_player", false)):
			est_ai_et = _player_et_s + 0.45
			est_ai_trap = _player_trap_kmh * 0.96
		else:
			var ai_dist_left: float = maxf(0.1, float(selected_distance_m) - maxf(0.0, -ai_bike.global_position.z))
			var ai_spd: float = maxf(10.0, ai_bike.speed_mps)
			est_ai_et = _race_elapsed_s + (ai_dist_left / ai_spd)
			est_ai_trap = ai_bike.speed_kmh

	var is_bet_match: bool = NetworkManager.is_online_match and NetworkManager.active_match_bet_mc > 0
	var reward: int = 0
	if not is_bet_match:
		reward = int(_ai_data.get("reward_mc", 1500)) if won else int(round(float(_ai_data.get("reward_mc", 1500)) * 0.25))
		var mode_tag: String = "Online Drag" if NetworkManager.is_online_match else "Drag"
		GarageManager.award_mc(reward, "%s %dm %s" % [mode_tag, selected_distance_m, "Victory" if won else "Run"])

	var bike_name: String = player_bike.spec.display_name if player_bike.spec else "Motorcycle"
	var is_pb: bool = DragRecords.submit_run(
		selected_distance_m,
		_player_et_s,
		_player_trap_kmh,
		maxf(0.0, _player_reaction_s),
		_player_t60_s,
		_player_t100_s,
		bike_name
	)

	if NetworkManager.is_online_match:
		NetworkManager.report_race_finish(_player_et_s, _player_trap_kmh, maxf(0.0, _player_reaction_s), false, float(selected_distance_m))

	var bet_mc := NetworkManager.active_match_bet_mc if is_bet_match else 0
	var p_count := maxi(2, NetworkManager.peers.size()) if NetworkManager.is_online_match else 2
	var init_rank := 1 if won else 2
	var log_entry := WalletManager.record_match_log({
		"mode": _build_drag_match_mode(),
		"trackLabel": "%dm Drag Strip" % selected_distance_m,
		"bikeId": GarageManager.active_bike_id,
		"roomCode": NetworkManager.room_code if NetworkManager.is_online_match else "",
		"rank": init_rank,
		"playerCount": p_count,
		"won": won,
		"falseStart": false,
		"elapsedTimeS": maxf(0.0, _player_et_s),
		"trapSpeedKmh": maxf(0.0, _player_trap_kmh),
		"betMc": bet_mc,
		"prizeMc": reward,
		"netMc": reward - bet_mc,
		"opponentsSummary": _build_drag_opponents_summary(est_ai_et),
	})
	FirebaseClient.save_cloud_match_log(log_entry)

	race_state_changed.emit("FINISHED", "VICTORY!" if (won and not is_bet_match) else "FINISHED")
	race_finished.emit({
		"match_id": str(log_entry.get("matchId", "")),
		"false_start": false,
		"won": won,
		"distance_m": selected_distance_m,
		"player_et_s": _player_et_s,
		"player_trap_kmh": _player_trap_kmh,
		"reaction_s": maxf(0.0, _player_reaction_s),
		"t0_60": _player_t60_s,
		"t0_100": _player_t100_s,
		"ai_et_s": est_ai_et,
		"ai_trap_kmh": est_ai_trap,
		"ai_label": str(_ai_data.get("label", "AI Opponent")),
		"reward_mc": reward,
		"bet_active": is_bet_match,
		"bet_mc": NetworkManager.active_match_bet_mc,
		"pot_mc": NetworkManager.active_match_pot_mc,
		"new_record": is_pb,
	})


func _set_all_bulbs(a1: bool, a2: bool, a3: bool, grn: bool, red: bool) -> void:
	_set_bulb("amber1", a1, Color(1.0, 0.72, 0.08))
	_set_bulb("amber2", a2, Color(1.0, 0.72, 0.08))
	_set_bulb("amber3", a3, Color(1.0, 0.72, 0.08))
	_set_bulb("green", grn, Color(0.15, 0.95, 0.35))
	_set_bulb("red", red, Color(0.98, 0.14, 0.14))


func _set_bulb(key: String, lit: bool, col: Color) -> void:
	if not _bulb_mats.has(key):
		return
	var mat: StandardMaterial3D = _bulb_mats[key]
	mat.emission_energy_multiplier = 4.2 if lit else 0.08
	mat.albedo_color = col if lit else col * 0.25


func _build_drag_strip() -> void:
	_strip_container = Node3D.new()
	_strip_container.name = "StripGeometry"
	add_child(_strip_container)

	var mat_grass := ProceduralPBR.make_grass_material(Color(0.19, 0.33, 0.16))
	var mat_asphalt := ProceduralPBR.make_track_asphalt_material(Color(0.23, 0.24, 0.26), 0.64)
	var mat_pad := ProceduralPBR.make_asphalt_material(Color(0.08, 0.09, 0.10), 0.56)
	var mat_wall := ProceduralPBR.make_concrete_material(Color(0.54, 0.56, 0.59))
	var mat_sponsor := ProceduralPBR.make_sponsor_banner_material()
	var mat_checker := ProceduralPBR.make_checkered_material()
	var mat_crowd := ProceduralPBR.make_crowd_material()
	var mat_white := _mat(Color(0.92, 0.94, 0.96), 0.60)
	var mat_orange := _mat(Color(0.92, 0.42, 0.10), 0.45)

	# Ground extending 2,600m
	_static_box("StripGround", Vector3(460.0, 1.0, 2700.0), Vector3(0.0, -0.5, -1200.0), mat_grass)

	# UV-mapped Drag Strip Road Surface (12m wide, Z = +50 to -2450)
	_build_uv_road_slab("DragAsphalt", 12.0, 50.0, -2450.0, 0.12, mat_asphalt)

	# Launch rubber pad
	_static_box("LaunchPad", Vector3(10.0, 0.126, 22.0), Vector3(0.0, 0.064, -5.0), mat_pad)
	# Side barriers with sponsor banners
	_static_box("BarrierLeft", Vector3(0.6, 1.0, 2500.0), Vector3(-6.4, 0.5, -1200.0), mat_sponsor)
	_static_box("BarrierRight", Vector3(0.6, 1.0, 2500.0), Vector3(6.4, 0.5, -1200.0), mat_sponsor)

	var lod_scale: float = GameSettings.get_lod_distance_scale()

	# Center lane divider dashes (LOD culled + shadow off)
	for i in range(120):
		var z_pos: float = -float(i) * 20.0
		var dash_mi := _mesh_box("Dash_%d" % i, Vector3(0.18, 0.02, 7.5), Vector3(0.0, 0.132, z_pos), mat_white)
		dash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dash_mi.visibility_range_end = 115.0 * lod_scale
		dash_mi.visibility_range_end_margin = 10.0

	# Start Line checkered/white stripe
	var start_line := _mesh_box("StartLine", Vector3(11.6, 0.024, 0.9), Vector3(0.0, 0.135, 0.0), mat_checker)
	start_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Distance Marker Boards along barriers (201m, 402m, 805m, 1000m, 2000m)
	for dist in DragRecords.DISTANCES:
		var ml := _mesh_box("MarkerL_%d" % dist, Vector3(0.25, 1.2, 2.2), Vector3(-6.1, 1.4, -float(dist)), mat_orange)
		var mr := _mesh_box("MarkerR_%d" % dist, Vector3(0.25, 1.2, 2.2), Vector3(6.1, 1.4, -float(dist)), mat_orange)
		ml.visibility_range_end = 180.0 * lod_scale
		mr.visibility_range_end = 180.0 * lod_scale

	# Covered Spectator Grandstands near Start & 201m
	for g in range(3):
		var gz: float = -24.0 - float(g) * 32.0
		for tier in range(3):
			var sl := _mesh_box("StandL_%d_%d" % [g, tier], Vector3(2.0, 0.75, 24.0), Vector3(-11.5 - float(tier) * 1.9, 0.5 + float(tier) * 0.75, gz), mat_wall)
			var sr := _mesh_box("StandR_%d_%d" % [g, tier], Vector3(2.0, 0.75, 24.0), Vector3(11.5 + float(tier) * 1.9, 0.5 + float(tier) * 0.75, gz), mat_wall)
			sl.visibility_range_end = 220.0 * lod_scale
			sr.visibility_range_end = 220.0 * lod_scale
		var crowd_l := _mesh_box("CrowdL_%d" % g, Vector3(5.2, 0.2, 23.0), Vector3(-13.4, 2.1, gz), mat_crowd)
		crowd_l.rotation.z = deg_to_rad(-20.0)
		crowd_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crowd_l.visibility_range_end = 175.0 * lod_scale
		var crowd_r := _mesh_box("CrowdR_%d" % g, Vector3(5.2, 0.2, 23.0), Vector3(13.4, 2.1, gz), mat_crowd)
		crowd_r.rotation.z = deg_to_rad(20.0)
		crowd_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crowd_r.visibility_range_end = 175.0 * lod_scale

	# Batched MultiMesh Stadium Floodlight Towers
	var mat_steel := _mat(Color(0.24, 0.26, 0.30), 0.45)
	mat_steel.metallic = 0.75
	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.96, 0.88)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.96, 0.88)
	mat_lamp.emission_energy_multiplier = 2.2

	var tower_mesh := BoxMesh.new()
	tower_mesh.size = Vector3(0.35, 12.0, 0.35)
	var mm_towers := MultiMeshInstance3D.new()
	var mmt := MultiMesh.new()
	mmt.transform_format = MultiMesh.TRANSFORM_3D
	mmt.mesh = tower_mesh
	mmt.instance_count = 16
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(1.4, 0.55, 2.2)
	var mm_lamps := MultiMeshInstance3D.new()
	var mml := MultiMesh.new()
	mml.transform_format = MultiMesh.TRANSFORM_3D
	mml.mesh = lamp_mesh
	mml.instance_count = 16
	for f in range(8):
		var fz: float = -float(f) * 65.0
		mmt.set_instance_transform(f * 2, Transform3D(Basis(), Vector3(-10.0, 6.0, fz)))
		mmt.set_instance_transform(f * 2 + 1, Transform3D(Basis(), Vector3(10.0, 6.0, fz)))
		mml.set_instance_transform(f * 2, Transform3D(Basis(), Vector3(-9.4, 12.0, fz)))
		mml.set_instance_transform(f * 2 + 1, Transform3D(Basis(), Vector3(9.4, 12.0, fz)))
	mm_towers.multimesh = mmt
	mm_towers.material_override = mat_steel
	mm_towers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mm_towers.visibility_range_end = 210.0 * lod_scale
	mm_lamps.multimesh = mml
	mm_lamps.material_override = mat_lamp
	mm_lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mm_lamps.visibility_range_end = 210.0 * lod_scale
	_strip_container.add_child(mm_towers)
	_strip_container.add_child(mm_lamps)

	# Distant green hills backdrop
	var mat_hill := _mat(Color(0.18, 0.33, 0.20), 0.95)
	for h_i in range(8):
		var hill := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 1.0
		hm.height = 1.4
		hm.radial_segments = 8
		hill.mesh = hm
		hill.position = Vector3(-180.0 + float(h_i) * 55.0, 14.0, -2560.0)
		hill.scale = Vector3(90.0, 32.0, 65.0)
		hill.material_override = mat_hill
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_strip_container.add_child(hill)

	ObjectPool.ensure_skidmark_ring(_strip_container)

	# Christmas Tree Starting Tower (centered at X=0, Z=-4.5)
	var tree_root := Node3D.new()
	tree_root.name = "ChristmasTree"
	tree_root.position = Vector3(0.0, 0.0, -4.5)
	_strip_container.add_child(tree_root)

	var mat_pole := _mat(Color(0.12, 0.12, 0.14), 0.5)
	tree_root.add_child(_mesh_box("TreePole", Vector3(0.16, 2.8, 0.16), Vector3(0.0, 1.4, 0.0), mat_pole))
	tree_root.add_child(_mesh_box("TreeHousing", Vector3(0.36, 1.75, 0.24), Vector3(0.0, 2.1, 0.0), mat_pole))

	var bulb_defs := [
		{"key": "amber1", "y": 2.65, "col": Color(1.0, 0.72, 0.08)},
		{"key": "amber2", "y": 2.35, "col": Color(1.0, 0.72, 0.08)},
		{"key": "amber3", "y": 2.05, "col": Color(1.0, 0.72, 0.08)},
		{"key": "green", "y": 1.75, "col": Color(0.15, 0.95, 0.35)},
		{"key": "red", "y": 1.45, "col": Color(0.98, 0.14, 0.14)},
	]
	for b in bulb_defs:
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = b["col"] * 0.25
		bmat.emission_enabled = true
		bmat.emission = b["col"]
		bmat.emission_energy_multiplier = 0.08
		_bulb_mats[b["key"]] = bmat

		var sphere := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.11
		sm.height = 0.22
		sphere.mesh = sm
		sphere.position = Vector3(0.0, b["y"], 0.13)
		sphere.material_override = bmat
		tree_root.add_child(sphere)

	# Finish Line Gantry Arch (moved dynamically to -selected_distance_m)
	_finish_arch = Node3D.new()
	_finish_arch.name = "FinishArch"
	_finish_arch.position = Vector3(0.0, 0.0, -402.0)
	_strip_container.add_child(_finish_arch)
	_finish_arch.add_child(_mesh_box("PillarL", Vector3(0.45, 5.2, 0.45), Vector3(-6.2, 2.6, 0.0), mat_steel))
	_finish_arch.add_child(_mesh_box("PillarR", Vector3(0.45, 5.2, 0.45), Vector3(6.2, 2.6, 0.0), mat_steel))
	_finish_arch.add_child(_mesh_box("BannerTop", Vector3(13.2, 1.05, 0.45), Vector3(0.0, 4.7, 0.0), mat_sponsor))
	_finish_arch.add_child(_mesh_box("FinishStripe", Vector3(11.8, 0.03, 1.2), Vector3(0.0, 0.14, 0.0), mat_checker))


func _build_uv_road_slab(node_name: String, width: float, z_start: float, z_end: float, y_top: float, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.add_to_group("asphalt")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var length: float = absf(z_start - z_end)
	shape.size = Vector3(width, 0.12, length)
	col.shape = shape
	col.position = Vector3(0.0, y_top - 0.06, (z_start + z_end) * 0.5)
	sb.add_child(col)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var v_max: float = length * 0.12
	var uv2_scale: float = 0.42
	st.set_uv(Vector2(0.0, 0.0)); st.set_uv2(Vector2(-hw, z_start) * uv2_scale); st.add_vertex(Vector3(-hw, y_top, z_start))
	st.set_uv(Vector2(0.0, v_max)); st.set_uv2(Vector2(-hw, z_end) * uv2_scale); st.add_vertex(Vector3(-hw, y_top, z_end))
	st.set_uv(Vector2(1.0, 0.0)); st.set_uv2(Vector2(hw, z_start) * uv2_scale); st.add_vertex(Vector3(hw, y_top, z_start))
	st.set_uv(Vector2(1.0, 0.0)); st.set_uv2(Vector2(hw, z_start) * uv2_scale); st.add_vertex(Vector3(hw, y_top, z_start))
	st.set_uv(Vector2(0.0, v_max)); st.set_uv2(Vector2(-hw, z_end) * uv2_scale); st.add_vertex(Vector3(-hw, y_top, z_end))
	st.set_uv(Vector2(1.0, v_max)); st.set_uv2(Vector2(hw, z_end) * uv2_scale); st.add_vertex(Vector3(hw, y_top, z_end))
	st.generate_normals()

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	sb.add_child(mi)
	_strip_container.add_child(sb)


func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _mesh_box(n: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	_strip_container.add_child(mi)
	return mi


func _static_box(n: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.name = n
	sb.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = mat
	sb.add_child(mi)
	_strip_container.add_child(sb)
