class_name TestRoadGenerator
extends Node3D
## Realistic Open-Road Test Loop: 1.8 km closed circuit with grooved track asphalt,
## drag markers (0m, 201m, 402m, 805m), suspension bumps, sponsor barrier walls,
## MultiMesh-batched tropical streetlamps & acacia trees, and mountain horizon backdrop.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D

var _road_container: Node3D
var _props_container: Node3D


func _ready() -> void:
	_build_test_road()
	GameSettings.settings_changed.connect(_apply_environment_quality)
	_apply_environment_quality()


func _apply_environment_quality() -> void:
	if sun_light:
		match GameSettings.graphics_preset:
			GameSettings.GraphicsPreset.LOW:
				sun_light.shadow_enabled = false
			GameSettings.GraphicsPreset.MEDIUM:
				sun_light.shadow_enabled = true
				sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				sun_light.directional_shadow_max_distance = 75.0
			GameSettings.GraphicsPreset.HIGH:
				sun_light.shadow_enabled = true
				sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				sun_light.directional_shadow_max_distance = 135.0

	if world_env and world_env.environment:
		var env: Environment = world_env.environment
		env.fog_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		env.glow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		env.glow_intensity = 0.42

	if _props_container:
		_props_container.visible = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW


func _build_test_road() -> void:
	_road_container = Node3D.new()
	_road_container.name = "GeneratedRoad"
	add_child(_road_container)

	_props_container = Node3D.new()
	_props_container.name = "RoadsideProps"
	add_child(_props_container)

	var mat_grass := ProceduralPBR.make_grass_material(Color(0.21, 0.35, 0.17))
	var mat_track := ProceduralPBR.make_track_asphalt_material(Color(0.24, 0.25, 0.27), 0.68)
	var mat_asphalt := ProceduralPBR.make_asphalt_material(Color(0.16, 0.17, 0.19), 0.78)
	var mat_sponsor := ProceduralPBR.make_sponsor_banner_material()

	var mat_stripe := StandardMaterial3D.new()
	mat_stripe.albedo_color = Color(0.92, 0.86, 0.25)
	mat_stripe.roughness = 0.65

	var mat_white := StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.92, 0.94, 0.96)
	mat_white.roughness = 0.6

	var mat_bump := StandardMaterial3D.new()
	mat_bump.albedo_color = Color(0.85, 0.45, 0.12)
	mat_bump.roughness = 0.7

	# Ground plane
	_create_static_box("GroundTerrain", Vector3(1400.0, 1.0, 1600.0), Vector3(110.0, -0.5, -420.0), mat_grass)

	# Main 1,000m Test Straightaway (UV + UV2 grooved track asphalt)
	_build_uv_road("MainStraightRoad", 14.0, 40.0, -960.0, 0.12, mat_track)

	# Return straightaway parallel at X = +220m & connectors (real textured track asphalt)
	_build_uv_road_at("ReturnStraightRoad", 14.0, Vector3(220.0, 0.12, 40.0), Vector3(220.0, 0.12, -960.0), mat_track)
	_build_uv_road_at("NorthConnector", 14.0, Vector3(-7.0, 0.12, -967.0), Vector3(227.0, 0.12, -967.0), mat_track)
	_build_uv_road_at("SouthConnector", 14.0, Vector3(-7.0, 0.12, 47.0), Vector3(227.0, 0.12, 47.0), mat_track)

	# Outer perimeter safety barriers along main straightaway
	_create_static_box("LeftBarrier", Vector3(0.6, 0.95, 1014.0), Vector3(-7.5, 0.47, -460.0), mat_sponsor)
	_create_static_box("RightBarrier", Vector3(0.6, 0.95, 990.0), Vector3(7.5, 0.47, -460.0), mat_sponsor)

	var lod_scale: float = GameSettings.get_lod_distance_scale()

	# Centerline dashed yellow markers + Drag Distance Markers (0m, 201m, 402m, 805m)
	for i in range(48):
		var z_pos: float = 20.0 - float(i) * 20.0
		var dash := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.22, 0.02, 8.0)
		dash.mesh = box
		dash.position = Vector3(0.0, 0.132, z_pos)
		dash.material_override = mat_stripe
		dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dash.visibility_range_end = 120.0 * lod_scale
		dash.visibility_range_end_margin = 10.0
		_road_container.add_child(dash)

	var markers: Array[float] = [0.0, -201.0, -402.0, -805.0]
	for dist_z in markers:
		var line := MeshInstance3D.new()
		var line_box := BoxMesh.new()
		line_box.size = Vector3(13.4, 0.025, 0.5)
		line.mesh = line_box
		line.position = Vector3(0.0, 0.135, dist_z)
		line.material_override = mat_white
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		line.visibility_range_end = 150.0 * lod_scale
		_road_container.add_child(line)

	# Suspension test bumps at Z = -85m, -92m, -99m (right lane only)
	for b in range(3):
		var bump_z: float = -85.0 - float(b) * 7.0
		_create_static_box("SuspensionBump_%d" % b, Vector3(5.5, 0.09, 0.9), Vector3(3.5, 0.12, bump_z), mat_bump)

	# Batched MultiMesh Tropical Streetlamps & Acacia Trees (4 draw calls total!)
	var mat_pole := StandardMaterial3D.new()
	mat_pole.albedo_color = Color(0.55, 0.58, 0.62)
	mat_pole.metallic = 0.78
	mat_pole.roughness = 0.30
	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.96, 0.85)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.95, 0.82)
	mat_lamp.emission_energy_multiplier = 2.0
	var mat_foliage := StandardMaterial3D.new()
	mat_foliage.albedo_color = Color(0.14, 0.36, 0.14)
	mat_foliage.roughness = 0.92
	var mat_trunk := StandardMaterial3D.new()
	mat_trunk.albedo_color = Color(0.35, 0.24, 0.14)
	mat_trunk.roughness = 0.95

	var count := 20
	var pole_m := CylinderMesh.new()
	pole_m.top_radius = 0.07; pole_m.bottom_radius = 0.10; pole_m.height = 6.2; pole_m.radial_segments = 8
	var arm_m := BoxMesh.new(); arm_m.size = Vector3(1.6, 0.08, 0.12)
	var lamp_m := BoxMesh.new(); lamp_m.size = Vector3(0.45, 0.06, 0.22)
	var trunk_m := CylinderMesh.new()
	trunk_m.top_radius = 0.14; trunk_m.bottom_radius = 0.24; trunk_m.height = 4.8; trunk_m.radial_segments = 7
	var crown_m := SphereMesh.new()
	crown_m.radius = 2.6; crown_m.height = 2.1; crown_m.radial_segments = 9; crown_m.rings = 4

	var mm_pole := MultiMesh.new(); mm_pole.transform_format = MultiMesh.TRANSFORM_3D; mm_pole.mesh = pole_m; mm_pole.instance_count = count
	var mm_arm := MultiMesh.new(); mm_arm.transform_format = MultiMesh.TRANSFORM_3D; mm_arm.mesh = arm_m; mm_arm.instance_count = count
	var mm_lamp := MultiMesh.new(); mm_lamp.transform_format = MultiMesh.TRANSFORM_3D; mm_lamp.mesh = lamp_m; mm_lamp.instance_count = count
	var mm_trunk := MultiMesh.new(); mm_trunk.transform_format = MultiMesh.TRANSFORM_3D; mm_trunk.mesh = trunk_m; mm_trunk.instance_count = count
	var mm_crown := MultiMesh.new(); mm_crown.transform_format = MultiMesh.TRANSFORM_3D; mm_crown.mesh = crown_m; mm_crown.instance_count = count

	for p in range(count):
		var pz: float = -float(p) * 48.0
		mm_pole.set_instance_transform(p, Transform3D(Basis(), Vector3(-8.8, 3.1, pz)))
		mm_arm.set_instance_transform(p, Transform3D(Basis(), Vector3(-8.0, 6.1, pz)))
		mm_lamp.set_instance_transform(p, Transform3D(Basis(), Vector3(-7.3, 6.04, pz)))
		mm_trunk.set_instance_transform(p, Transform3D(Basis(), Vector3(13.2, 2.4, pz - 12.0)))
		mm_crown.set_instance_transform(p, Transform3D(Basis(), Vector3(13.2, 5.1, pz - 12.0)))

	for pair in [
		[mm_pole, mat_pole], [mm_arm, mat_pole], [mm_lamp, mat_lamp],
		[mm_trunk, mat_trunk], [mm_crown, mat_foliage]
	]:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = pair[0]
		mmi.material_override = pair[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 155.0 * lod_scale
		mmi.visibility_range_end_margin = 16.0
		_props_container.add_child(mmi)

	# Distant Sierra Madre style green mountains around horizon
	var mat_hill := StandardMaterial3D.new()
	mat_hill.albedo_color = Color(0.18, 0.34, 0.21)
	mat_hill.roughness = 0.95
	for h_i in range(10):
		var hill := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 1.0; hm.height = 1.4; hm.radial_segments = 8
		hill.mesh = hm
		hill.position = Vector3(-260.0 + float(h_i) * 85.0, 18.0, -1090.0)
		hill.scale = Vector3(120.0, 42.0, 85.0)
		hill.material_override = mat_hill
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_road_container.add_child(hill)

	ObjectPool.ensure_skidmark_ring(_road_container)


func _build_uv_road(node_name: String, width: float, z_start: float, z_end: float, y_top: float, mat: Material) -> void:
	_build_uv_road_at(node_name, width, Vector3(0.0, y_top, z_start), Vector3(0.0, y_top, z_end), mat)


func _build_uv_road_at(node_name: String, width: float, p_start: Vector3, p_end: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.add_to_group("asphalt")

	var delta_v: Vector3 = p_end - p_start
	var length: float = maxf(1.0, delta_v.length())
	var fwd: Vector3 = delta_v / length
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var mid: Vector3 = (p_start + p_end) * 0.5

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.12, length)
	col.shape = shape
	col.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), mid - Vector3(0.0, 0.06, 0.0))
	body.add_child(col)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var v_max: float = length * 0.12
	var bl: Vector3 = p_start - right * hw
	var br: Vector3 = p_start + right * hw
	var tl: Vector3 = p_end - right * hw
	var tr: Vector3 = p_end + right * hw
	var uv2_scale: float = 0.42

	st.set_uv(Vector2(0.0, 0.0)); st.set_uv2(Vector2(bl.x, bl.z) * uv2_scale); st.add_vertex(bl)
	st.set_uv(Vector2(0.0, v_max)); st.set_uv2(Vector2(tl.x, tl.z) * uv2_scale); st.add_vertex(tl)
	st.set_uv(Vector2(1.0, 0.0)); st.set_uv2(Vector2(br.x, br.z) * uv2_scale); st.add_vertex(br)
	st.set_uv(Vector2(1.0, 0.0)); st.set_uv2(Vector2(br.x, br.z) * uv2_scale); st.add_vertex(br)
	st.set_uv(Vector2(0.0, v_max)); st.set_uv2(Vector2(tl.x, tl.z) * uv2_scale); st.add_vertex(tl)
	st.set_uv(Vector2(1.0, v_max)); st.set_uv2(Vector2(tr.x, tr.z) * uv2_scale); st.add_vertex(tr)
	st.generate_normals()

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	body.add_child(mi)
	_road_container.add_child(body)


func _create_static_box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	body.add_child(mi)
	_road_container.add_child(body)
