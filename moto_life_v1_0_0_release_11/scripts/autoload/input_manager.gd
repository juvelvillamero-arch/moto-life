extends Node
## Aggregates touchscreen buttons, accelerometer tilt steering, keyboard, and gamepad input
## into normalized motorcycle control channels.

signal camera_switch_requested
signal reset_bike_requested
signal gear_shift_requested(delta: int)

var throttle: float = 0.0
var front_brake: float = 0.0
var rear_brake: float = 0.0
var steer: float = 0.0
var weight_shift: float = 0.0 # -1.0 tuck forward, +1.0 lean back for wheelies

var _touch_throttle: float = 0.0
var _touch_front_brake: float = 0.0
var _touch_rear_brake: float = 0.0
var _touch_steer_left: float = 0.0
var _touch_steer_right: float = 0.0
var _touch_wheelie: float = 0.0
var _tilt_zero_offset: float = 0.0


func _process(delta: float) -> void:
	var kb_throttle: float = Input.get_action_strength("throttle")
	var kb_front_brake: float = Input.get_action_strength("brake_front")
	var kb_rear_brake: float = Input.get_action_strength("brake_rear")
	var kb_steer: float = Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
	var kb_wheelie: float = Input.get_action_strength("wheelie_shift")

	throttle = clampf(maxf(kb_throttle, _touch_throttle), 0.0, 1.0)
	front_brake = clampf(maxf(kb_front_brake, _touch_front_brake), 0.0, 1.0)
	rear_brake = clampf(maxf(kb_rear_brake, _touch_rear_brake), 0.0, 1.0)
	weight_shift = clampf(maxf(kb_wheelie, _touch_wheelie), -1.0, 1.0)

	var target_steer: float = kb_steer
	if GameSettings.control_mode == GameSettings.ControlMode.TILT_STEERING:
		var accel: Vector3 = Input.get_accelerometer()
		# In landscape sensor orientation, accel.y or accel.x tilts left/right depending on device axis.
		# On Android landscape, X-axis carries roll tilt when held upright.
		var raw_tilt: float = clampf((accel.x - _tilt_zero_offset) / 6.5, -1.0, 1.0)
		if absf(raw_tilt) < GameSettings.tilt_deadzone:
			raw_tilt = 0.0
		else:
			raw_tilt = signf(raw_tilt) * (absf(raw_tilt) - GameSettings.tilt_deadzone) / (1.0 - GameSettings.tilt_deadzone)
		var tilt_steer: float = clampf(raw_tilt * GameSettings.tilt_sensitivity, -1.0, 1.0)
		if absf(kb_steer) > 0.05:
			target_steer = kb_steer
		else:
			target_steer = tilt_steer
	else:
		var touch_steer: float = _touch_steer_right - _touch_steer_left
		if absf(touch_steer) > 0.01:
			target_steer = touch_steer

	var steer_rate: float = 14.0 if GameSettings.assist_level == GameSettings.AssistLevel.BEGINNER else 19.0
	steer = move_toward(steer, clampf(target_steer, -1.0, 1.0), steer_rate * delta)

	if Input.is_action_just_pressed("camera_switch"):
		camera_switch_requested.emit()
	if Input.is_action_just_pressed("reset_bike"):
		reset_bike_requested.emit()
	if Input.is_action_just_pressed("gear_up"):
		gear_shift_requested.emit(1)
	if Input.is_action_just_pressed("gear_down"):
		gear_shift_requested.emit(-1)


func set_touch_throttle(pressed: bool) -> void:
	_touch_throttle = 1.0 if pressed else 0.0


func set_touch_front_brake(pressed: bool) -> void:
	_touch_front_brake = 1.0 if pressed else 0.0


func set_touch_rear_brake(pressed: bool) -> void:
	_touch_rear_brake = 1.0 if pressed else 0.0


func set_touch_steer_left(pressed: bool) -> void:
	_touch_steer_left = 1.0 if pressed else 0.0


func set_touch_steer_right(pressed: bool) -> void:
	_touch_steer_right = 1.0 if pressed else 0.0


func set_touch_wheelie(pressed: bool) -> void:
	_touch_wheelie = 1.0 if pressed else 0.0


func calibrate_tilt() -> void:
	var accel: Vector3 = Input.get_accelerometer()
	_tilt_zero_offset = accel.x


func trigger_camera_switch() -> void:
	camera_switch_requested.emit()


func trigger_reset_bike() -> void:
	reset_bike_requested.emit()


func trigger_gear_shift(delta_gear: int) -> void:
	gear_shift_requested.emit(delta_gear)
