class_name MobileHUD
extends CanvasLayer
## Mobile touchscreen controls, true multi-touch thumb tracking for Android,
## live telemetry cluster, and quick settings drawer for Phase 1.

@export var bike_path: NodePath
@export var camera_rig_path: NodePath

@onready var speed_label: Label = %SpeedValue
@onready var rpm_bar: ProgressBar = %RPMBar
@onready var rpm_label: Label = %RPMValue
@onready var lean_label: Label = %LeanValue
@onready var gear_label: Label = %GearValue
@onready var status_banner: Label = %StatusBanner

@onready var steer_left_btn: Button = %SteerLeftBtn
@onready var steer_right_btn: Button = %SteerRightBtn
@onready var tilt_calibrate_btn: Button = %TiltCalibrateBtn
@onready var throttle_btn: Button = %ThrottleBtn
@onready var front_brake_btn: Button = %FrontBrakeBtn
@onready var rear_brake_btn: Button = %RearBrakeBtn
@onready var wheelie_btn: Button = %WheelieBtn
@onready var gear_shift_box: HBoxContainer = %GearShiftBox
@onready var gear_down_btn: Button = %GearDownBtn
@onready var gear_up_btn: Button = %GearUpBtn
@onready var camera_btn: Button = %CameraBtn
@onready var reset_btn: Button = %ResetBtn
@onready var settings_btn: Button = %SettingsBtn

@onready var settings_panel: PanelContainer = %SettingsPanel
@onready var graphics_option: OptionButton = %GraphicsOption
@onready var control_option: OptionButton = %ControlOption
@onready var assist_option: OptionButton = %AssistOption
@onready var cam_dist_slider: HSlider = %CamDistSlider
@onready var close_settings_btn: Button = %CloseSettingsBtn

var _bike: MotorcycleController
var _camera_rig: MotorcycleCamera
var _hold_bindings: Array[Dictionary] = []
var _touch_fingers: Dictionary = {} # touch_index (int) -> binding index (int)
var _mouse_held_idx: int = -1


func _ready() -> void:
	_bike = get_node_or_null(bike_path) as MotorcycleController
	_camera_rig = get_node_or_null(camera_rig_path) as MotorcycleCamera

	if _bike:
		_bike.telemetry_updated.connect(_on_telemetry_updated)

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

	for action_btn in [camera_btn, reset_btn, settings_btn, tilt_calibrate_btn, gear_down_btn, gear_up_btn]:
		action_btn.focus_mode = Control.FOCUS_NONE

	gear_down_btn.pressed.connect(func() -> void: InputManager.trigger_gear_shift(-1))
	gear_up_btn.pressed.connect(func() -> void: InputManager.trigger_gear_shift(1))

	camera_btn.pressed.connect(func() -> void:
		InputManager.trigger_camera_switch()
		_update_camera_label()
	)
	reset_btn.pressed.connect(func() -> void:
		InputManager.trigger_reset_bike()
	)
	tilt_calibrate_btn.pressed.connect(func() -> void:
		InputManager.calibrate_tilt()
	)

	settings_btn.pressed.connect(_toggle_settings)
	close_settings_btn.pressed.connect(_toggle_settings)

	graphics_option.clear()
	graphics_option.add_item("LOW (Low-Spec Android)", 0)
	graphics_option.add_item("MEDIUM (Balanced)", 1)
	graphics_option.add_item("HIGH (Detailed)", 2)
	graphics_option.selected = int(GameSettings.graphics_preset)
	graphics_option.item_selected.connect(func(idx: int) -> void:
		GameSettings.set_graphics_preset(idx as GameSettings.GraphicsPreset)
	)

	control_option.clear()
	control_option.add_item("Touch Buttons", 0)
	control_option.add_item("Tilt Accelerometer", 1)
	control_option.selected = int(GameSettings.control_mode)
	control_option.item_selected.connect(func(idx: int) -> void:
		GameSettings.set_control_mode(idx as GameSettings.ControlMode)
	)

	assist_option.clear()
	assist_option.add_item("Beginner Assist", 0)
	assist_option.add_item("Advanced Rider", 1)
	assist_option.selected = int(GameSettings.assist_level)
	assist_option.item_selected.connect(func(idx: int) -> void:
		GameSettings.set_assist_level(idx as GameSettings.AssistLevel)
	)

	cam_dist_slider.value = GameSettings.camera_distance
	cam_dist_slider.value_changed.connect(func(val: float) -> void:
		GameSettings.set_camera_distance(val)
	)

	GameSettings.settings_changed.connect(_sync_control_visibility)
	_sync_control_visibility()
	_update_camera_label()
	settings_panel.visible = false


func _process(_delta: float) -> void:
	if settings_panel.visible or _bike == null:
		return
	speed_label.text = "%03d" % int(round(_bike.speed_kmh))
	var max_rpm: float = _bike.spec.max_rpm if _bike.spec else 8800.0
	rpm_bar.max_value = max_rpm
	rpm_bar.value = _bike.engine_rpm
	rpm_label.text = "%d RPM" % int(round(_bike.engine_rpm))
	lean_label.text = "LEAN %+02d°" % int(round(_bike.lean_angle_deg))


func _input(event: InputEvent) -> void:
	if settings_panel.visible:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_held_idx = _find_hold_button_at(mb, 14.0) if mb.pressed else -1
			_recompute_touch_states()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			var next_idx: int = _find_hold_button_at(mm, 18.0)
			if next_idx != _mouse_held_idx:
				_mouse_held_idx = next_idx
				_recompute_touch_states()
		elif _mouse_held_idx != -1:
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
		elif _touch_fingers.has(touch.index):
			_touch_fingers.erase(touch.index)
			_recompute_touch_states()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var hit_idx: int = _find_hold_button_at(drag, 24.0)
		if hit_idx != -1:
			_touch_fingers[drag.index] = hit_idx
		elif _touch_fingers.has(drag.index):
			_touch_fingers.erase(drag.index)
		_recompute_touch_states()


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
	for i in range(_hold_bindings.size()):
		var pressed: bool = (_mouse_held_idx == i)
		if not pressed:
			for finger_idx in _touch_fingers.keys():
				if int(_touch_fingers[finger_idx]) == i:
					pressed = true
					break
		var btn: Button = _hold_bindings[i]["btn"]
		var cb: Callable = _hold_bindings[i]["cb"]
		cb.call(pressed)
		btn.modulate = Color(1.0, 0.72, 0.42) if pressed else Color(1.0, 1.0, 1.0)


func _sync_control_visibility() -> void:
	var is_tilt: bool = GameSettings.control_mode == GameSettings.ControlMode.TILT_STEERING
	steer_left_btn.visible = not is_tilt
	steer_right_btn.visible = not is_tilt
	tilt_calibrate_btn.visible = is_tilt
	var is_manual_bike: bool = _bike != null and _bike.spec != null and _bike.spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC
	gear_shift_box.visible = is_manual_bike or GameSettings.manual_shift_enabled
	_touch_fingers.clear()
	_mouse_held_idx = -1
	_recompute_touch_states()


func _update_camera_label() -> void:
	if _camera_rig:
		camera_btn.text = "CAM: %s" % _camera_rig.get_mode_name()


func _toggle_settings() -> void:
	settings_panel.visible = not settings_panel.visible
	if settings_panel.visible:
		_touch_fingers.clear()
		_mouse_held_idx = -1
		_recompute_touch_states()


func _on_telemetry_updated(data: Dictionary) -> void:
	speed_label.text = "%03d" % int(round(data["speed_kmh"]))
	var rpm: float = data["rpm"]
	var max_rpm: float = data["max_rpm"]
	rpm_bar.max_value = max_rpm
	rpm_bar.value = rpm
	rpm_label.text = "%d RPM" % int(round(rpm))
	lean_label.text = "LEAN %+02d°" % int(round(data["lean_deg"]))

	var is_manual: bool = GameSettings.manual_shift_enabled or (_bike and _bike.spec and _bike.spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC)
	if is_manual:
		gear_label.text = "G%d" % int(data["gear"])
	else:
		gear_label.text = "CVT %.2f" % float(data["cvt_ratio"])

	if data["is_crashed"]:
		status_banner.text = "CRASHED — RECOVERING..."
		status_banner.visible = true
	elif data["is_wheelie"]:
		status_banner.text = "WHEELIE"
		status_banner.visible = true
	else:
		status_banner.visible = false
