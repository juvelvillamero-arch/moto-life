class_name MotorcycleCamera
extends Node3D
## 4-Mode MotoGP-Style Motorcycle Camera Controller:
## 0: 3rd Chase (Default - tight low/medium rear-tire & rider framing matching MotoGP mobile)
## 1: Close Chase (aggressive close tail + shoulder cam)
## 2: Cockpit (1st-person helmet visor view with TFT dash visible & rider head hidden)
## 3: Cinematic (low sweeping corner camera)
## Includes acceleration pullback, brake dive, apex look-ahead, subtle high-speed vibration,
## and physics raycast collision prevention.

enum CameraMode { THIRD_PERSON = 0, CLOSE_CHASE = 1, FIRST_PERSON = 2, CINEMATIC = 3 }

@export var target_bike_path: NodePath
@export var first_person_anchor_path: NodePath

@onready var camera: Camera3D = $Camera3D

var mode: CameraMode = CameraMode.THIRD_PERSON
var _bike: MotorcycleController
var _fp_anchor: Node3D
var _orbit_yaw_offset: float = 0.0
var _orbit_pitch_offset: float = 0.0
var _look_back_active: bool = false
var _smooth_pos: Vector3
var _smooth_yaw: float = 0.0
var _smooth_speed_mps: float = 0.0
var _smooth_accel_pull: float = 0.0
var _smooth_apex_offset: float = 0.0
var _vib_phase: float = 0.0


func _ready() -> void:
	_bike = get_node_or_null(target_bike_path) as MotorcycleController
	_fp_anchor = get_node_or_null(first_person_anchor_path) as Node3D
	if _bike:
		_smooth_pos = _bike.global_position
		_smooth_yaw = _bike.global_rotation.y

	InputManager.camera_switch_requested.connect(toggle_camera_mode)


func toggle_camera_mode() -> void:
	mode = ((int(mode) + 1) % 4) as CameraMode
	reset_orbit()
	if _bike and _bike.bike_builder:
		_bike.bike_builder.set_rider_head_visible(mode != CameraMode.FIRST_PERSON)


func adjust_orbit(delta_yaw_rad: float, delta_pitch_rad: float) -> void:
	_orbit_yaw_offset = wrapf(_orbit_yaw_offset + delta_yaw_rad, -PI, PI)
	_orbit_pitch_offset = clampf(_orbit_pitch_offset + delta_pitch_rad, -0.32, 0.52)


func set_look_back(active: bool) -> void:
	_look_back_active = active


func toggle_look_back() -> bool:
	_look_back_active = not _look_back_active
	if not _look_back_active:
		_orbit_yaw_offset = 0.0
		_orbit_pitch_offset = 0.0
	return _look_back_active


func is_looking_back() -> bool:
	return _look_back_active


func reset_orbit() -> void:
	_orbit_yaw_offset = 0.0
	_orbit_pitch_offset = 0.0
	_look_back_active = false


func get_mode_name() -> String:
	match mode:
		CameraMode.THIRD_PERSON:
			return "3rd Chase"
		CameraMode.CLOSE_CHASE:
			return "Close Chase"
		CameraMode.FIRST_PERSON:
			return "Cockpit"
		CameraMode.CINEMATIC:
			return "Cinematic"
	return "3rd Chase"


func _physics_process(delta: float) -> void:
	if _bike == null or camera == null:
		return

	if _bike.bike_builder:
		_bike.bike_builder.set_rider_head_visible(mode != CameraMode.FIRST_PERSON)

	var speed_t: float = clampf(_bike.speed_kmh / 135.0, 0.0, 1.0)
	var raw_accel: float = (_bike.speed_mps - _smooth_speed_mps) / maxf(delta, 0.008)
	_smooth_speed_mps = lerpf(_smooth_speed_mps, _bike.speed_mps, clampf(delta * 8.0, 0.0, 1.0))
	_smooth_accel_pull = lerpf(_smooth_accel_pull, clampf(raw_accel * 0.025, -0.22, 0.28), clampf(delta * 5.0, 0.0, 1.0))
	_smooth_apex_offset = lerpf(_smooth_apex_offset, clampf(_bike.lean_angle_deg / 45.0, -1.0, 1.0), clampf(delta * 4.5, 0.0, 1.0))
	_vib_phase += delta * (18.0 + speed_t * 36.0)

	var total_orbit_yaw: float = _orbit_yaw_offset + (PI if _look_back_active else 0.0)
	var is_orbited: bool = _look_back_active or absf(_orbit_yaw_offset) > 0.04 or absf(_orbit_pitch_offset) > 0.04

	if mode == CameraMode.FIRST_PERSON and _fp_anchor != null:
		global_position = _fp_anchor.global_position
		var bike_basis: Basis = _bike.global_transform.basis
		var target_quat: Quaternion = bike_basis.get_rotation_quaternion()
		var current_quat: Quaternion = global_transform.basis.get_rotation_quaternion()
		var slerp_rate: float = clampf(delta * 18.0 * GameSettings.camera_sensitivity, 0.0, 1.0)
		global_transform.basis = Basis(current_quat.slerp(target_quat, slerp_rate))
		camera.position = Vector3(sin(_vib_phase) * 0.002 * speed_t, cos(_vib_phase * 1.3) * 0.002 * speed_t, 0.0)
		camera.rotation = Vector3(deg_to_rad(-4.5) - _orbit_pitch_offset * 0.65, total_orbit_yaw, 0.0)
		camera.fov = lerpf(camera.fov, lerpf(74.0, 88.0, speed_t), clampf(delta * 6.0, 0.0, 1.0))
		return

	# Chase & Cinematic Camera Modes
	var follow_rate: float = clampf(delta * 18.0, 0.0, 1.0)
	_smooth_pos = _smooth_pos.lerp(_bike.global_position, follow_rate)

	var bike_fwd: Vector3 = -_bike.global_transform.basis.z
	var flat_fwd: Vector3 = Vector3(bike_fwd.x, 0.0, bike_fwd.z)
	if flat_fwd.length_squared() > 0.001:
		var target_yaw: float = atan2(-flat_fwd.x, -flat_fwd.z) + total_orbit_yaw - (_smooth_apex_offset * 0.10 if not is_orbited else 0.0)
		var yaw_blend: float = 16.0 if is_orbited else 7.5
		_smooth_yaw = lerp_angle(_smooth_yaw, target_yaw, clampf(delta * yaw_blend * GameSettings.camera_sensitivity, 0.0, 1.0))

	global_position = _smooth_pos
	global_rotation = Vector3(0.0, _smooth_yaw, 0.0)

	# Base framing calibrated to MotoGP mobile: rear wheel & rider centered lower-middle, long track view above
	var user_scale: float = clampf(GameSettings.camera_distance / 3.6, 0.72, 1.35)
	var dist: float = 2.48 * user_scale + _smooth_accel_pull
	var height: float = 1.28 * lerpf(0.92, 1.10, (user_scale - 0.72) / 0.63)
	var look_ahead_y: float = 0.86
	var side_x: float = _smooth_apex_offset * -0.18
	var base_fov: float = lerpf(64.0, 77.0, speed_t)
	var roll_scale: float = 0.16

	if mode == CameraMode.CLOSE_CHASE:
		dist = 2.08 * user_scale + _smooth_accel_pull * 0.7
		height = 1.16
		look_ahead_y = 0.84
		base_fov = lerpf(67.0, 80.0, speed_t)
		roll_scale = 0.22
	elif mode == CameraMode.CINEMATIC:
		dist = 2.95 * user_scale + _smooth_accel_pull
		height = 0.96
		look_ahead_y = 0.80
		side_x = _smooth_apex_offset * -0.45
		base_fov = lerpf(58.0, 72.0, speed_t)
		roll_scale = 0.28

	if is_orbited:
		dist *= 1.12
		height = clampf(height + 0.18 + _orbit_pitch_offset * 1.35, 0.58, 2.35)
		side_x = 0.0
		roll_scale = 0.0

	var vib_x: float = sin(_vib_phase) * 0.004 * speed_t
	var vib_y: float = cos(_vib_phase * 1.37) * 0.004 * speed_t
	var desired_local := Vector3(side_x + vib_x, height + vib_y, dist)

	# Prevent camera clipping through trackside barriers, grandstands, or terrain
	var anchor_world: Vector3 = _smooth_pos + Vector3(0.0, 0.95, 0.0)
	var cam_world_desired: Vector3 = to_global(desired_local)
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state:
		var q := PhysicsRayQueryParameters3D.create(anchor_world, cam_world_desired)
		q.exclude = [_bike.get_rid()]
		var hit: Dictionary = space_state.intersect_ray(q)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var safe_world: Vector3 = anchor_world.lerp(hit_pos, 0.86)
			desired_local = to_local(safe_world)
			desired_local.y = maxf(desired_local.y, 0.55)

	camera.position = desired_local
	var fwd_unit: Vector3 = flat_fwd.normalized() if flat_fwd.length_squared() > 0.001 else Vector3.FORWARD
	var look_dir: Vector3 = fwd_unit.rotated(Vector3.UP, total_orbit_yaw)
	var look_target: Vector3 = _smooth_pos + Vector3(0.0, look_ahead_y - _orbit_pitch_offset * 0.55, 0.0) + look_dir * 3.5
	camera.look_at(look_target, Vector3.UP)
	camera.rotation.z = deg_to_rad(-_bike.lean_angle_deg * roll_scale)
	camera.fov = lerpf(camera.fov, base_fov, clampf(delta * 5.5, 0.0, 1.0))
