class_name ProceduralScooterMesh
extends Node3D
## Builds a modular, mobile-optimized 3D scooter prototype ("Kalye 125")
## using Godot primitive/capsule/cylinder meshes so Phase 1 runs immediately
## without external asset dependencies while establishing swappable part nodes
## for Phase 2 customization.

var body_primary_color: Color = Color(0.86, 0.14, 0.14) # Racing red
var body_accent_color: Color = Color(0.11, 0.12, 0.15)  # Matte charcoal
var metal_color: Color = Color(0.72, 0.74, 0.78)        # Brushed aluminum

var front_fork_pivot: Node3D
var front_wheel_hub: Node3D
var rear_wheel_hub: Node3D
var front_wheel_mesh: Node3D
var rear_wheel_mesh: Node3D
var taillight_mat: StandardMaterial3D


func build_scooter(wheel_radius: float = 0.255) -> void:
	for child in get_children():
		child.queue_free()

	var mat_primary := StandardMaterial3D.new()
	mat_primary.albedo_color = body_primary_color
	mat_primary.metallic = 0.35
	mat_primary.roughness = 0.28

	var mat_matte := StandardMaterial3D.new()
	mat_matte.albedo_color = body_accent_color
	mat_matte.roughness = 0.72

	var mat_metal := StandardMaterial3D.new()
	mat_metal.albedo_color = metal_color
	mat_metal.metallic = 0.85
	mat_metal.roughness = 0.25

	var mat_tire := StandardMaterial3D.new()
	mat_tire.albedo_color = Color(0.08, 0.08, 0.09)
	mat_tire.roughness = 0.88

	var mat_seat := StandardMaterial3D.new()
	mat_seat.albedo_color = Color(0.12, 0.11, 0.12)
	mat_seat.roughness = 0.85

	var mat_headlight := StandardMaterial3D.new()
	mat_headlight.albedo_color = Color(0.95, 0.97, 1.0)
	mat_headlight.emission_enabled = true
	mat_headlight.emission = Color(0.95, 0.96, 1.0)
	mat_headlight.emission_energy_multiplier = 1.6

	taillight_mat = StandardMaterial3D.new()
	taillight_mat.albedo_color = Color(0.75, 0.06, 0.06)
	taillight_mat.emission_enabled = true
	taillight_mat.emission = Color(0.9, 0.08, 0.05)
	taillight_mat.emission_energy_multiplier = 0.6

	# --- CHASSIS & STEP-THROUGH UNDERBONE ---
	var chassis_group := Node3D.new()
	chassis_group.name = "ChassisGroup"
	add_child(chassis_group)

	# Lower floorboard
	var floorboard := _make_box("Floorboard", Vector3(0.36, 0.06, 0.56), Vector3(0.0, 0.26, -0.02), mat_matte)
	chassis_group.add_child(floorboard)

	# Under-seat main fairing body
	var rear_body := _make_box("RearBodyFairing", Vector3(0.34, 0.30, 0.72), Vector3(0.0, 0.50, 0.36), mat_primary)
	chassis_group.add_child(rear_body)

	# Side engine/CVT cover (left)
	var cvt_cover := _make_box("CVTCover", Vector3(0.12, 0.18, 0.44), Vector3(-0.15, 0.28, 0.48), mat_matte)
	chassis_group.add_child(cvt_cover)

	# Rear swingarm & shock
	var swingarm := _make_box("RearSwingarm", Vector3(0.06, 0.08, 0.46), Vector3(-0.14, 0.26, 0.48), mat_metal)
	chassis_group.add_child(swingarm)

	# Exhaust pipe & racing muffler (right side)
	var exhaust_header := _make_cylinder("ExhaustHeader", 0.022, 0.42, Vector3(0.15, 0.22, 0.32), Vector3(deg_to_rad(86.0), 0.0, 0.0), mat_metal)
	chassis_group.add_child(exhaust_header)
	var muffler := _make_cylinder("ExhaustMuffler", 0.052, 0.38, Vector3(0.18, 0.29, 0.58), Vector3(deg_to_rad(75.0), 0.0, 0.0), mat_matte)
	chassis_group.add_child(muffler)
	var muffler_tip := _make_cylinder("MufflerTip", 0.036, 0.08, Vector3(0.18, 0.35, 0.76), Vector3(deg_to_rad(75.0), 0.0, 0.0), mat_metal)
	chassis_group.add_child(muffler_tip)

	# Rider seat (stepped commuter/sport profile)
	var seat_front := _make_box("SeatFront", Vector3(0.28, 0.11, 0.42), Vector3(0.0, 0.68, 0.22), mat_seat)
	chassis_group.add_child(seat_front)
	var seat_rear := _make_box("SeatRear", Vector3(0.26, 0.12, 0.32), Vector3(0.0, 0.72, 0.52), mat_seat)
	chassis_group.add_child(seat_rear)

	# Front apron / leg shield
	var front_apron := _make_box("FrontApron", Vector3(0.36, 0.48, 0.22), Vector3(0.0, 0.54, -0.34), mat_primary)
	front_apron.rotation.x = deg_to_rad(-18.0)
	chassis_group.add_child(front_apron)

	# Dual sport-scooter LED headlights
	var headlight_l := _make_box("HeadlightLeft", Vector3(0.10, 0.06, 0.05), Vector3(-0.09, 0.52, -0.45), mat_headlight)
	headlight_l.rotation.x = deg_to_rad(-18.0)
	chassis_group.add_child(headlight_l)
	var headlight_r := _make_box("HeadlightRight", Vector3(0.10, 0.06, 0.05), Vector3(0.09, 0.52, -0.45), mat_headlight)
	headlight_r.rotation.x = deg_to_rad(-18.0)
	chassis_group.add_child(headlight_r)

	# Taillight
	var taillight := _make_box("Taillight", Vector3(0.18, 0.06, 0.05), Vector3(0.0, 0.64, 0.73), taillight_mat)
	chassis_group.add_child(taillight)

	# --- FRONT STEERING FORK & HANDLEBARS ---
	front_fork_pivot = Node3D.new()
	front_fork_pivot.name = "FrontForkPivot"
	front_fork_pivot.position = Vector3(0.0, 0.58, -0.42)
	add_child(front_fork_pivot)

	# Steering stem & telescopic forks (raked forward ~24 deg)
	var fork_raked := Node3D.new()
	fork_raked.rotation.x = deg_to_rad(-23.0)
	front_fork_pivot.add_child(fork_raked)

	var fork_left := _make_cylinder("ForkTubeLeft", 0.022, 0.52, Vector3(-0.08, -0.18, 0.0), Vector3.ZERO, mat_metal)
	fork_raked.add_child(fork_left)
	var fork_right := _make_cylinder("ForkTubeRight", 0.022, 0.52, Vector3(0.08, -0.18, 0.0), Vector3.ZERO, mat_metal)
	fork_raked.add_child(fork_right)

	# Front fender
	var front_fender := _make_box("FrontFender", Vector3(0.14, 0.04, 0.34), Vector3(0.0, -0.26, -0.02), mat_primary)
	fork_raked.add_child(front_fender)

	# Handlebar & cowl
	var bar_cowl := _make_box("HandlebarCowl", Vector3(0.24, 0.10, 0.14), Vector3(0.0, 0.34, 0.02), mat_matte)
	front_fork_pivot.add_child(bar_cowl)
	var handlebar := _make_cylinder("Handlebar", 0.016, 0.64, Vector3(0.0, 0.35, 0.04), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_metal)
	front_fork_pivot.add_child(handlebar)

	# Mirrors
	var mirror_l := _make_box("MirrorLeft", Vector3(0.10, 0.06, 0.02), Vector3(-0.28, 0.45, 0.02), mat_matte)
	front_fork_pivot.add_child(mirror_l)
	var mirror_r := _make_box("MirrorRight", Vector3(0.10, 0.06, 0.02), Vector3(0.28, 0.45, 0.02), mat_matte)
	front_fork_pivot.add_child(mirror_r)

	# --- WHEELS (Separated Hubs for Suspension Travel + Spin) ---
	front_wheel_hub = Node3D.new()
	front_wheel_hub.name = "FrontWheelHub"
	front_wheel_hub.position = Vector3(0.0, wheel_radius, -0.64)
	add_child(front_wheel_hub)

	front_wheel_mesh = _create_wheel_assembly("FrontWheel", wheel_radius, 0.095, mat_tire, mat_metal)
	front_wheel_hub.add_child(front_wheel_mesh)

	rear_wheel_hub = Node3D.new()
	rear_wheel_hub.name = "RearWheelHub"
	rear_wheel_hub.position = Vector3(0.0, wheel_radius, 0.64)
	add_child(rear_wheel_hub)

	rear_wheel_mesh = _create_wheel_assembly("RearWheel", wheel_radius, 0.115, mat_tire, mat_metal)
	rear_wheel_hub.add_child(rear_wheel_mesh)


func set_brake_light(braking: bool) -> void:
	if taillight_mat:
		taillight_mat.emission_energy_multiplier = 3.2 if braking else 0.6


func update_visuals(steer_rad: float, front_spin_delta: float, rear_spin_delta: float, front_y_offset: float, rear_y_offset: float) -> void:
	if front_fork_pivot:
		front_fork_pivot.rotation.y = steer_rad
	if front_wheel_hub:
		front_wheel_hub.rotation.y = steer_rad
		front_wheel_hub.position.y = front_y_offset
	if rear_wheel_hub:
		rear_wheel_hub.position.y = rear_y_offset
	if front_wheel_mesh:
		front_wheel_mesh.rotate_x(-front_spin_delta)
	if rear_wheel_mesh:
		rear_wheel_mesh.rotate_x(-rear_spin_delta)


func _create_wheel_assembly(node_name: String, radius: float, width: float, mat_tire: Material, mat_rim: Material) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = node_name

	# Outer tire cylinder
	var tire := MeshInstance3D.new()
	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = radius
	tire_mesh.bottom_radius = radius
	tire_mesh.height = width
	tire_mesh.radial_segments = 20
	tire.mesh = tire_mesh
	tire.rotation.z = deg_to_rad(90.0)
	tire.material_override = mat_tire
	wheel.add_child(tire)

	# Inner alloy rim
	var rim := MeshInstance3D.new()
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = radius * 0.64
	rim_mesh.bottom_radius = radius * 0.64
	rim_mesh.height = width + 0.01
	rim_mesh.radial_segments = 16
	rim.mesh = rim_mesh
	rim.rotation.z = deg_to_rad(90.0)
	rim.material_override = mat_rim
	wheel.add_child(rim)

	# Visible spoke bar so wheel rotation is clearly readable
	var spoke := _make_box("SpokeBar", Vector3(width + 0.018, radius * 1.15, 0.032), Vector3.ZERO, mat_rim)
	wheel.add_child(spoke)

	var spoke_cross := _make_box("SpokeCross", Vector3(width + 0.018, 0.032, radius * 1.15), Vector3.ZERO, mat_rim)
	wheel.add_child(spoke_cross)

	return wheel


func _make_box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = mat
	return mi


func _make_cylinder(node_name: String, radius: float, height: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 12
	mi.mesh = cyl
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	return mi
