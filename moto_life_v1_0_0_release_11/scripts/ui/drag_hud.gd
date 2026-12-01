class_name DragHUD
extends CanvasLayer
## Drag Racing Setup Lobby, Live Strip Telemetry + Multi-Touch Controls,
## and Post-Race Elapsed Time / Trap Speed / 0-60 / 0-100 Results Screen.

@export var strip_manager_path: NodePath
@export var camera_rig_path: NodePath

@onready var lobby_panel: PanelContainer = %LobbyPanel
@onready var distance_option: OptionButton = %DistanceOption
@onready var ai_option: OptionButton = %AIOption
@onready var records_text: RichTextLabel = %RecordsText
@onready var start_race_btn: Button = %StartRaceBtn
@onready var back_garage_btn: Button = %BackGarageBtn

@onready var race_hud_root: Control = %RaceHUDRoot
@onready var speed_label: Label = %SpeedValue
@onready var rpm_bar: ProgressBar = %RPMBar
@onready var rpm_label: Label = %RPMValue
@onready var gear_label: Label = %GearValue
@onready var timer_label: Label = %TimerValue
@onready var distance_bar: ProgressBar = %DistanceBar
@onready var distance_label: Label = %DistanceLabel
@onready var tree_banner: Label = %TreeBanner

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
@onready var abort_btn: Button = %AbortBtn

@onready var results_panel: PanelContainer = %ResultsPanel
@onready var results_title: Label = %ResultsTitle
@onready var results_body: RichTextLabel = %ResultsBody
@onready var race_again_btn: Button = %RaceAgainBtn
@onready var change_setup_btn: Button = %ChangeSetupBtn
@onready var results_garage_btn: Button = %ResultsGarageBtn

var _strip: DragStripManager
var _camera_rig: MotorcycleCamera
var _hold_bindings: Array[Dictionary] = []
var _touch_fingers: Dictionary = {}
var _mouse_held_idx: int = -1
var _cam_drag_finger: int = -1
var _mouse_cam_dragging: bool = false
var _rear_cam_btn: Button = null
var _cam_hint_lbl: Label = null
var _is_manual_trans: bool = false
var _last_race_res: Dictionary = {}
var _settled_log_updated: bool = false


func _ready() -> void:
	_strip = get_node_or_null(strip_manager_path) as DragStripManager
	_camera_rig = get_node_or_null(camera_rig_path) as MotorcycleCamera

	distance_option.clear()
	distance_option.add_item("201m (1/8 Mile)", 201)
	distance_option.add_item("402m (1/4 Mile)", 402)
	distance_option.add_item("805m (1/2 Mile)", 805)
	distance_option.add_item("1,000m (1 KM)", 1000)
	distance_option.add_item("2,000m (2 KM)", 2000)
	distance_option.selected = 1 # 402m default

	ai_option.clear()
	ai_option.add_item("Street Rookie (Kalye 125)", 0)
	ai_option.add_item("Sunmori Tuned (Aero 180)", 1)
	ai_option.add_item("201M Pro Spec (Bullets 205)", 2)
	ai_option.selected = 0

	start_race_btn.pressed.connect(_on_start_pressed)
	back_garage_btn.pressed.connect(_go_to_garage)
	results_garage_btn.pressed.connect(_go_to_garage)
	race_again_btn.pressed.connect(_on_start_pressed)
	change_setup_btn.pressed.connect(_show_lobby)
	abort_btn.pressed.connect(_show_lobby)

	_rear_cam_btn = Button.new()
	_rear_cam_btn.name = "RearCamBtn"
	_rear_cam_btn.text = "REAR: OFF"
	_rear_cam_btn.custom_minimum_size = Vector2(110, 44)
	_rear_cam_btn.focus_mode = Control.FOCUS_NONE
	_rear_cam_btn.tooltip_text = "Look behind at opponent"
	var top_bar := cam_btn.get_parent()
	if top_bar:
		top_bar.add_child(_rear_cam_btn)
		top_bar.move_child(_rear_cam_btn, cam_btn.get_index() + 1)
	_rear_cam_btn.pressed.connect(func() -> void:
		if _camera_rig:
			var active: bool = _camera_rig.toggle_look_back()
			_sync_rear_btn(active)
	)

	_cam_hint_lbl = Label.new()
	_cam_hint_lbl.text = "Drag screen to look around  ·  Tap REAR to watch rival behind"
	_cam_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cam_hint_lbl.add_theme_font_size_override("font_size", 12)
	_cam_hint_lbl.add_theme_color_override("font_color", Color(0.80, 0.87, 0.96, 0.78))
	_cam_hint_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cam_hint_lbl.offset_top = 122.0
	_cam_hint_lbl.offset_bottom = 144.0
	_cam_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	race_hud_root.add_child(_cam_hint_lbl)

	if _camera_rig:
		cam_btn.text = "CAM: %s" % _camera_rig.get_mode_name()
	cam_btn.pressed.connect(func() -> void:
		InputManager.trigger_camera_switch()
		if _camera_rig:
			cam_btn.text = "CAM: %s" % _camera_rig.get_mode_name()
			_sync_rear_btn(_camera_rig.is_looking_back())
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
	for action_btn in [cam_btn, _rear_cam_btn, gear_down_btn, gear_up_btn, abort_btn]:
		action_btn.focus_mode = Control.FOCUS_NONE

	if _strip:
		_strip.race_state_changed.connect(_on_race_state_changed)
		_strip.race_telemetry.connect(_on_race_telemetry)
		_strip.race_finished.connect(_on_race_finished)

	DragRecords.records_updated.connect(_refresh_records)
	NetworkManager.official_results_received.connect(_on_official_mp_results)
	if NetworkManager.is_online_match:
		var dist_idx: int = [201, 402, 805, 1000, 2000].find(NetworkManager.selected_distance_m)
		if dist_idx >= 0:
			distance_option.selected = dist_idx
		call_deferred("_on_start_pressed")
	else:
		call_deferred("_show_lobby")


func _show_lobby() -> void:
	if _strip:
		_strip.abort_to_lobby()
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
	_refresh_records()


func _on_start_pressed() -> void:
	_last_race_res.clear()
	_settled_log_updated = false
	_cam_drag_finger = -1
	_mouse_cam_dragging = false
	if _camera_rig:
		_camera_rig.reset_orbit()
		_sync_rear_btn(false)
	var dist_m: int = distance_option.get_selected_id()
	var ai_diff: int = ai_option.get_selected_id()
	lobby_panel.visible = false
	results_panel.visible = false
	race_hud_root.visible = true

	var active_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	_is_manual_trans = GameSettings.manual_shift_enabled or (active_spec != null and active_spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC)
	gear_shift_box.visible = _is_manual_trans

	if _strip:
		_strip.start_race(dist_m, ai_diff)


func _sync_rear_btn(active: bool) -> void:
	if _rear_cam_btn == null:
		return
	_rear_cam_btn.text = "REAR: ON" if active else "REAR: OFF"
	_rear_cam_btn.modulate = Color(1.0, 0.62, 0.22) if active else Color(1.0, 1.0, 1.0)


func _process(_delta: float) -> void:
	if not race_hud_root.visible or _strip == null or _strip.player_bike == null:
		return
	var bike: MotorcycleController = _strip.player_bike
	speed_label.text = "%03d" % int(round(bike.speed_kmh))
	var max_rpm: float = bike.spec.max_rpm if bike.spec else 8800.0
	rpm_bar.max_value = max_rpm
	rpm_bar.value = bike.engine_rpm
	rpm_label.text = "%d RPM" % int(round(bike.engine_rpm))
	gear_label.text = ("G%d" % bike.current_gear) if _is_manual_trans else ("CVT %.2f" % bike.cvt_ratio)


func _go_to_garage() -> void:
	if NetworkManager.is_online_match:
		NetworkManager.disconnect_all()
	get_tree().change_scene_to_file("res://scenes/garage/garage_workshop.tscn")


func _refresh_records() -> void:
	var txt: String = "[b]Personal Best Drag Records[/b]\n"
	for d in DragRecords.DISTANCES:
		var rec: Dictionary = DragRecords.get_best(d)
		if rec.is_empty():
			txt += "%4dm: — No clean run yet\n" % d
		else:
			txt += "%4dm: [b]%.3fs[/b] @ %.1f km/h (RT %.3fs) · %s\n" % [
				d, float(rec["et_s"]), float(rec["trap_kmh"]), float(rec["reaction_s"]), str(rec["bike_name"])
			]
	records_text.text = txt


func _on_race_state_changed(state_name: String, banner_text: String) -> void:
	tree_banner.text = banner_text
	tree_banner.visible = banner_text != ""
	if state_name == "WAITING":
		tree_banner.modulate = Color(0.99, 0.80, 0.28)
		_touch_fingers.clear()
		_mouse_held_idx = -1
		_recompute_touch_states()
	elif state_name == "FALSE_START":
		tree_banner.modulate = Color(0.98, 0.36, 0.36)
	elif state_name == "RACING":
		tree_banner.modulate = Color(0.36, 0.96, 0.56)
	else:
		tree_banner.modulate = Color(1.0, 1.0, 1.0)


func _on_race_telemetry(data: Dictionary) -> void:
	speed_label.text = "%03d" % int(round(data["speed_kmh"]))
	rpm_bar.max_value = data["max_rpm"]
	rpm_bar.value = data["rpm"]
	rpm_label.text = "%d RPM" % int(round(data["rpm"]))
	timer_label.text = "%.3f s" % float(data["elapsed_s"])

	var target_m: float = float(data["target_dist_m"])
	var p_dist: float = clampf(float(data["player_dist_m"]), 0.0, target_m)
	distance_bar.max_value = target_m
	distance_bar.value = p_dist
	distance_label.text = "%d / %d m" % [int(round(p_dist)), int(round(target_m))]

	var active_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	var is_manual: bool = GameSettings.manual_shift_enabled or (active_spec != null and active_spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC)
	gear_label.text = ("G%d" % int(data["gear"])) if is_manual else ("CVT %.2f" % float(data["cvt_ratio"]))


func _on_race_finished(res: Dictionary) -> void:
	_last_race_res = res.duplicate(true)
	results_panel.visible = true
	race_again_btn.visible = not NetworkManager.is_online_match
	change_setup_btn.visible = not NetworkManager.is_online_match
	_touch_fingers.clear()
	_mouse_held_idx = -1
	_recompute_touch_states()
	_render_drag_results()


func _on_official_mp_results(_payload: Dictionary) -> void:
	if results_panel.visible and not _last_race_res.is_empty():
		_render_drag_results()


func _render_drag_results() -> void:
	if _last_race_res.is_empty():
		return
	var res := _last_race_res
	var is_online := NetworkManager.is_online_match
	var bet_info := NetworkManager.claim_my_bet_payout() if (is_online and NetworkManager.active_match_bet_mc > 0) else {"bet_active": false}
	var bet_active := bool(bet_info.get("bet_active", false))

	if bool(res.get("false_start", false)):
		results_title.text = "FALSE START — DISQUALIFIED"
		var dq_body := "You crossed the start beam before the green light.\nHold Front/Rear Brake while revving on the starting line, then release on GREEN!"
		if bet_active:
			dq_body += "\n\n[color=#f87171]Bet Entry (%d MC) forfeited due to false start.[/color]" % NetworkManager.active_match_bet_mc
			dq_body += "\n\n" + _build_mp_standings_bbcode()
		results_body.text = dq_body
		return

	var won: bool = bool(res.get("won", false))
	var reward: int = int(res.get("reward_mc", 0))
	var pb_tag: String = "  [color=#4ade80][b]NEW PERSONAL BEST![/b][/color]" if bool(res.get("new_record", false)) else ""

	if bet_active:
		if bool(bet_info.get("pending", false)):
			results_title.text = "FINISHED · Settling %d MC Pot..." % int(bet_info.get("pot_mc", 0))
		else:
			var claimed := int(bet_info.get("claimed_mc", 0))
			var my_rank := int(bet_info.get("rank", 0))
			var net_mc := claimed - NetworkManager.active_match_bet_mc
			var net_str := ("+%d" % net_mc) if net_mc >= 0 else ("%d" % net_mc)
			if claimed > 0:
				results_title.text = "P%d FINISH · WON +%d MC (Net %s)" % [my_rank, claimed, net_str]
			else:
				results_title.text = "P%d FINISH · 0 MC Prize (Net %s)" % [my_rank, net_str]
			if not _settled_log_updated:
				_settled_log_updated = true
				var match_id := str(res.get("match_id", ""))
				if match_id != "":
					var updated_log := WalletManager.update_match_log_settlement(
						match_id,
						maxi(1, my_rank),
						claimed > 0,
						claimed,
						net_mc,
						_build_drag_opp_log_summary()
					)
					if not updated_log.is_empty():
						FirebaseClient.patch_cloud_match_log_settlement(updated_log)
	else:
		results_title.text = ("VICTORY! +%d MC" % reward) if won else ("DEFEAT (+%d MC)" % reward)

	var s60: String = "%.2fs" % float(res["t0_60"]) if float(res["t0_60"]) > 0 else "—"
	var s100: String = "%.2fs" % float(res["t0_100"]) if float(res["t0_100"]) > 0 else "—"

	var body: String = "[b]%dm Drag Result[/b]%s\n\n" % [int(res["distance_m"]), pb_tag]
	body += "Your Elapsed Time: [b]%.3f s[/b]\n" % float(res["player_et_s"])
	body += "Your Trap Speed:   [b]%.1f km/h[/b]\n" % float(res["player_trap_kmh"])
	body += "Reaction Time:     %.3f s\n" % float(res["reaction_s"])
	body += "0–60 km/h:         %s\n" % s60
	body += "0–100 km/h:        %s\n\n" % s100
	if is_online and not NetworkManager.peers.is_empty():
		body += _build_mp_standings_bbcode()
	else:
		body += "Opponent (%s):\n" % str(res["ai_label"])
		body += "Opponent ET:       %.3f s  @ %.1f km/h\n" % [float(res["ai_et_s"]), float(res["ai_trap_kmh"])]
	results_body.text = body


func _build_mp_standings_bbcode() -> String:
	var txt := ""
	if NetworkManager.active_match_bet_mc > 0:
		txt += "[color=#fbbf24][b]Match Pot: %d MC[/b] (%d MC/rider · %s)[/color]\n" % [
			NetworkManager.active_match_pot_mc,
			NetworkManager.active_match_bet_mc,
			NetworkManager.active_match_payout_mode,
		]
	txt += "[b]Official Multiplayer Standings[/b]\n"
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
	for i in range(rows.size()):
		var p := rows[i]
		var rnk := int(p.get("rank", 0))
		var rank_lbl := ("#%d" % rnk) if rnk > 0 else "—"
		var fs := bool(p.get("falseStart", false))
		var et := float(p.get("finishTimeS", -1.0))
		var time_txt := "FALSE START (DQ)" if fs else ("%.3fs @ %.1f km/h" % [et, float(p.get("trapSpeedKmh", 0.0))] if et > 0.0 else "Racing...")
		var purse := int(p.get("purseMc", 0))
		var prize_txt := ("  [color=#4ade80]+%d MC[/color]" % purse) if (NetworkManager.active_match_bet_mc > 0 and purse > 0) else ("  [color=#94a3b8]0 MC[/color]" if NetworkManager.active_match_bet_mc > 0 else "")
		var tag := str(p.get("riderTag", "Rider"))
		if str(p.get("_key", "")) == my_key:
			txt += "[color=#38bdf8][b]%s %s — %s[/b][/color]%s\n" % [rank_lbl, tag, time_txt, prize_txt]
		else:
			txt += "%s %s — %s%s\n" % [rank_lbl, tag, time_txt, prize_txt]
	return txt


func _build_drag_opp_log_summary() -> String:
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
	return ("vs " + ", ".join(names)) if not names.is_empty() else "Multiplayer Drag"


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
	for b in [cam_btn, _rear_cam_btn, abort_btn, gear_down_btn, gear_up_btn]:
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
	var locked_waiting: bool = (_strip != null and _strip.state == DragStripManager.RaceState.WAITING_FOR_PLAYERS)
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
