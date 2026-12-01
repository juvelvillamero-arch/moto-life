class_name BikeFX
extends Node3D
## Mobile-optimized GPUParticles3D effects for tire smoke, off-road dirt/mud roost,
## and exhaust shift puffs. Scales particle emission cleanly with GameSettings.

var _smoke_particles: GPUParticles3D
var _roost_particles: GPUParticles3D
var _exhaust_particles: GPUParticles3D
var _roost_mat: StandardMaterial3D


func _ready() -> void:
	_build_particles()
	GameSettings.settings_changed.connect(_apply_fx_lod)
	_apply_fx_lod()


func _apply_fx_lod() -> void:
	var preset: int = int(GameSettings.graphics_preset)
	if _smoke_particles:
		_smoke_particles.amount = 8 if preset == GameSettings.GraphicsPreset.LOW else (14 if preset == GameSettings.GraphicsPreset.MEDIUM else 18)
		_smoke_particles.visibility_range_end = 75.0 * GameSettings.get_lod_distance_scale()
		_smoke_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _roost_particles:
		_roost_particles.amount = 8 if preset == GameSettings.GraphicsPreset.LOW else (16 if preset == GameSettings.GraphicsPreset.MEDIUM else 22)
		_roost_particles.visibility_range_end = 75.0 * GameSettings.get_lod_distance_scale()
		_roost_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _exhaust_particles:
		_exhaust_particles.amount = 4 if preset == GameSettings.GraphicsPreset.LOW else 10
		_exhaust_particles.visibility_range_end = 60.0 * GameSettings.get_lod_distance_scale()
		_exhaust_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_particles() -> void:
	# 1. Rear Tire Smoke / Hard Brake Skid
	_smoke_particles = GPUParticles3D.new()
	_smoke_particles.name = "TireSmokeFX"
	_smoke_particles.amount = 18
	_smoke_particles.lifetime = 0.55
	_smoke_particles.emitting = false
	_smoke_particles.local_coords = false
	_smoke_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var smoke_proc := ParticleProcessMaterial.new()
	smoke_proc.direction = Vector3(0.0, 0.35, 1.0)
	smoke_proc.spread = 24.0
	smoke_proc.initial_velocity_min = 0.8
	smoke_proc.initial_velocity_max = 2.2
	smoke_proc.gravity = Vector3(0.0, 0.8, 0.0)
	smoke_proc.scale_min = 0.25
	smoke_proc.scale_max = 0.72
	smoke_proc.color = Color(0.86, 0.88, 0.90, 0.42)
	_smoke_particles.process_material = smoke_proc

	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.14
	smoke_mesh.height = 0.28
	smoke_mesh.radial_segments = 6
	smoke_mesh.rings = 3
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.albedo_color = Color(0.88, 0.90, 0.93, 0.38)
	smoke_mesh.material = smoke_mat
	_smoke_particles.draw_pass_1 = smoke_mesh
	add_child(_smoke_particles)

	# 2. Dirt / Mud Roost
	_roost_particles = GPUParticles3D.new()
	_roost_particles.name = "DirtRoostFX"
	_roost_particles.amount = 22
	_roost_particles.lifetime = 0.48
	_roost_particles.emitting = false
	_roost_particles.local_coords = false
	_roost_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var roost_proc := ParticleProcessMaterial.new()
	roost_proc.direction = Vector3(0.0, 0.55, 1.0)
	roost_proc.spread = 28.0
	roost_proc.initial_velocity_min = 2.2
	roost_proc.initial_velocity_max = 5.2
	roost_proc.gravity = Vector3(0.0, -9.8, 0.0)
	roost_proc.scale_min = 0.12
	roost_proc.scale_max = 0.30
	_roost_particles.process_material = roost_proc

	var roost_mesh := BoxMesh.new()
	roost_mesh.size = Vector3(0.11, 0.11, 0.11)
	_roost_mat = StandardMaterial3D.new()
	_roost_mat.albedo_color = Color(0.42, 0.28, 0.16)
	_roost_mat.roughness = 0.92
	roost_mesh.material = _roost_mat
	_roost_particles.draw_pass_1 = roost_mesh
	add_child(_roost_particles)

	# 3. Exhaust Shift Puff
	_exhaust_particles = GPUParticles3D.new()
	_exhaust_particles.name = "ExhaustPuffFX"
	_exhaust_particles.amount = 10
	_exhaust_particles.lifetime = 0.28
	_exhaust_particles.one_shot = true
	_exhaust_particles.explosiveness = 0.85
	_exhaust_particles.emitting = false
	_exhaust_particles.local_coords = false
	_exhaust_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var exh_proc := ParticleProcessMaterial.new()
	exh_proc.direction = Vector3(0.0, 0.2, 1.0)
	exh_proc.spread = 15.0
	exh_proc.initial_velocity_min = 2.5
	exh_proc.initial_velocity_max = 4.5
	exh_proc.gravity = Vector3(0.0, 0.4, 0.0)
	exh_proc.scale_min = 0.10
	exh_proc.scale_max = 0.26
	_exhaust_particles.process_material = exh_proc

	var exh_mesh := SphereMesh.new()
	exh_mesh.radius = 0.09
	exh_mesh.height = 0.18
	exh_mesh.radial_segments = 6
	exh_mesh.rings = 3
	var exh_mat := StandardMaterial3D.new()
	exh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	exh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	exh_mat.albedo_color = Color(0.75, 0.78, 0.84, 0.34)
	exh_mesh.material = exh_mat
	_exhaust_particles.draw_pass_1 = exh_mesh
	add_child(_exhaust_particles)


func update_fx(rear_contact_local: Vector3, exhaust_local: Vector3, speed_kmh: float, lateral_speed: float, throttle_in: float, rear_brake_in: float, surface: String, is_rear_grounded: bool, rear_world_pos: Vector3 = Vector3.ZERO, fwd_world: Vector3 = Vector3.FORWARD) -> void:
	if _smoke_particles == null or _roost_particles == null:
		return

	if GameSettings.graphics_preset == GameSettings.GraphicsPreset.LOW:
		_smoke_particles.emitting = false
		_roost_particles.emitting = false
		return

	_smoke_particles.position = rear_contact_local
	_roost_particles.position = rear_contact_local
	_exhaust_particles.position = exhaust_local

	var is_offroad: bool = (surface == "dirt" or surface == "mud")
	var hard_slide: bool = is_rear_grounded and ((rear_brake_in > 0.72 and speed_kmh > 22.0) or absf(lateral_speed) > 4.6)
	var hard_launch: bool = is_rear_grounded and throttle_in > 0.88 and speed_kmh > 4.0 and speed_kmh < 32.0

	_smoke_particles.emitting = (not is_offroad) and (hard_slide or hard_launch)
	_roost_particles.emitting = is_offroad and is_rear_grounded and ((throttle_in > 0.35 and speed_kmh > 8.0) or hard_slide)
	if _roost_mat:
		_roost_mat.albedo_color = Color(0.20, 0.14, 0.09) if surface == "mud" else Color(0.45, 0.30, 0.18)

	if (hard_slide or hard_launch or (is_offroad and is_rear_grounded and throttle_in > 0.65 and speed_kmh > 18.0)) and rear_world_pos != Vector3.ZERO:
		ObjectPool.stamp_skidmark(rear_world_pos, fwd_world, surface, 0.82 if hard_slide else 0.52)


func trigger_shift_puff() -> void:
	if _exhaust_particles and GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW:
		_exhaust_particles.restart()
		_exhaust_particles.emitting = true
