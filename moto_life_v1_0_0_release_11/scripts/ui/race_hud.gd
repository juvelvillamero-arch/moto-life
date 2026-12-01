class_name RaceHUD
extends CanvasLayer
## Phase 4 Race Lobby, Multi-Touch Riding HUD, Tire/Brake Telemetry,
## and Final Standings Screen for Motocross & Circuit GP modes.

@export var race_manager_path: NodePath
@export var camera_rig_path: NodePath

@onready var lobby_panel: PanelContainer = %LobbyPanel
@onready var lobby_title: Label = %LobbyTitle
@onready var mode_option: OptionButton = %ModeOption
@onready var layout_option: OptionButton = %LayoutOption
@onready var laps_option: OptionButton = %LapsOption
@onready var difficulty_option: OptionButton = %DifficultyOption
@onready var wear_check: CheckBox = %WearCheck
@onready var temp_check: CheckBox = %TempCheck
@onready var mode_desc_label: Label = %ModeDescLabel
@onready var back_garage_btn: Button = %BackGarageBtn
@onready var start_race_btn: Button = %StartRaceBtn

@onready var race_hud_root: Control = %RaceHUDRoot
@onready var pos_label: Label = %PosValue
@onready var lap_label: Label = %LapValue
@onready var cp_label: Label = %CheckpointValue
@onready var lap_time_label: Label = %LapTimeValue
@onready var banner_label: Label = %RaceBanner
@onready var surface_label: Label = %SurfaceBadge
@onready var wear_bar: ProgressBar = %TireHealthBar
@onready var wear_label: Label = %TireHealthLabel
@onready var brake_temp_label: Label = %BrakeTempLabel
@onready var pit_notice: Label = %PitNoticeLabel

@onready var speed_label: Label = %SpeedValue
@onready var rpm_bar: ProgressBar = %RPMBar
@onready var rpm_label: Label = %RPMValue
@onready var gear_label: Label = %GearValue

@onready var throttle_btn: Button = %ThrottleBtn
@onready var front_brake_btn: Button = %FrontBrakeBtn
@onready var rear_brake_btn: Button = %RearBrakeBtn
@onready var steer_left_btn: Button = %SteerLeftBtn
@onready var steer_right_btn: Button = %SteerRightBtn
@onready var wheelie_btn: Button = %WheelieBtn
@onready var gear_shift_box: HBoxContainer = %GearShiftBox
@onready var gear_down_btn: Button = %GearDownBtn
@onready var gear_up_btn: Button = %GearUpBtn
@onready var cam_btn: Button = %CamBtn
@onready var reset_btn: Button = %ResetBtn
@onready var abort_btn: Button = %AbortBtn
@onready var track_minimap: TrackMinimap = %TrackMinimap

@onready var results_panel: PanelContainer = %ResultsPanel
@onready var results_title: Label = %ResultsTitle
@onready var results_body: RichTextLabel = %ResultsBody
@onready var results_garage_btn: Button = %ResultsGarageBtn
@onready var change_setup_btn: Button = %ChangeSetupBtn
@onready var race_again_btn: Button = %RaceAgainBtn

var _manager: CircuitRaceManager
var _camera_rig: MotorcycleCamera
var _hold_bindings: Array[Dictionary] = []
var _touch_fingers: Dictionary = {}
var _mouse_held_idx: int = -1
var _cam_drag_finger: int = -1
var _mouse_cam_dragging: bool = false
var _rear_cam_btn: Button = null
var _is_manual_trans: bool = false
var _last_race_res: Dictionary = {}
var _settled_log_updated: bool = false


func _ready() -> void:
	_manager = get_node_or_null(race_manager_path) as CircuitRaceManager
	_camera_rig = get_node_or_null(camera_rig_path) as MotorcycleCamera

	mode_option.clear()
	mode_option.add_item("Motocross Dirt Scramble", int(RaceSession.RaceMode.MOTOCROSS))
	mode_option.add_item("Professional Circuit GP", int(RaceSession.RaceMode.CIRCUIT_GP))
	mode_option.selected = int(RaceSession.active_mode)
	mode_option.item_selected.connect(func(_idx: int) -> void:
		_sync_mode_ui()
		_preview_track()
	)

	laps_option.clear()
	for l in [2, 3, 5]:
		laps_option.add_item("%d Laps" % l, l)
	var lap_idx: int = [2, 3, 5].find(RaceSession.selected_laps)
	laps_option.selected = max(0, lap_idx)

	difficulty_option.clear()
	difficulty_option.add_item("Rookie AI", 0)
	difficulty_option.add_item("Clubman AI", 1)
	difficulty_option.add_item("Pro Championship AI", 2)
	difficulty_option.selected = clampi(RaceSession.selected_difficulty, 0, 2)

	wear_check.button_pressed = RaceSession.enable_tire_wear
	temp_check.button_pressed = RaceSession.enable_brake_temp

	layout_option.item_selected.connect(func(_idx: int) -> void:
		_preview_track()
	)

	start_race_btn.pressed.connect(_on_start_pressed)
	back_garage_btn.pressed.connect(_go_to_garage)
	results_garage_btn.pressed.connect(_go_to_garage)
	race_again_btn.pressed.connect(_on_start_pressed)
	change_setup_btn.pressed.connect(_show_lobby)
	abort_btn.pressed.connect(_show_lobby)

	_rear_cam_btn = Button.new()
	_rear_cam_btn.name = "RearCamBtn"
	_rear_cam_btn.text = "REAR: OFF"
	_rear_cam_btn.custom_minimum_size = Vector2(106, 44)
	_rear_cam_btn.focus_mode = Control.FOCUS_NONE
	var top_bar := cam_btn.get_parent()
	if top_bar:
		top_bar.add_child(_rear_cam_btn)
		top_bar.move_child(_rear_cam_btn, cam_btn.get_index() + 1)
	_rear_cam_btn.pressed.connect(func() -> void:
		if _camera_rig:
			var active: bool = _camera_rig.toggle_look_back()
			_sync_rear_btn(active)
	)

	if _camera_rig:
		cam_btn.text = "CAM: %s" % _camera_rig.get_mode_name()
	cam_btn.pressed.connect(func() -> void:
		InputManager.trigger_camera_switch()
		if _camera_rig:
			cam_btn.text = "CAM: %s" % _camera_rig.get_mode_name()
			_sync_rear_btn(_camera_rig.is_looking_back())
	)
	reset_btn.pressed.connect(func() -> void:
		InputManager.trigger_reset_bike()
	)
	gear_down_btn.pressed.connect(func() -> void: InputManager.trigger_gear_shift(-1))
	gear_up_btn.pressed.connect(func() -> void: InputManager.trigger_gear_shift(1))

	_hold_bindings = [
		{"btn": throttle_btn, "cb": InputManager.set_touch_throttle},
		{"btn": front_brake_btn, "cb": InputManager.set_touch_front_brake},
		{"btn": rear_brake_btn, "cb": InputManager.set_touch_rear_brake},
		{"btn": steer_left_btn, "cb": InputManager.set_touch_steer_left},
		{"btn": steer_right_btn, "cb": InputManager.set_touch_steer_right},
		{"btn": wheelie_btn, "cb": InputManager.set_touch_wheelie},
	]
	for i in range(_hold_bindings.size()):
		var btn: Button = _hold_bindings[i]["btn"]
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for action_btn in [cam_btn, _rear_cam_btn, reset_btn, abort_btn, gear_down_btn, gear_up_btn]:
		action_btn.focus_mode = Control.FOCUS_NONE

	if _manager:
		_manager.race_state_changed.connect(_on_race_state_changed)
		_manager.race_telemetry.connect(_on_race_telemetry)
		_manager.race_finished.connect(_on_race_finished)
	NetworkManager.official_results_received.connect(_on_official_mp_results)

	_sync_mode_ui()
	if NetworkManager.is_online_match:
		var m_idx: int = 0 if NetworkManager.active_mode_id == "MOTOCROSS" else 1
		mode_option.selected = m_idx
		_sync_mode_ui()
		layout_option.selected = clampi(NetworkManager.selected_layout_index, 0, 1)
		var l_idx: int = [2, 3, 5].find(NetworkManager.selected_laps)
		if l_idx >= 0:
			laps_option.selected = l_idx
		call_deferred("_on_start_pressed")
	else:
		call_deferred("_show_lobby")


func _sync_mode_ui() -> void:
	var mode: int = mode_option.get_selected_id()
	var is_gp: bool = (mode == int(RaceSession.RaceMode.CIRCUIT_GP))
	lobby_title.text = "MOTO LIFE · Professional Circuit GP" if is_gp else "MOTO LIFE · Motocross Racing"
	wear_check.visible = is_gp
	temp_check.visible = is_gp

	if is_gp:
		mode_desc_label.text = "Closed asphalt circuits with starting grids, painted racing lines, kerbs, tire wear, brake heat fade, and parallel pit lane recovery."
	else:
		mode_desc_label.text = "Off-road dirt circuits with jump ramps, banked berms, uphill/downhill climbs, mud traction zones, and air pitch control (LEAN BACK)."

	layout_option.clear()
	var names: Array[String] = ["Track 1", "Track 2"]
	if _manager:
		names = _manager.get_layout_names(mode)
	for i in range(names.size()):
		layout_option.add_item(names[i], i)
	layout_option.selected = clampi(RaceSession.selected_layout_index, 0, max(0, names.size() - 1))


func _preview_track() -> void:
	if _manager == null:
		return
	var mode: int = mode_option.get_selected_id()
	_manager.configure_and_preview(
		mode,
		layout_option.get_selected_id(),
		laps_option.get_selected_id(),
		difficulty_option.get_selected_id(),
		wear_check.button_pressed,
		temp_check.button_pressed
	)
	if track_minimap:
		track_minimap.set_track_points(
			_manager.get_track_points(),
			mode == int(RaceSession.RaceMode.MOTOCROSS),
			_manager.get_jump_marker_points()
		)


func _show_lobby() -> void:
	if _manager:
		_manager.abort_to_lobby()
		if track_minimap:
			track_minimap.set_track_points(
				_manager.get_track_points(),
				_manager.active_mode == int(RaceSession.RaceMode.MOTOCROSS),
				_manager.get_jump_marker_points()
			)
	lobby_panel.visible = true
	race_hud_root.visible = false
	results_panel.visible = false
	_touch_fingers.clear()
	_mouse_held_idx = -1
	_cam_drag_finger = -1
	_mouse_cam_dragging = false
	if _camera_rig:
		_camera_rig.reset_orbit()
		_sync_rear_btn(false)
	_recompute_touch_states()


func _on_start_pressed() -> void:
	_last_race_res.clear()
	_settled_log_updated = false
	_cam_drag_finger = -1
	_mouse_cam_dragging = false
	if _camera_rig:
		_camera_rig.reset_orbit()
		_sync_rear_btn(false)
	var mode: int = mode_option.get_selected_id()
	var layout_idx: int = layout_option.get_selected_id()
	var laps: int = laps_option.get_selected_id()
	var diff: int = difficulty_option.get_selected_id()
	var wear: bool = wear_check.button_pressed
	var temp: bool = temp_check.button_pressed

	lobby_panel.visible = false
	results_panel.visible = false
	race_hud_root.visible = true

	var active_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	_is_manual_trans = GameSettings.manual_shift_enabled or (active_spec != null and active_spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC)
	gear_shift_box.visible = _is_manual_trans

	if _manager:
		_manager.start_race(mode, layout_idx, laps, diff, wear, temp)
		if track_minimap:
			track_minimap.set_track_points(
				_manager.get_track_points(),
				mode == int(RaceSession.RaceMode.MOTOCROSS),
				_manager.get_jump_marker_points()
			)


func _sync_rear_btn(active: bool) -> void:
	if _rear_cam_btn == null:
		return
	_rear_cam_btn.text = "REAR: ON" if active else "REAR: OFF"
	_rear_cam_btn.modulate = Color(1.0, 0.62, 0.22) if active else Color(1.0, 1.0, 1.0)


func _process(_delta: float) -> void:
	if not race_hud_root.visible or _manager == null or _manager.player_bike == null:
		return
	var bike: MotorcycleController = _manager.player_bike
	speed_label.text = "%03d" % int(round(bike.speed_kmh))
	var max_rpm: float = bike.spec.max_rpm if bike.spec else 10000.0
	rpm_bar.max_value = max_rpm
	rpm_bar.value = bike.engine_rpm
	rpm_label.text = "%d RPM" % int(round(bike.engine_rpm))
	gear_label.text = ("G%d" % bike.current_gear) if _is_manual_trans else ("CVT %.2f" % bike.cvt_ratio)


func _go_to_garage() -> void:
	if NetworkManager.is_online_match:
		NetworkManager.disconnect_all()
	get_tree().change_scene_to_file("res://scenes/garage/garage_workshop.tscn")


func _on_race_state_changed(state_name: String, text: String) -> void:
	banner_label.text = text
	banner_label.visible = text != ""
	if state_name == "WAITING":
		banner_label.modulate = Color(0.99, 0.80, 0.28)
		_touch_fingers.clear()
		_mouse_held_idx = -1
		_recompute_touch_states()
	elif state_name == "RACING":
		banner_label.modulate = Color(0.36, 0.96, 0.56)
	else:
		banner_label.modulate = Color(1.0, 1.0, 1.0)


func _on_race_telemetry(data: Dictionary) -> void:
	pos_label.text = "P%d / %d" % [int(data["position"]), int(data["total_racers"])]
	lap_label.text = "LAP %d / %d" % [int(data["lap"]), int(data["total_laps"])]
	cp_label.text = "CP %d/%d" % [int(data["cp_cleared"]), int(data["cp_total"])]
	lap_time_label.text = _fmt_time(float(data["current_lap_s"]))

	speed_label.text = "%03d" % int(round(data["speed_kmh"]))
	rpm_bar.max_value = float(data["max_rpm"])
	rpm_bar.value = float(data["rpm"])
	rpm_label.text = "%d RPM" % int(round(data["rpm"]))
	gear_label.text = ("G%d" % int(data["gear"])) if _is_manual_trans else ("CVT %.2f" % float(data["cvt_ratio"]))

	var surf: String = str(data["surface"]).to_upper()
	surface_label.text = "SURFACE: %s" % surf
	if surf == "MUD":
		surface_label.modulate = Color(0.95, 0.55, 0.25)
	elif surf == "DIRT":
		surface_label.modulate = Color(0.92, 0.78, 0.42)
	elif surf == "PIT":
		surface_label.modulate = Color(0.35, 0.85, 1.0)
	else:
		surface_label.modulate = Color(0.85, 0.90, 0.96)

	var show_wear: bool = bool(data["tire_wear_enabled"])
	var show_temp: bool = bool(data["brake_temp_enabled"])
	wear_bar.visible = show_wear
	wear_label.visible = show_wear
	if show_wear:
		var pct: float = float(data["tire_health"]) * 100.0
		wear_bar.value = pct
		wear_label.text = "TIRES: %d%%" % int(round(pct))

	brake_temp_label.visible = show_temp
	if show_temp:
		var tc: float = float(data["brake_temp_c"])
		brake_temp_label.text = "BRAKES: %d°C" % int(round(tc))
		brake_temp_label.modulate = Color(0.98, 0.30, 0.25) if tc > 340.0 else Color(0.86, 0.90, 0.96)

	pit_notice.visible = bool(data["in_pit"])
	if track_minimap and data.has("map_racers"):
		track_minimap.update_racers(data["map_racers"])
	if bool(data["is_crashed"]):
		banner_label.text = "CRASHED — RECOVERING..."
		banner_label.visible = true


func _on_race_finished(res: Dictionary) -> void:
	_last_race_res = res.duplicate(true)
	results_panel.visible = true
	race_again_btn.visible = not NetworkManager.is_online_match
	change_setup_btn.visible = not NetworkManager.is_online_match
	_touch_fingers.clear()
	_mouse_held_idx = -1
	_recompute_touch_states()
	_render_race_results()


func _on_official_mp_results(_payload: Dictionary) -> void:
	if results_panel.visible and not _last_race_res.is_empty():
		_render_race_results()


func _render_race_results() -> void:
	if _last_race_res.is_empty():
		return
	var res := _last_race_res
	var is_online := NetworkManager.is_online_match
	var bet_info := NetworkManager.claim_my_bet_payout() if (is_online and NetworkManager.active_match_bet_mc > 0) else {"bet_active": false}
	var bet_active := bool(bet_info.get("bet_active", false))

	var pos: int = int(res["position"])
	var reward: int = int(res["reward_mc"])
	if bet_active:
		if bool(bet_info.get("pending", false)):
			results_title.text = "TRACK P%d · Settling %d MC Bet Pot..." % [pos, int(bet_info.get("pot_mc", 0))]
		else:
			var claimed := int(bet_info.get("claimed_mc", 0))
			var mp_rank := int(bet_info.get("rank", 0))
			var net_mc := claimed - NetworkManager.active_match_bet_mc
			var net_str := ("+%d" % net_mc) if net_mc >= 0 else ("%d" % net_mc)
			if claimed > 0:
				results_title.text = "MP RANK #%d · WON +%d MC (Net %s)" % [mp_rank, claimed, net_str]
			else:
				results_title.text = "MP RANK #%d · 0 MC Prize (Net %s)" % [mp_rank, net_str]
			if not _settled_log_updated:
				_settled_log_updated = true
				var match_id := str(res.get("match_id", ""))
				if match_id != "":
					var updated_log := WalletManager.update_match_log_settlement(
						match_id,
						maxi(1, mp_rank),
						claimed > 0,
						claimed,
						net_mc,
						_build_race_opp_log_summary()
					)
					if not updated_log.is_empty():
						FirebaseClient.patch_cloud_match_log_settlement(updated_log)
	else:
		results_title.text = "FINISHED P%d · +%d MC" % [pos, reward]

	var body: String = "[b]%s[/b]\n" % str(res["layout_name"])
	body += "Total Time: [b]%s[/b]   |   Best Lap: [b]%s[/b]\n\n" % [
		_fmt_time(float(res["total_time_s"])),
		_fmt_time(float(res["best_lap_s"])) if float(res["best_lap_s"]) > 0 else "—"
	]
	if is_online and not NetworkManager.peers.is_empty():
		body += _build_mp_bet_standings_bbcode() + "\n"
	body += "[b]Track Standings (with AI Field)[/b]\n"
	var standings: Array = res["standings"]
	for i in range(standings.size()):
		var st: Dictionary = standings[i]
		var time_str: String = _fmt_time(float(st["finish_time_s"])) if st["finished"] else ("Lap %d" % int(st["lap"]))
		var line: String = "%d. %s — %s" % [i + 1, str(st["name"]), time_str]
		if st["is_player"]:
			body += "[color=#4ade80][b]%s[/b][/color]\n" % line
		else:
			body += "%s\n" % line
	results_body.text = body


func _build_mp_bet_standings_bbcode() -> String:
	var txt := ""
	if NetworkManager.active_match_bet_mc > 0:
		txt += "[color=#fbbf24][b]Bet Pot: %d MC[/b] (%d MC/rider · %s)[/color]\n" % [
			NetworkManager.active_match_pot_mc,
			NetworkManager.active_match_bet_mc,
			NetworkManager.active_match_payout_mode,
		]
	txt += "[b]Multiplayer Official Standings[/b]\n"
	var rows: Array[Dictionary] = []
	for k in NetworkManager.peers.keys():
		var p: Dictionary = (NetworkManager.peers[k] as Dictionary).duplicate(true)
		p["_key"] = str(k)
		rows.append(p)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := int(a.get("rank", 0))
		var rb := int(b.get("rank", 0))
		if ra > 0 and rb > 0 and ra != rb:
			return ra < rb
		if ra > 0 and rb <= 0:
			return true
		if rb > 0 and ra <= 0:
			return false
		var fa := float(a.get("finishTimeS", -1.0))
		var fb := float(b.get("finishTimeS", -1.0))
		if fa > 0.0 and fb > 0.0:
			return fa < fb
		return fa > 0.0 and fb <= 0.0
	)
	var my_key := NetworkManager.get_my_peer_key()
	for p in rows:
		var rnk := int(p.get("rank", 0))
		var rank_lbl := ("#%d" % rnk) if rnk > 0 else "—"
		var et := float(p.get("finishTimeS", -1.0))
		var time_txt := _fmt_time(et) if et > 0.0 else "Racing..."
		var purse := int(p.get("purseMc", 0))
		var prize_txt := ("  [color=#4ade80]+%d MC[/color]" % purse) if (NetworkManager.active_match_bet_mc > 0 and purse > 0) else ("  [color=#94a3b8]0 MC[/color]" if NetworkManager.active_match_bet_mc > 0 else "")
		var tag := str(p.get("riderTag", "Rider"))
		if str(p.get("_key", "")) == my_key:
			txt += "[color=#38bdf8][b]%s %s — %s[/b][/color]%s\n" % [rank_lbl, tag, time_txt, prize_txt]
		else:
			txt += "%s %s — %s%s\n" % [rank_lbl, tag, time_txt, prize_txt]
	return txt


func _fmt_time(sec: float) -> String:
	if sec < 0.0:
		return "0:00.00"
	var mins: int = int(floor(sec / 60.0))
	var rem: float = sec - float(mins * 60)
	return "%d:%05.2f" % [mins, rem]


func _build_race_opp_log_summary() -> String:
	var my_key := NetworkManager.get_my_peer_key()
	var names: PackedStringArray = []
	for k in NetworkManager.peers.keys():
		if str(k) == my_key:
			continue
		var p: Dictionary = NetworkManager.peers[k]
		names.append(str(p.get("riderTag", "Rider")))
	return ("vs " + ", ".join(names)) if not names.is_empty() else "Multiplayer Field"


func _input(event: InputEvent) -> void:
	if not race_hud_root.visible or results_panel.visible:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit_hold := _find_hold_button_at(mb, 14.0)
				_mouse_held_idx = hit_hold
				_mouse_cam_dragging = (hit_hold == -1 and not _is_over_action_button(mb))
			else:
				_mouse_held_idx = -1
				_mouse_cam_dragging = false
			_recompute_touch_states()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if _mouse_cam_dragging and _camera_rig:
				_camera_rig.adjust_orbit(-mm.relative.x * 0.0055, mm.relative.y * 0.0040)
			else:
				var next_idx: int = _find_hold_button_at(mm, 18.0)
				if next_idx != _mouse_held_idx:
					_mouse_held_idx = next_idx
					_recompute_touch_states()
		else:
			_mouse_cam_dragging = false
			if _mouse_held_idx != -1:
				_mouse_held_idx = -1
				_recompute_touch_states()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if touch.pressed:
			var hit_idx: int = _find_hold_button_at(touch, 18.0)
			if hit_idx != -1:
				_touch_fingers[touch.index] = hit_idx
				_recompute_touch_states()
			elif not _is_over_action_button(touch) and _cam_drag_finger == -1:
				_cam_drag_finger = touch.index
		else:
			if _cam_drag_finger == touch.index:
				_cam_drag_finger = -1
			if _touch_fingers.has(touch.index):
				_touch_fingers.erase(touch.index)
				_recompute_touch_states()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _cam_drag_finger == drag.index and _camera_rig:
			_camera_rig.adjust_orbit(-drag.relative.x * 0.0062, drag.relative.y * 0.0045)
			return
		var hit_idx: int = _find_hold_button_at(drag, 24.0)
		if hit_idx != -1:
			_touch_fingers[drag.index] = hit_idx
		elif _touch_fingers.has(drag.index):
			_touch_fingers.erase(drag.index)
		_recompute_touch_states()


func _is_over_action_button(event: InputEvent) -> bool:
	for b in [cam_btn, _rear_cam_btn, reset_btn, abort_btn, gear_down_btn, gear_up_btn]:
		if b == null or not b.visible:
			continue
		var local_ev: InputEvent = b.make_input_local(event)
		var pos: Vector2
		if local_ev is InputEventScreenTouch:
			pos = (local_ev as InputEventScreenTouch).position
		elif local_ev is InputEventMouseButton:
			pos = (local_ev as InputEventMouseButton).position
		else:
			continue
		if Rect2(Vector2.ZERO, b.size).grow(8.0).has_point(pos):
			return true
	return false


func _find_hold_button_at(event: InputEvent, pad_px: float) -> int:
	for i in range(_hold_bindings.size()):
		var btn: Button = _hold_bindings[i]["btn"]
		if not btn.visible:
			continue
		var local_ev: InputEvent = btn.make_input_local(event)
		var pos: Vector2
		if local_ev is InputEventScreenTouch:
			pos = (local_ev as InputEventScreenTouch).position
		elif local_ev is InputEventScreenDrag:
			pos = (local_ev as InputEventScreenDrag).position
		elif local_ev is InputEventMouseButton:
			pos = (local_ev as InputEventMouseButton).position
		elif local_ev is InputEventMouseMotion:
			pos = (local_ev as InputEventMouseMotion).position
		else:
			continue
		if Rect2(Vector2.ZERO, btn.size).grow(pad_px).has_point(pos):
			return i
	return -1


func _recompute_touch_states() -> void:
	var locked_waiting: bool = (_manager != null and _manager.state == CircuitRaceManager.RaceState.WAITING_FOR_PLAYERS)
	for i in range(_hold_bindings.size()):
		var pressed: bool = false if locked_waiting else (_mouse_held_idx == i)
		if not pressed and not locked_waiting:
			for finger_idx in _touch_fingers.keys():
				if int(_touch_fingers[finger_idx]) == i:
					pressed = true
					break
		var btn: Button = _hold_bindings[i]["btn"]
		var cb: Callable = _hold_bindings[i]["cb"]
		cb.call(pressed)
		btn.modulate = Color(1.0, 0.72, 0.42) if pressed else Color(1.0, 1.0, 1.0)
