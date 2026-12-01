class_name RiderRig
extends Node3D
## Articulated 3D motorcycle rider rig supporting optional Skeletal .glb character
## override (res://assets/models/rider/rider_racersuit.glb) or detailed PBR procedural
## racer with satin leather suit/jacket, graphic helmet, racing boots & gloves, and
## multi-state posture animation (cruise, accel tuck, brake brace, corner hang-off, MX stand).

var _hips_pivot: Node3D
var _torso_pivot: Node3D
var _head_pivot: Node3D
var _thigh_l: Node3D
var _thigh_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _forearm_l: Node3D
var _forearm_r: Node3D
var _custom_skel: Skeleton3D
var _custom_head_mesh: Node3D

var _base_seat_pos: Vector3 = Vector3(0.0, 0.74, 0.24)
var _base_peg_l: Vector3 = Vector3(-0.21, 0.31, 0.12)
var _base_peg_r: Vector3 = Vector3(0.21, 0.31, 0.12)
var _base_grip_l: Vector3 = Vector3(-0.28, 0.88, -0.34)
var _base_grip_r: Vector3 = Vector3(0.28, 0.88, -0.34)
var _fork_pivot_pos: Vector3 = Vector3(0.0, 0.58, -0.42)

var _style: String = "scooter" # "scooter", "underbone", "sport_gp", "motocross"
var _smooth_tuck: float = 0.0
var _smooth_hang: float = 0.0
var _smooth_brake: float = 0.0
var _smooth_stand: float = 0.0
var _smooth_mx_leg_l: float = 0.0
var _smooth_mx_leg_r: float = 0.0


func build_rider(
	style: String,
	suit_primary: Color,
	suit_accent: Color,
	seat_pos: Vector3,
	peg_pos: Vector3,
	grip_pos: Vector3,
	fork_pivot_pos: Vector3
) -> void:
	_custom_skel = null
	_custom_head_mesh = null
	for c in get_children():
		c.queue_free()

	_style = style
	_base_seat_pos = seat_pos
	_base_peg_l = Vector3(-absf(peg_pos.x), peg_pos.y, peg_pos.z)
	_base_peg_r = Vector3(absf(peg_pos.x), peg_pos.y, peg_pos.z)
	_base_grip_l = Vector3(-absf(grip_pos.x), grip_pos.y, grip_pos.z)
	_base_grip_r = Vector3(absf(grip_pos.x), grip_pos.y, grip_pos.z)
	_fork_pivot_pos = fork_pivot_pos

	# Optional imported Skeleton3D rider model hook (see assets/ASSETS_MANIFEST.md)
	var rider_glb_path: String = "res://assets/models/rider/rider_racersuit.glb"
	if ResourceLoader.exists(rider_glb_path):
		var packed: Resource = ResourceLoader.load(rider_glb_path)
		if packed is PackedScene:
			var inst: Node = (packed as PackedScene).instantiate()
			inst.position = _base_seat_pos
			add_child(inst)
			_custom_skel = _find_skeleton(inst)
			_custom_head_mesh = inst.find_child("Helmet*", true, false) as Node3D
			return

	# Realistic PBR satin leather jacket, kevlar armor suit, angular racing helmet
	var mat_leather := ProceduralPBR.make_leather_material(Color(0.11, 0.11, 0.13))
	var mat_suit_color := ProceduralPBR.make_leather_material(suit_primary.lerp(Color(0.12, 0.13, 0.15), 0.45))
	var mat_pants := ProceduralPBR.make_leather_material(Color(0.14, 0.15, 0.18))
	var mat_armor := _mat(Color(0.16, 0.17, 0.20), 0.36, 0.38)
	var mat_skin := _mat(Color(0.76, 0.58, 0.46), 0.02, 0.68)
	var mat_accent := ProceduralPBR.make_automotive_paint(suit_accent, 0.45, 0.18)
	var mat_helmet_base := ProceduralPBR.make_automotive_paint(Color(0.16, 0.17, 0.20), 0.55, 0.14)
	var mat_helmet_stripe := ProceduralPBR.make_automotive_paint(suit_primary, 0.65, 0.12)
	var mat_boot_sole := _mat(Color(0.92, 0.93, 0.95), 0.04, 0.78)

	var mat_visor := StandardMaterial3D.new()
	mat_visor.albedo_color = Color(0.04, 0.05, 0.08)
	mat_visor.metallic = 0.92
	mat_visor.roughness = 0.06
	mat_visor.clearcoat_enabled = true
	mat_visor.clearcoat = 1.0

	_hips_pivot = Node3D.new()
	_hips_pivot.name = "RiderHips"
	_hips_pivot.position = _base_seat_pos
	add_child(_hips_pivot)

	# Pelvis & Riding Pants Seat
	_add_capsule(_hips_pivot, "Pelvis", 0.118, 0.25, Vector3(0.0, 0.06, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_pants)

	# Upper Torso Pivot
	_torso_pivot = Node3D.new()
	_torso_pivot.name = "RiderTorso"
	_torso_pivot.position = Vector3(0.0, 0.10, 0.01)
	_hips_pivot.add_child(_torso_pivot)

	# Sculpted Athletic Racing Suit Torso (vertical Y loft)
	var torso_mesh := MeshInstance3D.new()
	torso_mesh.mesh = ProceduralPBR.create_vertical_loft_mesh([
		{"y": 0.02, "z": 0.0, "rx": 0.128, "rz": 0.092},
		{"y": 0.16, "z": -0.01, "rx": 0.145, "rz": 0.105},
		{"y": 0.34, "z": -0.015, "rx": 0.176, "rz": 0.115},
		{"y": 0.46, "z": -0.01, "rx": 0.156, "rz": 0.100},
		{"y": 0.51, "z": 0.0, "rx": 0.085, "rz": 0.072},
	], 20)
	torso_mesh.material_override = mat_leather if _style == "sport_gp" else mat_suit_color
	_torso_pivot.add_child(torso_mesh)

	# Molded Shoulder & Spine Armor Pads
	for side in [-1.0, 1.0]:
		_add_capsule(_torso_pivot, "ShoulderPad_%.0f" % side, 0.066, 0.135, Vector3(side * 0.178, 0.43, -0.01), Vector3(deg_to_rad(85.0), 0.0, 0.0), mat_armor)

	var chest_panel := MeshInstance3D.new()
	chest_panel.mesh = ProceduralPBR.create_vertical_loft_mesh([
		{"y": 0.18, "z": -0.085, "rx": 0.112, "rz": 0.038},
		{"y": 0.40, "z": -0.095, "rx": 0.134, "rz": 0.042},
	], 14)
	chest_panel.material_override = mat_armor
	_torso_pivot.add_child(chest_panel)

	if _style == "sport_gp" or _style == "underbone":
		var hump := MeshInstance3D.new()
		hump.mesh = ProceduralPBR.create_vertical_loft_mesh([
			{"y": 0.22, "z": 0.085, "rx": 0.062, "rz": 0.036},
			{"y": 0.38, "z": 0.105, "rx": 0.074, "rz": 0.052},
			{"y": 0.49, "z": 0.080, "rx": 0.045, "rz": 0.032},
		], 14)
		hump.material_override = mat_armor
		_torso_pivot.add_child(hump)

	# Head & Aggressive Angular Racing Helmet
	_head_pivot = Node3D.new()
	_head_pivot.name = "RiderHead"
	_head_pivot.position = Vector3(0.0, 0.52, -0.03)
	_torso_pivot.add_child(_head_pivot)

	_add_capsule(_head_pivot, "Neck", 0.052, 0.12, Vector3(0.0, 0.02, 0.0), Vector3.ZERO, mat_armor)

	var shell := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.126
	sm.height = 0.262
	sm.radial_segments = 22
	sm.rings = 12
	shell.mesh = sm
	shell.position = Vector3(0.0, 0.13, -0.01)
	shell.scale = Vector3(0.92, 1.0, 1.14)
	shell.material_override = mat_helmet_base
	_head_pivot.add_child(shell)

	# Dual Angular Red Helmet Crown Stripes (matches reference graphic helmet)
	for side in [-1.0, 1.0]:
		var stripe_c := MeshInstance3D.new()
		var scm := BoxMesh.new()
		scm.size = Vector3(0.028, 0.21, 0.21)
		stripe_c.mesh = scm
		stripe_c.position = Vector3(side * 0.044, 0.15, 0.008)
		stripe_c.rotation = Vector3(0.0, side * deg_to_rad(10.0), side * deg_to_rad(-12.0))
		stripe_c.material_override = mat_helmet_stripe
		_head_pivot.add_child(stripe_c)

	# Sculpted Chin Bar + Air Vent
	var chin := MeshInstance3D.new()
	chin.mesh = ProceduralPBR.create_loft_mesh([
		{"z": -0.180, "y": 0.072, "rx": 0.062, "ry": 0.040, "squash_bot": 0.8},
		{"z": -0.07, "y": 0.082, "rx": 0.102, "ry": 0.052, "squash_bot": 0.8},
	], 14)
	chin.material_override = mat_helmet_base
	_head_pivot.add_child(chin)

	if _style == "motocross":
		var peak := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.16, 0.016, 0.14)
		peak.mesh = pbm
		peak.position = Vector3(0.0, 0.22, -0.15)
		peak.rotation.x = deg_to_rad(14.0)
		peak.material_override = mat_helmet_stripe
		_head_pivot.add_child(peak)

		var goggles := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.16, 0.058, 0.06)
		goggles.mesh = gm
		goggles.position = Vector3(0.0, 0.14, -0.13)
		goggles.material_override = mat_visor
		_head_pivot.add_child(goggles)
	else:
		var visor := MeshInstance3D.new()
		var vm := SphereMesh.new()
		vm.radius = 0.120
		vm.height = 0.14
		vm.radial_segments = 16
		vm.rings = 8
		visor.mesh = vm
		visor.position = Vector3(0.0, 0.135, -0.038)
		visor.scale = Vector3(0.93, 0.82, 1.09)
		visor.material_override = mat_visor
		_head_pivot.add_child(visor)

		var spoiler := MeshInstance3D.new()
		var spm := BoxMesh.new()
		spm.size = Vector3(0.135, 0.032, 0.105)
		spoiler.mesh = spm
		spoiler.position = Vector3(0.0, 0.198, 0.120)
		spoiler.rotation.x = deg_to_rad(18.0)
		spoiler.material_override = mat_helmet_stripe
		_head_pivot.add_child(spoiler)

	# Articulated Arms (Leather Sleeve Upper Arm + Forearm + Elbow Slider + Gauntlet Glove)
	var forearm_mat: Material = mat_skin if _style == "scooter" else mat_leather
	_arm_l = _create_limb_segment("UpperArmL", 0.056, 0.29, mat_leather)
	_arm_l.position = Vector3(-0.19, 0.43, -0.02)
	_torso_pivot.add_child(_arm_l)
	_add_capsule(_arm_l, "ElbowSliderL", 0.048, 0.075, Vector3(-0.02, -0.26, 0.02), Vector3.ZERO, mat_armor)
	_forearm_l = _create_limb_segment("ForearmL", 0.045, 0.27, forearm_mat)
	_arm_l.add_child(_forearm_l)
	_forearm_l.position = Vector3(0.0, -0.27, 0.0)
	_add_capsule(_forearm_l, "GloveL", 0.044, 0.10, Vector3(0.0, -0.26, 0.0), Vector3(deg_to_rad(90.0), 0.0, 0.0), mat_armor)

	_arm_r = _create_limb_segment("UpperArmR", 0.056, 0.29, mat_leather)
	_arm_r.position = Vector3(0.19, 0.43, -0.02)
	_torso_pivot.add_child(_arm_r)
	_add_capsule(_arm_r, "ElbowSliderR", 0.048, 0.075, Vector3(0.02, -0.26, 0.02), Vector3.ZERO, mat_armor)
	_forearm_r = _create_limb_segment("ForearmR", 0.045, 0.27, forearm_mat)
	_arm_r.add_child(_forearm_r)
	_forearm_r.position = Vector3(0.0, -0.27, 0.0)
	_add_capsule(_forearm_r, "GloveR", 0.044, 0.10, Vector3(0.0, -0.26, 0.0), Vector3(deg_to_rad(90.0), 0.0, 0.0), mat_armor)

	# Articulated Legs (Thigh + Molded Knee Slider + Shin + Racing Boot w/ Sole Trim)
	_thigh_l = _create_limb_segment("ThighL", 0.072, 0.36, mat_pants)
	_thigh_l.position = Vector3(-0.115, 0.03, -0.02)
	_hips_pivot.add_child(_thigh_l)
	_add_capsule(_thigh_l, "KneeSliderL", 0.060, 0.09, Vector3(-0.025, -0.34, -0.015), Vector3.ZERO, mat_armor)
	_shin_l = _create_limb_segment("ShinL", 0.056, 0.36, mat_pants)
	_shin_l.position = Vector3(0.0, -0.34, 0.0)
	_thigh_l.add_child(_shin_l)
	_add_capsule(_shin_l, "BootL", 0.050, 0.168, Vector3(0.0, -0.34, -0.04), Vector3(deg_to_rad(86.0), 0.0, 0.0), mat_armor)
	_add_capsule(_shin_l, "BootSoleL", 0.044, 0.155, Vector3(0.0, -0.365, -0.04), Vector3(deg_to_rad(86.0), 0.0, 0.0), mat_boot_sole)

	_thigh_r = _create_limb_segment("ThighR", 0.072, 0.36, mat_pants)
	_thigh_r.position = Vector3(0.115, 0.03, -0.02)
	_hips_pivot.add_child(_thigh_r)
	_add_capsule(_thigh_r, "KneeSliderR", 0.060, 0.09, Vector3(0.025, -0.34, -0.015), Vector3.ZERO, mat_armor)
	_shin_r = _create_limb_segment("ShinR", 0.056, 0.36, mat_pants)
	_shin_r.position = Vector3(0.0, -0.34, 0.0)
	_thigh_r.add_child(_shin_r)
	_add_capsule(_shin_r, "BootR", 0.050, 0.168, Vector3(0.0, -0.34, -0.04), Vector3(deg_to_rad(86.0), 0.0, 0.0), mat_armor)
	_add_capsule(_shin_r, "BootSoleR", 0.044, 0.155, Vector3(0.0, -0.365, -0.04), Vector3(deg_to_rad(86.0), 0.0, 0.0), mat_boot_sole)

	update_pose(0.0, 0.0, 0.0, 0.0, 0.016, 0.0, 0.0, true)


func set_head_visible(vis: bool) -> void:
	if _head_pivot:
		_head_pivot.visible = vis
	if _custom_head_mesh:
		_custom_head_mesh.visible = vis


func update_pose(
	speed_kmh: float,
	lean_deg: float,
	steer_rad: float,
	weight_shift: float,
	delta: float,
	throttle_in: float = 0.0,
	brake_in: float = 0.0,
	is_grounded: bool = true
) -> void:
	if _hips_pivot == null or _torso_pivot == null:
		return

	var is_mx: bool = (_style == "motocross")
	var speed_t: float = clampf(speed_kmh / 120.0, 0.0, 1.0)
	var accel_tuck: float = maxf(speed_t, throttle_in * 0.45) * (1.0 - clampf(brake_in * 0.9, 0.0, 0.9))
	var lean_norm: float = clampf(lean_deg / 45.0, -1.0, 1.0)
	var mx_cornering: bool = is_mx and is_grounded and (absf(lean_deg) > 6.5 or absf(steer_rad) > 0.08)
	var mx_stand_target: float = 1.0 if (is_mx and not mx_cornering and (not is_grounded or (speed_kmh > 28.0 and throttle_in > 0.28))) else 0.0

	_smooth_tuck = lerpf(_smooth_tuck, accel_tuck, clampf(delta * 6.5, 0.0, 1.0))
	_smooth_hang = lerpf(_smooth_hang, lean_norm, clampf(delta * 10.0, 0.0, 1.0))
	_smooth_brake = lerpf(_smooth_brake, clampf(brake_in, 0.0, 1.0), clampf(delta * 10.0, 0.0, 1.0))
	_smooth_stand = lerpf(_smooth_stand, mx_stand_target, clampf(delta * 8.0, 0.0, 1.0))

	# Authentic Motocross inside leg extension when leaning or steering into a corner
	var mx_leg_l_target: float = clampf((-lean_deg - 3.0) / 18.0, 0.0, 1.0) if (is_mx and is_grounded) else 0.0
	var mx_leg_r_target: float = clampf((lean_deg - 3.0) / 18.0, 0.0, 1.0) if (is_mx and is_grounded) else 0.0
	_smooth_mx_leg_l = lerpf(_smooth_mx_leg_l, mx_leg_l_target, clampf(delta * 11.0, 0.0, 1.0))
	_smooth_mx_leg_r = lerpf(_smooth_mx_leg_r, mx_leg_r_target, clampf(delta * 11.0, 0.0, 1.0))

	# Ergonomic base tuck angle & cornering weight placement by motorcycle discipline
	var base_pitch_deg: float = -18.0
	var max_tuck_deg: float = -36.0
	var hang_offset_m: float = 0.04
	var torso_roll_sign: float = -0.24
	var torso_yaw_sign: float = -0.16
	if _style == "sport_gp":
		base_pitch_deg = -32.0
		max_tuck_deg = -56.0
		hang_offset_m = 0.13
	elif _style == "underbone":
		base_pitch_deg = -22.0
		max_tuck_deg = -44.0
		hang_offset_m = 0.08
	elif is_mx:
		# Motocross riders sit upright/forward over the tank and weight the outside peg while leaning the bike under them
		base_pitch_deg = -14.0
		max_tuck_deg = -24.0
		hang_offset_m = -0.05
		torso_roll_sign = 0.24
		torso_yaw_sign = -0.08

	var pitch_deg: float = lerpf(base_pitch_deg, max_tuck_deg, _smooth_tuck) + _smooth_brake * 14.0 + weight_shift * 16.0
	var stand_lift: float = _smooth_stand * 0.20
	var mx_forward_shift: float = -0.05 * maxf(_smooth_mx_leg_l, _smooth_mx_leg_r) if is_mx else 0.0
	_hips_pivot.position = _base_seat_pos + Vector3(
		_smooth_hang * hang_offset_m,
		stand_lift,
		mx_forward_shift + _smooth_tuck * 0.04 - _smooth_brake * 0.03
	)
	_torso_pivot.rotation = Vector3(
		deg_to_rad(pitch_deg),
		_smooth_hang * torso_yaw_sign,
		_smooth_hang * torso_roll_sign
	)

	if _head_pivot:
		_head_pivot.rotation = Vector3(
			deg_to_rad(-pitch_deg * 0.68),
			-_smooth_hang * 0.22,
			-_smooth_hang * (0.18 if is_mx else -0.12)
		)

	if is_mx:
		var mx_out_l: Vector3 = Vector3(-0.36, _base_peg_l.y + 0.07, -0.54)
		var mx_out_r: Vector3 = Vector3(0.36, _base_peg_r.y + 0.07, -0.54)
		var target_l: Vector3 = _base_peg_l.lerp(mx_out_l, _smooth_mx_leg_l)
		var target_r: Vector3 = _base_peg_r.lerp(mx_out_r, _smooth_mx_leg_r)
		var splay_l: float = lerpf(-0.05, -0.28, _smooth_mx_leg_l)
		var splay_r: float = lerpf(0.05, 0.28, _smooth_mx_leg_r)
		_aim_leg(_thigh_l, _shin_l, target_l, splay_l, _smooth_mx_leg_l)
		_aim_leg(_thigh_r, _shin_r, target_r, splay_r, _smooth_mx_leg_r)
	else:
		var knee_out_l: float = maxf(0.0, -_smooth_hang) * (0.45 if _style == "sport_gp" else 0.18)
		var knee_out_r: float = maxf(0.0, _smooth_hang) * (0.45 if _style == "sport_gp" else 0.18)
		_aim_leg(_thigh_l, _shin_l, _base_peg_l, -0.09 - knee_out_l, 0.0)
		_aim_leg(_thigh_r, _shin_r, _base_peg_r, 0.09 + knee_out_r, 0.0)

	var rel_l: Vector3 = _base_grip_l - _fork_pivot_pos
	var rel_r: Vector3 = _base_grip_r - _fork_pivot_pos
	var fork_rot := Basis(Vector3.UP, steer_rad)
	var grip_l_now: Vector3 = _fork_pivot_pos + fork_rot * rel_l
	var grip_r_now: Vector3 = _fork_pivot_pos + fork_rot * rel_r

	var elbow_flare: float = 0.26 if is_mx else 0.08
	_aim_arm(_arm_l, _forearm_l, grip_l_now, -elbow_flare)
	_aim_arm(_arm_r, _forearm_r, grip_r_now, elbow_flare)


func _aim_arm(upper: Node3D, lower: Node3D, target_local_to_rig: Vector3, elbow_out_x: float) -> void:
	if upper == null or lower == null:
		return
	var shoulder_pos: Vector3 = _hips_pivot.position + _torso_pivot.position + _torso_pivot.basis * upper.position
	var to_hand: Vector3 = target_local_to_rig - shoulder_pos
	var dist: float = clampf(to_hand.length(), 0.16, 0.54)
	var dir_world: Vector3 = to_hand.normalized()
	var dir_torso: Vector3 = (_torso_pivot.basis.inverse() * dir_world).normalized()

	var bend: float = clampf(acos(clampf(dist / 0.56, -1.0, 1.0)), 0.14, 1.15)
	var up_safe: Vector3 = Vector3.FORWARD if absf(dir_torso.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var look := Basis.looking_at(dir_torso, up_safe)
	upper.basis = look * Basis(Vector3.RIGHT, PI * 0.5 - bend * 0.85) * Basis(Vector3.FORWARD, elbow_out_x * 1.2)
	lower.rotation = Vector3(bend * 1.68, 0.0, 0.0)


func _aim_leg(thigh: Node3D, shin: Node3D, target_peg: Vector3, knee_splay_z: float, straighten_factor: float = 0.0) -> void:
	if thigh == null or shin == null:
		return
	var hip_world: Vector3 = _hips_pivot.position + thigh.position
	var to_peg: Vector3 = target_peg - hip_world
	var max_reach: float = lerpf(0.68, 0.715, clampf(straighten_factor, 0.0, 1.0))
	var min_bend: float = lerpf(0.28, 0.08, clampf(straighten_factor, 0.0, 1.0))
	var dist: float = clampf(to_peg.length(), 0.22, max_reach)
	var dir: Vector3 = to_peg.normalized()
	var bend: float = clampf(acos(clampf(dist / 0.72, -1.0, 1.0)), min_bend, 1.28)
	var up_safe: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var look := Basis.looking_at(dir, up_safe)
	thigh.basis = look * Basis(Vector3.RIGHT, PI * 0.5 + bend * 0.90) * Basis(Vector3.FORWARD, knee_splay_z)
	shin.rotation = Vector3(-bend * 1.76, 0.0, 0.0)


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var sk: Skeleton3D = _find_skeleton(c)
		if sk:
			return sk
	return null


func _create_limb_segment(node_name: String, radius: float, length: float, mat: Material) -> Node3D:
	var piv := Node3D.new()
	piv.name = node_name
	_add_capsule(piv, node_name + "_Mesh", radius, length, Vector3(0.0, -length * 0.5, 0.0), Vector3.ZERO, mat)
	return piv


func _add_capsule(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = maxf(height, radius * 2.0 + 0.01)
	cap.radial_segments = 12
	cap.rings = 4
	mi.mesh = cap
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)


func _mat(col: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	return m
