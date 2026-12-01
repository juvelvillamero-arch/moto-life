class_name GarageWorkshop
extends Node3D
## Interactive 3D Garage Workshop stage with turntable stand, orbit/zoom touch camera,
## real-time ModularBikeBuilder updates, category camera focus presets, and live exhaust rev test.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var bike_mount: Node3D = $BikeMount
@onready var bike_builder: ModularBikeBuilder = $BikeMount/ModularBikeBuilder
@onready var orbit_pivot: Node3D = $OrbitPivot
@onready var camera: Camera3D = $OrbitPivot/Camera3D
@onready var audio_synth: EngineAudioSynth = $EngineAudioSynth
@onready var workshop_light: SpotLight3D = $WorkshopSpotLight
@onready var floor_mesh: MeshInstance3D = $Floor
@onready var back_wall_mesh: MeshInstance3D = $BackWall

var yaw_deg: float = -38.0
var pitch_deg: float = -12.0
var zoom_dist: float = 2.65
var target_yaw_deg: float = -38.0
var target_pitch_deg: float = -12.0
var target_zoom_dist: float = 2.65
var target_focus_offset: Vector3 = Vector3(0.0, 0.56, 0.0)
var _current_focus: Vector3 = Vector3(0.0, 0.56, 0.0)

var _dragging: bool = false
var _revving: bool = false
var _rev_rpm: float = 1650.0
var _preview_active: bool = false
var _preview_bike_id: String = ""
var _preview_cfg: Dictionary = {}
var _preview_spec: MotorcycleSpec = null
var _preview_exhaust_profile: int = 0


func _ready() -> void:
	_build_workshop_studio()
	GarageManager.garage_changed.connect(_rebuild_preview_bike)
	_rebuild_preview_bike()
	_apply_graphics_quality()
	GameSettings.settings_changed.connect(_apply_graphics_quality)


func _apply_graphics_quality() -> void:
	if workshop_light:
		workshop_light.shadow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
	if world_env and world_env.environment:
		world_env.environment.glow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		world_env.environment.glow_intensity = 0.55


func _build_workshop_studio() -> void:
	if floor_mesh:
		floor_mesh.material_override = ProceduralPBR.make_garage_epoxy_floor_material()
	if back_wall_mesh:
		var wall_mat := ProceduralPBR.make_concrete_material(Color(0.09, 0.11, 0.14))
		wall_mat.roughness = 0.62
		back_wall_mesh.material_override = wall_mat

	var props := Node3D.new()
	props.name = "WorkshopBayProps"
	add_child(props)

	var dark_anodized := StandardMaterial3D.new()
	dark_anodized.albedo_color = Color(0.11, 0.13, 0.16)
	dark_anodized.metallic = 0.75
	dark_anodized.roughness = 0.30

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.74, 0.77, 0.82)
	steel.metallic = 0.88
	steel.roughness = 0.22

	var amber_led := StandardMaterial3D.new()
	amber_led.albedo_color = Color(0.98, 0.48, 0.10)
	amber_led.emission_enabled = true
	amber_led.emission = Color(0.98, 0.46, 0.08)
	amber_led.emission_energy_multiplier = 1.9

	var cyan_led := StandardMaterial3D.new()
	cyan_led.albedo_color = Color(0.18, 0.80, 0.98)
	cyan_led.emission_enabled = true
	cyan_led.emission = Color(0.16, 0.76, 0.98)
	cyan_led.emission_energy_multiplier = 1.55

	# Outer & Inner illuminated turntable rings
	var outer_ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.outer_radius = 1.58
	tm.inner_radius = 1.51
	tm.rings = 40
	outer_ring.mesh = tm
	outer_ring.position = Vector3(0.0, 0.055, 0.0)
	outer_ring.material_override = amber_led
	props.add_child(outer_ring)

	var inner_ring := MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.outer_radius = 1.24
	tm2.inner_radius = 1.20
	tm2.rings = 36
	inner_ring.mesh = tm2
	inner_ring.position = Vector3(0.0, 0.082, 0.0)
	inner_ring.material_override = cyan_led
	props.add_child(inner_ring)

	# Brushed-steel dyno rollers + front wheel chock cradle on the turntable
	for rz in [0.58, 0.78]:
		var roller := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.055
		rm.bottom_radius = 0.055
		rm.height = 0.72
		roller.mesh = rm
		roller.position = Vector3(0.0, 0.072, rz)
		roller.rotation = Vector3(0.0, 0.0, deg_to_rad(90.0))
		roller.material_override = steel
		props.add_child(roller)

	var chock_base := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(0.28, 0.04, 0.34)
	chock_base.mesh = cbm
	chock_base.position = Vector3(0.0, 0.095, -0.78)
	chock_base.material_override = dark_anodized
	props.add_child(chock_base)
	for cx in [-0.12, 0.12]:
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.035, 0.24, 0.14)
		arm.mesh = am
		arm.position = Vector3(cx, 0.20, -0.84)
		arm.material_override = amber_led
		props.add_child(arm)

	# Pit bay perimeter safety border lines around turntable
	for side_z in [-2.05, 2.05]:
		var stripe := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(4.3, 0.008, 0.07)
		stripe.mesh = sbm
		stripe.position = Vector3(0.0, 0.004, side_z)
		stripe.material_override = amber_led
		props.add_child(stripe)
	for side_x in [-2.15, 2.15]:
		var stripe_x := MeshInstance3D.new()
		var sbx := BoxMesh.new()
		sbx.size = Vector3(0.07, 0.008, 4.18)
		stripe_x.mesh = sbx
		stripe_x.position = Vector3(side_x, 0.004, 0.0)
		stripe_x.material_override = cyan_led
		props.add_child(stripe_x)

	# 4-Post Motorsport Truss Gantry & Overhead Softbox LED Array
	for gx in [-2.35, 2.35]:
		for gz in [-2.05, 2.05]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.11, 3.45, 0.11)
			post.mesh = pm
			post.position = Vector3(gx, 1.725, gz)
			post.material_override = dark_anodized
			props.add_child(post)
	for gz in [-2.05, 2.05]:
		var beam_x := MeshInstance3D.new()
		var bxm := BoxMesh.new()
		bxm.size = Vector3(4.82, 0.12, 0.12)
		beam_x.mesh = bxm
		beam_x.position = Vector3(0.0, 3.42, gz)
		beam_x.material_override = dark_anodized
		props.add_child(beam_x)
	for gx in [-2.35, 2.35]:
		var beam_z := MeshInstance3D.new()
		var bzm := BoxMesh.new()
		bzm.size = Vector3(0.12, 0.12, 4.22)
		beam_z.mesh = bzm
		beam_z.position = Vector3(gx, 3.42, 0.0)
		beam_z.material_override = dark_anodized
		props.add_child(beam_z)

	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.95, 0.98, 1.0)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.92, 0.96, 1.0)
	led_mat.emission_energy_multiplier = 2.6
	for lx in [-1.5, -0.5, 0.5, 1.5]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11, 0.055, 3.4)
		bar.mesh = bm
		bar.position = Vector3(lx, 3.36, 0.0)
		bar.material_override = led_mat
		props.add_child(bar)

	# Studio bounce fill lights (warm key + cool side fill) for glossy paintwork pop
	var fill_warm := OmniLight3D.new()
	fill_warm.position = Vector3(2.2, 1.9, 1.8)
	fill_warm.light_color = Color(1.0, 0.86, 0.72)
	fill_warm.light_energy = 1.45
	fill_warm.omni_range = 7.5
	props.add_child(fill_warm)

	var fill_cool := OmniLight3D.new()
	fill_cool.position = Vector3(-2.4, 1.8, 1.4)
	fill_cool.light_color = Color(0.62, 0.84, 1.0)
	fill_cool.light_energy = 1.35
	fill_cool.omni_range = 7.5
	props.add_child(fill_cool)

	# Back wall MOTO LIFE Motorsport Banner & Pegboard
	var banner := MeshInstance3D.new()
	var ban_m := BoxMesh.new()
	ban_m.size = Vector3(5.6, 1.35, 0.08)
	banner.mesh = ban_m
	banner.position = Vector3(0.0, 2.85, -4.32)
	banner.material_override = ProceduralPBR.make_garage_banner_material()
	props.add_child(banner)

	var pegboard := MeshInstance3D.new()
	var pbm := BoxMesh.new()
	pbm.size = Vector3(2.2, 1.05, 0.06)
	pegboard.mesh = pbm
	pegboard.position = Vector3(2.2, 1.65, -4.32)
	pegboard.material_override = dark_anodized
	props.add_child(pegboard)

	# Red mechanic tool cabinet with chrome drawer trim & spare racing slicks
	var red_paint := ProceduralPBR.make_automotive_paint(Color(0.84, 0.12, 0.12), 0.42, 0.20)
	var toolbox := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(1.65, 1.12, 0.62)
	toolbox.mesh = tbm
	toolbox.position = Vector3(-2.45, 0.56, -3.95)
	toolbox.material_override = red_paint
	props.add_child(toolbox)
	for dy in [0.24, 0.44, 0.64, 0.84, 1.00]:
		var handle := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(1.42, 0.03, 0.03)
		handle.mesh = hm
		handle.position = Vector3(-2.45, dy, -3.63)
		handle.material_override = steel
		props.add_child(handle)

	var workbench := MeshInstance3D.new()
	var wbm := BoxMesh.new()
	wbm.size = Vector3(2.35, 0.94, 0.68)
	workbench.mesh = wbm
	workbench.position = Vector3(2.2, 0.47, -3.95)
	workbench.material_override = dark_anodized
	props.add_child(workbench)
	var bench_top := MeshInstance3D.new()
	var btm := BoxMesh.new()
	btm.size = Vector3(2.40, 0.05, 0.72)
	bench_top.mesh = btm
	bench_top.position = Vector3(2.2, 0.96, -3.95)
	bench_top.material_override = steel
	props.add_child(bench_top)

	# Dyno telemetry screen on workbench
	var monitor := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.68, 0.42, 0.05)
	monitor.mesh = mm
	monitor.position = Vector3(2.2, 1.24, -4.05)
	monitor.material_override = cyan_led
	props.add_child(monitor)

	var tire_mat := ProceduralPBR.make_tire_material(false, true)
	for t in range(4):
		var spare := MeshInstance3D.new()
		var stm := TorusMesh.new()
		stm.outer_radius = 0.31
		stm.inner_radius = 0.19
		spare.mesh = stm
		spare.position = Vector3(-0.75 + float(t) * 0.25, 0.31, -4.02)
		spare.rotation = Vector3(deg_to_rad(82.0), 0.0, deg_to_rad(90.0))
		spare.material_override = tire_mat
		props.add_child(spare)


func preview_part(part_id: String) -> void:
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part == null:
		return
	var cfg: Dictionary = GarageManager.build_preview_config_with_part(part_id, GarageManager.active_bike_id)
	var spec: MotorcycleSpec = GarageManager.build_modified_spec_with_config(GarageManager.active_bike_id, cfg)
	if spec == null:
		return
	_preview_active = true
	_preview_bike_id = GarageManager.active_bike_id
	_preview_cfg = cfg
	_preview_spec = spec
	_preview_exhaust_profile = GarageManager.get_exhaust_profile_for_config(cfg)
	_rebuild_preview_bike()
	focus_for_slot(part.slot)


func preview_bike(bike_id: String) -> void:
	var cfg: Dictionary = GarageManager.bike_configs.get(bike_id, GarageManager._create_default_config(bike_id)).duplicate(true)
	var spec: MotorcycleSpec = GarageManager.build_modified_spec_with_config(bike_id, cfg)
	if spec == null:
		return
	_preview_active = true
	_preview_bike_id = bike_id
	_preview_cfg = cfg
	_preview_spec = spec
	_preview_exhaust_profile = GarageManager.get_exhaust_profile_for_config(cfg)
	_rebuild_preview_bike()
	reset_camera_angle()


func clear_preview() -> void:
	if not _preview_active:
		return
	_preview_active = false
	_preview_bike_id = ""
	_preview_cfg.clear()
	_preview_spec = null
	_preview_exhaust_profile = 0
	_rebuild_preview_bike()
	reset_camera_angle()


func is_previewing() -> bool:
	return _preview_active


func _rebuild_preview_bike() -> void:
	if _preview_active and _preview_spec != null and _preview_bike_id != "":
		bike_builder.build_from_garage(_preview_bike_id, _preview_cfg, _preview_spec, false)
		audio_synth.set_exhaust_profile(_preview_exhaust_profile)
		return
	var mod_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	if mod_spec == null:
		return
	bike_builder.build_from_garage(GarageManager.active_bike_id, GarageManager.get_active_config(), mod_spec, false)
	audio_synth.set_exhaust_profile(GarageManager.get_active_exhaust_profile())


func focus_for_slot(slot: BikePart.Slot) -> void:
	match slot:
		BikePart.Slot.FRONT_COVER, BikePart.Slot.LIGHTS, BikePart.Slot.HANDLEBARS, BikePart.Slot.MIRRORS:
			target_yaw_deg = -26.0
			target_pitch_deg = -10.0
			target_zoom_dist = 2.25
			target_focus_offset = Vector3(0.0, 0.65, -0.35)
		BikePart.Slot.EXHAUST:
			target_yaw_deg = 128.0
			target_pitch_deg = -10.0
			target_zoom_dist = 2.15
			target_focus_offset = Vector3(0.0, 0.38, 0.45)
		BikePart.Slot.ENGINE_BLOCK, BikePart.Slot.INTAKE, BikePart.Slot.TRANSMISSION, BikePart.Slot.ECU:
			target_yaw_deg = -98.0
			target_pitch_deg = -8.0
			target_zoom_dist = 2.05
			target_focus_offset = Vector3(0.0, 0.40, 0.28)
		BikePart.Slot.WHEELS, BikePart.Slot.TIRES, BikePart.Slot.BRAKES, BikePart.Slot.SUSPENSION:
			target_yaw_deg = 52.0
			target_pitch_deg = -6.0
			target_zoom_dist = 2.20
			target_focus_offset = Vector3(0.0, 0.34, -0.45)
		_:
			reset_camera_angle()


func reset_camera_angle() -> void:
	target_yaw_deg = -38.0
	target_pitch_deg = -12.0
	target_zoom_dist = 2.65
	target_focus_offset = Vector3(0.0, 0.56, 0.0)


func adjust_zoom(delta_zoom: float) -> void:
	target_zoom_dist = clampf(target_zoom_dist + delta_zoom, 1.65, 3.9)


func set_revving(active: bool) -> void:
	_revving = active


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			adjust_zoom(-0.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			adjust_zoom(0.2)

	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		target_yaw_deg -= mm.relative.x * 0.42
		target_pitch_deg = clampf(target_pitch_deg - mm.relative.y * 0.32, -45.0, 6.0)

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		target_yaw_deg -= sd.relative.x * 0.45
		target_pitch_deg = clampf(target_pitch_deg - sd.relative.y * 0.35, -45.0, 6.0)


func _process(delta: float) -> void:
	yaw_deg = lerpf(yaw_deg, target_yaw_deg, clampf(delta * 10.0, 0.0, 1.0))
	pitch_deg = lerpf(pitch_deg, target_pitch_deg, clampf(delta * 10.0, 0.0, 1.0))
	zoom_dist = lerpf(zoom_dist, target_zoom_dist, clampf(delta * 10.0, 0.0, 1.0))
	_current_focus = _current_focus.lerp(target_focus_offset, clampf(delta * 8.0, 0.0, 1.0))

	orbit_pivot.position = _current_focus
	orbit_pivot.rotation = Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0)
	camera.position = Vector3(0.0, 0.0, zoom_dist)
	camera.look_at(_current_focus, Vector3.UP)

	var mod_spec: MotorcycleSpec = _preview_spec if (_preview_active and _preview_spec != null) else GarageManager.build_modified_spec()
	var idle_r: float = mod_spec.idle_rpm if mod_spec else 1650.0
	var max_r: float = mod_spec.max_rpm if mod_spec else 8800.0
	if _revving:
		_rev_rpm = lerpf(_rev_rpm, max_r * 0.94, clampf(delta * 7.5, 0.0, 1.0))
		audio_synth.set_engine_state(_rev_rpm, 1.0)
	else:
		_rev_rpm = lerpf(_rev_rpm, idle_r, clampf(delta * 4.5, 0.0, 1.0))
		audio_synth.set_engine_state(_rev_rpm, 0.05)
