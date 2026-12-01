class_name ModularBikeBuilder
extends Node3D
## Builds a high-detail, mobile-optimized 3D motorcycle from optional external .glb
## slots (guarded by ResourceLoader.exists) OR sculpted PBR procedural modules:
## true radial-profile tires, twin-spar aluminum swingarm, split-Y/laced spokes,
## floating drilled discs, radial calipers, braided hoses, TFT dash, license plate,
## hollowed titanium/carbon exhaust, and articulated RiderRig.

var front_fork_pivot: Node3D
var front_wheel_hub: Node3D
var rear_wheel_hub: Node3D
var front_wheel_mesh: Node3D
var rear_wheel_mesh: Node3D
var taillight_mat: StandardMaterial3D
var rider_rig: RiderRig

var _spec_wheel_r_f: float = 0.28
var _spec_wheel_r_r: float = 0.28
var _front_hub_base_y: float = 0.28
var _rear_hub_base_y: float = 0.28
var _low_spec_lod: bool = false


func build_from_garage(bike_id: String, config: Dictionary, spec: MotorcycleSpec, show_rider: bool = false, low_spec_lod: bool = false) -> void:
	_low_spec_lod = low_spec_lod
	rider_rig = null
	front_fork_pivot = null
	front_wheel_hub = null
	rear_wheel_hub = null
	front_wheel_mesh = null
	rear_wheel_mesh = null
	for child in get_children():
		child.queue_free()

	var eq: Dictionary = config.get("equipped", {})
	var primary_col := Color.html(str(config.get("primary_hex", "dc2424")))
	var accent_col := Color.html(str(config.get("accent_hex", "1c1f26")))
	var rim_col := Color.html(str(config.get("rim_hex", "c0c4cc")))
	var livery_style: int = int(config.get("livery", 0))

	var is_underbone: bool = (spec.category == MotorcycleSpec.Category.UNDERBONE)
	var is_commuter: bool = (spec.category == MotorcycleSpec.Category.COMMUTER)
	var is_motocross: bool = (spec.category == MotorcycleSpec.Category.MOTOCROSS)
	var is_sport_gp: bool = (spec.category == MotorcycleSpec.Category.SPORT_SMALL)
	var is_chain_drive: bool = is_underbone or is_commuter or is_motocross or is_sport_gp
	var is_sport_scoot: bool = (spec.category == MotorcycleSpec.Category.MAXI_SCOOTER)
	var wheel_r_f: float = spec.wheel_radius_front_m
	var wheel_r_r: float = spec.wheel_radius_rear_m
	var front_z: float = spec.front_axle_offset_z
	var rear_z: float = spec.rear_axle_offset_z
	_spec_wheel_r_f = wheel_r_f
	_spec_wheel_r_r = wheel_r_r
	_front_hub_base_y = wheel_r_f
	_rear_hub_base_y = wheel_r_r

	# Automotive Clearcoat, Anodized Alloy & Satin Carbon PBR Materials
	var mat_primary := ProceduralPBR.make_automotive_paint(primary_col, 0.58, 0.14)
	var mat_accent := ProceduralPBR.make_automotive_paint(accent_col, 0.45, 0.18)
	var mat_frame := _std_mat(Color(0.13, 0.14, 0.17), 0.72, 0.34)
	var mat_metal := _std_mat(Color(0.80, 0.82, 0.86), 0.94, 0.16)
	var mat_alloy_swing := _std_mat(Color(0.72, 0.75, 0.80), 0.90, 0.22)
	var mat_chrome := _std_mat(Color(0.92, 0.94, 0.97), 0.98, 0.08)
	var mat_gold := _std_mat(Color(0.92, 0.72, 0.18), 0.94, 0.16)
	var mat_bronze := _std_mat(Color(0.74, 0.52, 0.22), 0.88, 0.22)
	var mat_titanium := _std_mat(Color(0.58, 0.65, 0.80), 0.95, 0.15)
	var mat_rim := ProceduralPBR.make_automotive_paint(rim_col, 0.84, 0.18)
	var mat_matte := _std_mat(Color(0.08, 0.08, 0.10), 0.10, 0.76)
	var mat_bore := _std_mat(Color(0.02, 0.02, 0.025), 0.0, 0.95)
	var mat_seat := ProceduralPBR.make_leather_material(Color(0.09, 0.09, 0.10))
	var mat_red_anodized := _std_mat(Color(0.88, 0.13, 0.13), 0.88, 0.18)
	var mat_carbon := ProceduralPBR.make_carbon_material()
	var mat_plate := _std_mat(Color(0.93, 0.95, 0.97), 0.15, 0.25)

	var mat_visor := StandardMaterial3D.new()
	mat_visor.albedo_color = Color(0.05, 0.07, 0.11, 0.74)
	mat_visor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_visor.metallic = 0.30
	mat_visor.roughness = 0.06
	mat_visor.clearcoat_enabled = true
	mat_visor.clearcoat = 1.0

	var mat_headlight := StandardMaterial3D.new()
	mat_headlight.albedo_color = Color(0.96, 0.98, 1.0)
	mat_headlight.emission_enabled = true
	mat_headlight.emission = Color(0.94, 0.97, 1.0)
	mat_headlight.emission_energy_multiplier = 2.8

	var mat_tft := StandardMaterial3D.new()
	mat_tft.albedo_color = Color(0.08, 0.25, 0.34)
	mat_tft.emission_enabled = true
	mat_tft.emission = Color(0.18, 0.76, 0.98)
	mat_tft.emission_energy_multiplier = 1.25

	var mat_amber := StandardMaterial3D.new()
	mat_amber.albedo_color = Color(0.95, 0.56, 0.08)
	mat_amber.emission_enabled = true
	mat_amber.emission = Color(0.98, 0.55, 0.08)
	mat_amber.emission_energy_multiplier = 0.7

	taillight_mat = StandardMaterial3D.new()
	taillight_mat.albedo_color = Color(0.85, 0.06, 0.06)
	taillight_mat.emission_enabled = true
	taillight_mat.emission = Color(1.0, 0.08, 0.06)
	taillight_mat.emission_energy_multiplier = 1.15

	var model_dir: String = "res://assets/models/motorcycles/%s/" % bike_id
	var direct_glb: String = "res://assets/models/motorcycles/%s.glb" % bike_id
	if _try_attach_full_bike_glb(direct_glb, model_dir + "bike.glb", wheel_r_f, wheel_r_r, front_z, rear_z, mat_primary, mat_accent, mat_rim, is_motocross, is_sport_gp, is_underbone, is_chain_drive, show_rider, primary_col, accent_col):
		return

	var chassis := Node3D.new()
	chassis.name = "ExposedChassis"
	add_child(chassis)

	var has_custom_chassis: bool = _try_attach_glb(chassis, model_dir + "chassis_frame.glb", mat_primary, mat_accent, mat_rim)

	# =========================================================================
	# 1. TUBULAR TRELLIS / TWIN-SPAR FRAME, SWINGARM & SCULPTED FUEL TANK
	# =========================================================================
	if not has_custom_chassis:
		if is_motocross:
			_add_tube(chassis, "MXCradleL", [Vector3(-0.08, 0.72, -0.42), Vector3(-0.10, 0.42, -0.24), Vector3(-0.09, 0.34, 0.12), Vector3(-0.07, 0.62, 0.18)], 0.020, 0.018, mat_metal)
			_add_tube(chassis, "MXCradleR", [Vector3(0.08, 0.72, -0.42), Vector3(0.10, 0.42, -0.24), Vector3(0.09, 0.34, 0.12), Vector3(0.07, 0.62, 0.18)], 0.020, 0.018, mat_metal)
			chassis.add_child(_cyl("MXHeadTube", 0.042, 0.34, Vector3(0.0, 0.78, -0.46), Vector3(deg_to_rad(-27.0), 0.0, 0.0), mat_frame))
			_add_tube(chassis, "MXSubframeL", [Vector3(-0.08, 0.66, 0.14), Vector3(-0.10, 0.76, 0.62)], 0.016, 0.014, mat_metal)
			_add_tube(chassis, "MXSubframeR", [Vector3(0.08, 0.66, 0.14), Vector3(0.10, 0.76, 0.62)], 0.016, 0.014, mat_metal)
			_build_box_swingarm(chassis, 0.36, 0.14, wheel_r_r, rear_z, 0.12, mat_alloy_swing, mat_frame, mat_red_anodized)
			_add_loft(chassis, "MXFuelTank", [
				{"z": -0.34, "y": 0.78, "rx": 0.10, "ry": 0.07, "squash_bot": 0.8},
				{"z": -0.18, "y": 0.81, "rx": 0.13, "ry": 0.09, "squash_bot": 0.8},
				{"z": 0.02, "y": 0.76, "rx": 0.10, "ry": 0.06, "squash_bot": 0.85},
			], mat_primary)
			chassis.add_child(_cyl("MXFuelCap", 0.028, 0.018, Vector3(0.0, 0.90, -0.22), Vector3.ZERO, mat_matte))
		elif is_sport_gp:
			_add_tube(chassis, "GPSparL", [Vector3(-0.08, 0.66, -0.42), Vector3(-0.14, 0.56, -0.10), Vector3(-0.11, 0.42, 0.14)], 0.027, 0.022, mat_alloy_swing)
			_add_tube(chassis, "GPSparR", [Vector3(0.08, 0.66, -0.42), Vector3(0.14, 0.56, -0.10), Vector3(0.11, 0.42, 0.14)], 0.027, 0.022, mat_alloy_swing)
			# Exposed painted trellis lattice struts visible in side engine window
			for side in [-1.0, 1.0]:
				_add_tube(chassis, "GPTrellisTop_%.0f" % side, [Vector3(side * 0.13, 0.56, -0.20), Vector3(side * 0.15, 0.62, 0.08), Vector3(side * 0.12, 0.65, 0.34)], 0.014, 0.012, mat_primary)
				_add_tube(chassis, "GPTrellisDiag_%.0f" % side, [Vector3(side * 0.14, 0.58, -0.14), Vector3(side * 0.13, 0.40, 0.08), Vector3(side * 0.15, 0.62, 0.08)], 0.012, 0.012, mat_primary)
			chassis.add_child(_cyl("GPHeadTube", 0.044, 0.30, Vector3(0.0, 0.68, -0.44), Vector3(deg_to_rad(-24.0), 0.0, 0.0), mat_metal))
			_build_box_swingarm(chassis, 0.36, 0.14, wheel_r_r, rear_z, 0.135, mat_alloy_swing, mat_frame, mat_red_anodized)
			_add_loft(chassis, "GPFuelTank", [
				{"z": -0.36, "y": 0.72, "rx": 0.125, "ry": 0.085, "squash_bot": 0.6},
				{"z": -0.20, "y": 0.785, "rx": 0.184, "ry": 0.132, "squash_bot": 0.6},
				{"z": -0.02, "y": 0.75, "rx": 0.155, "ry": 0.105, "squash_bot": 0.6},
				{"z": 0.10, "y": 0.67, "rx": 0.105, "ry": 0.065, "squash_bot": 0.7},
			], mat_primary)
			chassis.add_child(_box("GPTankPadCenter", Vector3(0.068, 0.012, 0.24), Vector3(0.0, 0.87, -0.10), mat_carbon))
			chassis.add_child(_cyl("GPFuelCapRing", 0.036, 0.012, Vector3(0.0, 0.905, -0.18), Vector3.ZERO, mat_metal))
			chassis.add_child(_cyl("GPFuelCapCenter", 0.024, 0.015, Vector3(0.0, 0.908, -0.18), Vector3.ZERO, mat_matte))
		elif is_underbone:
			_add_tube(chassis, "SpineTubeL", [Vector3(-0.04, 0.64, -0.42), Vector3(-0.07, 0.42, -0.08), Vector3(-0.09, 0.48, 0.24), Vector3(-0.10, 0.62, 0.62)], 0.022, 0.016, mat_frame)
			_add_tube(chassis, "SpineTubeR", [Vector3(0.04, 0.64, -0.42), Vector3(0.07, 0.42, -0.08), Vector3(0.09, 0.48, 0.24), Vector3(0.10, 0.62, 0.62)], 0.022, 0.016, mat_frame)
			chassis.add_child(_cyl("HeadTube", 0.040, 0.30, Vector3(0.0, 0.66, -0.44), Vector3(deg_to_rad(-24.0), 0.0, 0.0), mat_frame))
			_build_box_swingarm(chassis, 0.32, 0.16, wheel_r_r, rear_z, 0.12, mat_alloy_swing, mat_frame, mat_red_anodized)
		elif is_commuter:
			_add_tube(chassis, "CommuterCradleL", [Vector3(-0.06, 0.68, -0.42), Vector3(-0.10, 0.36, -0.22), Vector3(-0.09, 0.32, 0.12), Vector3(-0.09, 0.62, 0.60)], 0.020, 0.016, mat_frame)
			_add_tube(chassis, "CommuterCradleR", [Vector3(0.06, 0.68, -0.42), Vector3(0.10, 0.36, -0.22), Vector3(0.09, 0.32, 0.12), Vector3(0.09, 0.62, 0.60)], 0.020, 0.016, mat_frame)
			chassis.add_child(_cyl("CommuterHeadTube", 0.040, 0.31, Vector3(0.0, 0.70, -0.44), Vector3(deg_to_rad(-24.0), 0.0, 0.0), mat_frame))
			_build_box_swingarm(chassis, 0.33, 0.16, wheel_r_r, rear_z, 0.125, mat_alloy_swing, mat_frame, mat_metal)
			_add_loft(chassis, "CommuterFuelTank", [
				{"z": -0.34, "y": 0.74, "rx": 0.10, "ry": 0.075, "squash_bot": 0.65},
				{"z": -0.18, "y": 0.78, "rx": 0.155, "ry": 0.110, "squash_bot": 0.65},
				{"z": 0.02, "y": 0.71, "rx": 0.105, "ry": 0.065, "squash_bot": 0.75},
			], mat_primary)
			chassis.add_child(_cyl("CommuterFuelCap", 0.028, 0.015, Vector3(0.0, 0.885, -0.18), Vector3.ZERO, mat_chrome))
		else:
			_add_tube(chassis, "ScootFrameL", [Vector3(-0.06, 0.56, -0.38), Vector3(-0.13, 0.23, -0.18), Vector3(-0.13, 0.23, 0.14), Vector3(-0.11, 0.56, 0.62)], 0.020, 0.016, mat_frame)
			_add_tube(chassis, "ScootFrameR", [Vector3(0.06, 0.56, -0.38), Vector3(0.13, 0.23, -0.18), Vector3(0.13, 0.23, 0.14), Vector3(0.11, 0.56, 0.62)], 0.020, 0.016, mat_frame)
			chassis.add_child(_cyl("SteeringNeck", 0.038, 0.36, Vector3(0.0, 0.48, -0.38), Vector3(deg_to_rad(-23.0), 0.0, 0.0), mat_frame))
			chassis.add_child(_box("FloorboardDeck", Vector3(0.32, 0.036, 0.46), Vector3(0.0, 0.23, -0.02), mat_matte))
			for fx in [-0.11, 0.11]:
				chassis.add_child(_box("FloorGrip_%.2f" % fx, Vector3(0.035, 0.008, 0.36), Vector3(fx, 0.25, -0.02), mat_metal))

	if is_chain_drive:
		_add_loft(chassis, "RearHugger", [
			{"z": rear_z - wheel_r_r * 0.72, "y": wheel_r_r + 0.12, "rx": 0.080, "ry": 0.012, "squash_bot": 0.5},
			{"z": rear_z - wheel_r_r * 0.30, "y": wheel_r_r * 2.0 + 0.028, "rx": 0.088, "ry": 0.014, "squash_bot": 0.5},
			{"z": rear_z + 0.03, "y": wheel_r_r * 2.0 + 0.016, "rx": 0.078, "ry": 0.012, "squash_bot": 0.5},
		], mat_carbon)

	# Footpegs, Rearsets & Levers
	var peg_y: float = 0.30 if is_chain_drive else 0.24
	chassis.add_child(_cyl("FootpegBar", 0.012, 0.44, Vector3(0.0, peg_y, 0.12), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_metal))
	chassis.add_child(_cyl("FootpegTipL", 0.016, 0.065, Vector3(-0.23, peg_y, 0.12), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_matte))
	chassis.add_child(_cyl("FootpegTipR", 0.016, 0.065, Vector3(0.23, peg_y, 0.12), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_matte))
	if is_chain_drive:
		chassis.add_child(_box("RearsetHeelL", Vector3(0.010, 0.065, 0.095), Vector3(-0.155, peg_y + 0.04, 0.15), mat_alloy_swing))
		chassis.add_child(_box("RearsetHeelR", Vector3(0.010, 0.065, 0.095), Vector3(0.155, peg_y + 0.04, 0.15), mat_alloy_swing))
		chassis.add_child(_box("RearBrakeLever", Vector3(0.012, 0.016, 0.13), Vector3(0.18, peg_y - 0.01, 0.05), mat_metal))
		chassis.add_child(_box("GearShifterLever", Vector3(0.012, 0.014, 0.12), Vector3(-0.18, peg_y - 0.01, 0.05), mat_metal))

	# =========================================================================
	# 2. ENGINE BLOCK, BRONZE/ANODIZED COVERS, COOLING FINS & RADIATOR
	# =========================================================================
	var eng_style: String = _slot_style(eq, BikePart.Slot.ENGINE_BLOCK, "stock")
	var eng_pos: Vector3 = Vector3(0.0, 0.38 if is_motocross else 0.34, 0.04) if is_chain_drive else Vector3(0.0, 0.28, 0.34)
	var eng_mat: Material = (mat_bronze if is_sport_gp else mat_metal) if eng_style == "stock" else (mat_gold if (eng_style in ["stroker_pro", "stage3_super"]) else (mat_titanium if eng_style == "ti_valvetrain" else mat_red_anodized))

	if not has_custom_chassis:
		chassis.add_child(_cyl("CrankcaseL", 0.095, 0.09, eng_pos + Vector3(-0.068, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_matte))
		chassis.add_child(_cyl("CrankcaseR", 0.095, 0.09, eng_pos + Vector3(0.068, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_frame))
		chassis.add_child(_cyl("ClutchCoverR", 0.074, 0.030, eng_pos + Vector3(0.118, 0.0, 0.02), Vector3(0.0, 0.0, deg_to_rad(90.0)), eng_mat))
		chassis.add_child(_cyl("ClutchWindow", 0.044, 0.034, eng_pos + Vector3(0.120, 0.0, 0.02), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_carbon))
		chassis.add_child(_cyl("StatorCoverL", 0.068, 0.028, eng_pos + Vector3(-0.115, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), eng_mat))
		for b in range(6):
			var ba: float = float(b) * TAU / 6.0
			chassis.add_child(_cyl("CoverBoltR_%d" % b, 0.005, 0.012, eng_pos + Vector3(0.130, sin(ba) * 0.058, 0.02 + cos(ba) * 0.058), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_chrome))

		var cyl_pos: Vector3 = eng_pos + Vector3(0.0, 0.08, -0.13)
		chassis.add_child(_cyl("CylinderBlock", 0.070, 0.165, cyl_pos, Vector3(deg_to_rad(-36.0), 0.0, 0.0), eng_mat))
		for fin in range(4):
			var f_off: Vector3 = Vector3(0.0, 0.04 + float(fin) * 0.026, -0.025 - float(fin) * 0.020)
			chassis.add_child(_box("CoolingFin_%d" % fin, Vector3(0.158, 0.008, 0.145), cyl_pos + f_off, mat_metal))
		chassis.add_child(_box("ValveCover", Vector3(0.14, 0.036, 0.13), cyl_pos + Vector3(0.0, 0.14, -0.10), mat_red_anodized if eng_style != "stock" else mat_frame))

		if eng_style != "stock" or is_sport_gp or is_motocross:
			var rad_pos: Vector3 = eng_pos + Vector3(0.0, 0.18, -0.27)
			chassis.add_child(_box("RadiatorFrame", Vector3(0.25, 0.16, 0.038), rad_pos, mat_matte))
			chassis.add_child(_box("RadiatorCore", Vector3(0.22, 0.135, 0.042), rad_pos, mat_metal))
			_add_tube(chassis, "CoolantHoseR", [rad_pos + Vector3(0.10, -0.04, 0.02), eng_pos + Vector3(0.10, 0.06, -0.05)], 0.011, 0.011, mat_matte)

	# =========================================================================
	# 3. ECU, INTAKE & TRANSMISSION
	# =========================================================================
	var ecu_style: String = _slot_style(eq, BikePart.Slot.ECU, "stock")
	var ecu_mat: Material = mat_matte if ecu_style == "stock" else (mat_gold if ecu_style == "race_gold" else mat_red_anodized)
	chassis.add_child(_box("ECUModule", Vector3(0.07, 0.025, 0.09), Vector3(0.0, 0.56, 0.24), ecu_mat))

	var intake_style: String = _slot_style(eq, BikePart.Slot.INTAKE, "")
	if intake_style == "stock":
		chassis.add_child(_cyl("StockAirbox", 0.072, 0.24, Vector3(-0.14, 0.36, 0.44), Vector3(deg_to_rad(85.0), 0.0, 0.0), mat_matte))
	elif intake_style == "cone_pod":
		chassis.add_child(_cyl("ConePodFilter", 0.048, 0.14, Vector3(-0.13, 0.38, 0.32), Vector3(deg_to_rad(80.0), 0.0, 0.0), mat_red_anodized))
	elif intake_style in ["velocity_stack", "tb_38mm"]:
		chassis.add_child(_cyl("VelocityStack", 0.048, 0.13, Vector3(-0.12, 0.40, 0.28), Vector3(deg_to_rad(72.0), 0.0, 0.0), mat_gold if intake_style == "velocity_stack" else mat_titanium))
	elif intake_style == "ram_air":
		chassis.add_child(_box("RamAirScoop", Vector3(0.11, 0.06, 0.22), Vector3(-0.12, 0.44, 0.22), mat_carbon))

	var trans_style: String = _slot_style(eq, BikePart.Slot.TRANSMISSION, "stock")
	if is_chain_drive:
		var sp_mat: Material = mat_gold if (trans_style in ["gold_sprocket", "drag_415"]) else (mat_titanium if trans_style == "gp_cassette" else mat_metal)
		chassis.add_child(_cyl("RearSprocket", 0.124, 0.012, Vector3(-0.096, wheel_r_r, rear_z), Vector3(0.0, 0.0, deg_to_rad(90.0)), sp_mat))
		chassis.add_child(_cyl("RearSprocketHub", 0.070, 0.016, Vector3(-0.098, wheel_r_r, rear_z), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_frame))
		chassis.add_child(_box("DriveChainTop", Vector3(0.016, 0.020, 0.56), Vector3(-0.096, wheel_r_r + 0.066, 0.34), sp_mat))
		chassis.add_child(_box("DriveChainBot", Vector3(0.016, 0.020, 0.56), Vector3(-0.096, wheel_r_r - 0.056, 0.34), sp_mat))
	else:
		if trans_style in ["cut_cvt", "hyper_cvt"]:
			chassis.add_child(_box("CutCVTCover", Vector3(0.09, 0.13, 0.34), Vector3(-0.14, 0.27, 0.48), mat_carbon))
			chassis.add_child(_cyl("ExposedVariator", 0.075, 0.04, Vector3(-0.18, 0.28, 0.36), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_red_anodized if trans_style == "hyper_cvt" else mat_gold))
		else:
			_add_loft(chassis, "StockCVTCase", [
				{"z": 0.26, "y": 0.28, "rx": 0.055, "ry": 0.08, "squash_bot": 0.9},
				{"z": 0.48, "y": 0.28, "rx": 0.058, "ry": 0.085, "squash_bot": 0.9},
				{"z": 0.68, "y": 0.30, "rx": 0.048, "ry": 0.065, "squash_bot": 0.9},
			], mat_matte)

	# =========================================================================
	# 4. REAR MONOSHOCK / TWIN SHOCKS
	# =========================================================================
	var susp_style: String = _slot_style(eq, BikePart.Slot.SUSPENSION, "stock")
	var fork_mat: Material = mat_gold if (susp_style == "pro_gold" or is_motocross or is_sport_gp) else (mat_titanium if susp_style == "drag_low" else mat_metal)
	var shock_mat: Material = mat_gold if susp_style == "pro_gold" else mat_red_anodized
	var shock_x: float = 0.0 if is_chain_drive else -0.13
	var shock_z: float = 0.36 if is_chain_drive else 0.52
	chassis.add_child(_cyl("RearShockDamper", 0.018, 0.30, Vector3(shock_x, 0.44, shock_z), Vector3(deg_to_rad(24.0), 0.0, 0.0), mat_chrome))
	chassis.add_child(_cyl("RearShockSpring", 0.032, 0.20, Vector3(shock_x, 0.44, shock_z), Vector3(deg_to_rad(24.0), 0.0, 0.0), shock_mat))
	if susp_style == "pro_gold":
		chassis.add_child(_cyl("PiggybackReservoir", 0.021, 0.13, Vector3(shock_x - 0.046, 0.49, shock_z - 0.02), Vector3(deg_to_rad(24.0), 0.0, 0.0), mat_gold))

	# =========================================================================
	# 5. SCULPTED LOFTED BODYWORK, FAIRINGS & LIVERY
	# =========================================================================
	var fc_style: String = _slot_style(eq, BikePart.Slot.FRONT_COVER, "")
	if fc_style != "" and not _try_attach_glb(chassis, model_dir + "body_front.glb", mat_primary, mat_accent, mat_rim):
		var fc_mat: Material = mat_carbon if (fc_style in ["aero_vented", "gp_nose"]) else (mat_plate if fc_style == "drag_mask" else mat_primary)
		if is_sport_gp:
			_add_loft(chassis, "GPFrontNose", [
				{"z": -0.71, "y": 0.635, "rx": 0.045, "ry": 0.038, "squash_bot": 0.72},
				{"z": -0.54, "y": 0.685, "rx": 0.170, "ry": 0.142, "squash_bot": 0.72},
				{"z": -0.35, "y": 0.715, "rx": 0.205, "ry": 0.168, "squash_bot": 0.78},
				{"z": -0.21, "y": 0.680, "rx": 0.182, "ry": 0.135, "squash_bot": 0.80},
			], mat_carbon if (fc_style in ["aero_vented", "gp_nose"]) else mat_accent)
			chassis.add_child(_box("GPRamAirDuct", Vector3(0.088, 0.036, 0.08), Vector3(0.0, 0.642, -0.68), mat_bore))
			_add_loft(chassis, "GPWindscreen", [
				{"z": -0.53, "y": 0.805, "rx": 0.105, "ry": 0.025, "squash_bot": 0.4},
				{"z": -0.38, "y": 0.915, "rx": 0.142, "ry": 0.036, "squash_bot": 0.4},
				{"z": -0.25, "y": 0.945, "rx": 0.148, "ry": 0.022, "squash_bot": 0.4},
			], mat_visor)
			for side in [-1.0, 1.0]:
				var wing := _box("GPAeroWing_%.0f" % side, Vector3(0.120, 0.015, 0.10), Vector3(side * 0.20, 0.65, -0.49), mat_carbon)
				wing.rotation = Vector3(deg_to_rad(-8.0), side * deg_to_rad(-16.0), side * deg_to_rad(-10.0))
				chassis.add_child(wing)
				var eyebrow := _box("GPFairingBrow_%.0f" % side, Vector3(0.12, 0.018, 0.15), Vector3(side * 0.095, 0.705, -0.57), mat_primary)
				eyebrow.rotation = Vector3(deg_to_rad(14.0), side * deg_to_rad(-18.0), side * deg_to_rad(18.0))
				chassis.add_child(eyebrow)
		elif is_motocross:
			_add_loft(chassis, "MXNumberShield", [
				{"z": -0.56, "y": 0.86, "rx": 0.09, "ry": 0.10, "squash_bot": 0.9},
				{"z": -0.48, "y": 0.91, "rx": 0.12, "ry": 0.11, "squash_bot": 0.9},
			], fc_mat)
			_add_loft(chassis, "MXShrouds", [
				{"z": -0.40, "y": 0.74, "rx": 0.18, "ry": 0.11, "squash_bot": 0.8},
				{"z": -0.22, "y": 0.77, "rx": 0.19, "ry": 0.10, "squash_bot": 0.8},
				{"z": -0.08, "y": 0.75, "rx": 0.14, "ry": 0.06, "squash_bot": 0.8},
			], mat_accent if livery_style == GarageManager.LiveryStyle.TWO_TONE else fc_mat)
		else:
			var w_apron: float = 0.13 if is_underbone else (0.21 if is_sport_scoot else 0.18)
			_add_loft(chassis, "FrontSculptedApron", [
				{"z": -0.56, "y": 0.48, "rx": w_apron * 0.52, "ry": 0.12, "squash_bot": 0.85},
				{"z": -0.42, "y": 0.58, "rx": w_apron * 0.95, "ry": 0.21, "squash_bot": 0.90},
				{"z": -0.26, "y": 0.62, "rx": w_apron * 0.88, "ry": 0.18, "squash_bot": 0.90},
			], fc_mat)
		if livery_style == GarageManager.LiveryStyle.RACING_STRIPE or livery_style == GarageManager.LiveryStyle.TWO_TONE:
			_add_loft(chassis, "FrontLiveryAccent", [
				{"z": -0.57, "y": 0.56 if not is_sport_gp else 0.65, "rx": 0.042, "ry": 0.05, "squash_bot": 0.8},
				{"z": -0.34, "y": 0.64 if not is_sport_gp else 0.72, "rx": 0.052, "ry": 0.06, "squash_bot": 0.8},
			], mat_accent)

	var sf_style: String = _slot_style(eq, BikePart.Slot.SIDE_FAIRINGS, "")
	if sf_style != "" and not _try_attach_glb(chassis, model_dir + "body_side.glb", mat_primary, mat_accent, mat_rim):
		var sf_mat: Material = mat_carbon if sf_style == "carbon_wings" else (mat_accent if livery_style == GarageManager.LiveryStyle.TWO_TONE else mat_primary)
		if is_sport_gp:
			# Layered multi-panel superbike gill cowls + lower bellypan (leaves bronze engine clutch/stator window visible!)
			_add_loft(chassis, "GPUpperGillCowl", [
				{"z": -0.42, "y": 0.57, "rx": 0.168, "ry": 0.095, "squash_bot": 0.82},
				{"z": -0.22, "y": 0.55, "rx": 0.175, "ry": 0.090, "squash_bot": 0.82},
				{"z": -0.06, "y": 0.53, "rx": 0.132, "ry": 0.058, "squash_bot": 0.85},
			], mat_carbon)
			_add_loft(chassis, "GPLowerBelly", [
				{"z": -0.46, "y": 0.34, "rx": 0.125, "ry": 0.095, "squash_bot": 0.65},
				{"z": -0.18, "y": 0.28, "rx": 0.145, "ry": 0.088, "squash_bot": 0.65},
				{"z": 0.12, "y": 0.25, "rx": 0.110, "ry": 0.055, "squash_bot": 0.75},
			], sf_mat)
		if sf_style == "carbon_wings":
			for side in [-1.0, 1.0]:
				var side_wing := _box("CarbonSideWing_%.0f" % side, Vector3(0.095, 0.012, 0.085), Vector3(side * 0.185, 0.60, -0.34), mat_carbon)
				side_wing.rotation = Vector3(deg_to_rad(-8.0), side * deg_to_rad(-14.0), side * deg_to_rad(-8.0))
				chassis.add_child(side_wing)
		if not is_motocross:
			var side_rx: float = 0.13 if is_underbone else (0.19 if is_sport_scoot else 0.165)
			var side_ry: float = 0.09 if sf_style == "trimmed" else (0.13 if is_underbone else (0.10 if is_sport_gp else 0.15))
			var sy: float = 0.56 if is_underbone else (0.64 if is_sport_gp else 0.50)
			_add_loft(chassis, "SculptedSideBody", [
				{"z": 0.02, "y": sy - 0.02, "rx": side_rx * 0.78, "ry": side_ry * 0.78, "squash_bot": 0.85},
				{"z": 0.28, "y": sy, "rx": side_rx, "ry": side_ry, "squash_bot": 0.85},
				{"z": 0.56, "y": sy + 0.03, "rx": side_rx * 0.82, "ry": side_ry * 0.72, "squash_bot": 0.85},
				{"z": 0.72, "y": sy + 0.07, "rx": side_rx * 0.45, "ry": side_ry * 0.42, "squash_bot": 0.9},
			], sf_mat)
		else:
			_add_loft(chassis, "MXSidePanels", [
				{"z": 0.12, "y": 0.70, "rx": 0.12, "ry": 0.07, "squash_bot": 0.8},
				{"z": 0.42, "y": 0.73, "rx": 0.13, "ry": 0.08, "squash_bot": 0.8},
				{"z": 0.68, "y": 0.76, "rx": 0.09, "ry": 0.04, "squash_bot": 0.8},
			], sf_mat)

		if livery_style == GarageManager.LiveryStyle.DRAG_NUMBER:
			var plate_mat := ProceduralPBR.make_automotive_paint(Color(0.95, 0.96, 0.98), 0.15, 0.30)
			chassis.add_child(_cyl("NumberPlateL", 0.085, 0.015, Vector3(-0.15, 0.60, 0.38), Vector3(0.0, 0.0, deg_to_rad(90.0)), plate_mat))
			chassis.add_child(_cyl("NumberPlateR", 0.085, 0.015, Vector3(0.15, 0.60, 0.38), Vector3(0.0, 0.0, deg_to_rad(90.0)), plate_mat))

	var tc_style: String = _slot_style(eq, BikePart.Slot.TAIL_COVER, "")
	if tc_style != "" and not _try_attach_glb(chassis, model_dir + "body_tail.glb", mat_primary, mat_accent, mat_rim):
		var tail_end_z: float = 0.68 if tc_style == "drag_cut" else (0.80 if tc_style == "monoposto" else 0.88)
		_add_loft(chassis, "SculptedTailCowl", [
			{"z": 0.42, "y": 0.74 if is_motocross else 0.68, "rx": 0.125, "ry": 0.06, "squash_bot": 0.8},
			{"z": tail_end_z, "y": 0.84 if is_motocross else 0.78, "rx": 0.070, "ry": 0.028, "squash_bot": 0.8},
		], mat_carbon if tc_style == "monoposto" else mat_primary)
		if is_sport_gp or tc_style == "monoposto":
			# Underseat carbon vent fins (visible from rear chase camera!)
			for side in [-1.0, 1.0]:
				var tail_fin := _box("TailAirBlade_%.0f" % side, Vector3(0.016, 0.045, 0.24), Vector3(side * 0.086, 0.75, 0.72), mat_carbon)
				tail_fin.rotation.y = side * deg_to_rad(-12.0)
				chassis.add_child(tail_fin)
		if not (tc_style in ["drag_cut", "monoposto"]) and not is_motocross:
			var under_y: float = 0.65 if is_sport_gp else 0.59
			var bracket := _box("TailTidyBracket", Vector3(0.055, 0.14, 0.016), Vector3(0.0, under_y, 0.86), mat_frame)
			bracket.rotation.x = deg_to_rad(-34.0)
			chassis.add_child(bracket)
			var plate := _box("LicensePlate", Vector3(0.165, 0.095, 0.009), Vector3(0.0, under_y - 0.045, 0.895), mat_plate)
			plate.rotation.x = deg_to_rad(-34.0)
			chassis.add_child(plate)
			var plate_rim := _box("PlateRim", Vector3(0.175, 0.105, 0.005), Vector3(0.0, under_y - 0.045, 0.890), mat_frame)
			plate_rim.rotation.x = deg_to_rad(-34.0)
			chassis.add_child(plate_rim)
			chassis.add_child(_box("BlinkerRearL", Vector3(0.038, 0.014, 0.018), Vector3(-0.10, under_y + 0.03, 0.83), mat_amber))
			chassis.add_child(_box("BlinkerRearR", Vector3(0.038, 0.014, 0.018), Vector3(0.10, under_y + 0.03, 0.83), mat_amber))

	# =========================================================================
	# 6. SCULPTED SEAT
	# =========================================================================
	var seat_style: String = _slot_style(eq, BikePart.Slot.SEAT, "stock")
	var rider_seat_pos: Vector3
	if is_motocross:
		_add_loft(chassis, "MXGripperSeat", [
			{"z": -0.02, "y": 0.82, "rx": 0.095, "ry": 0.04, "squash_bot": 0.6},
			{"z": 0.28, "y": 0.80, "rx": 0.115, "ry": 0.045, "squash_bot": 0.6},
			{"z": 0.56, "y": 0.82, "rx": 0.09, "ry": 0.035, "squash_bot": 0.6},
		], mat_seat)
		rider_seat_pos = Vector3(0.0, 0.84, 0.24)
	elif seat_style == "flat_drag":
		_add_loft(chassis, "FlatDragSeat", [
			{"z": 0.04, "y": 0.67, "rx": 0.105, "ry": 0.032, "squash_bot": 0.6},
			{"z": 0.60, "y": 0.69, "rx": 0.10, "ry": 0.032, "squash_bot": 0.6},
		], mat_seat)
		rider_seat_pos = Vector3(0.0, 0.70, 0.26)
	else:
		_add_loft(chassis, "SculptedSeat", [
			{"z": 0.02, "y": 0.69, "rx": 0.12, "ry": 0.045, "squash_bot": 0.6},
			{"z": 0.26, "y": 0.68, "rx": 0.145, "ry": 0.050, "squash_bot": 0.6},
			{"z": 0.42, "y": 0.74, "rx": 0.13, "ry": 0.055, "squash_bot": 0.6},
			{"z": 0.64, "y": 0.77, "rx": 0.105, "ry": 0.045, "squash_bot": 0.6},
		], mat_seat)
		rider_seat_pos = Vector3(0.0, 0.73, 0.26) if (is_sport_gp or is_underbone) else Vector3(0.0, 0.73, 0.28)

	# =========================================================================
	# 7. LIGHTS (Recessed Bezels, Dual LED Projectors, DRLs & Tail Blade)
	# =========================================================================
	var light_style: String = _slot_style(eq, BikePart.Slot.LIGHTS, "")
	if light_style != "":
		var hz: float = -0.66 if is_sport_gp else -0.52
		var hy: float = 0.655 if is_sport_gp else 0.58
		if light_style == "gp_blank":
			chassis.add_child(_box("HeadlightBlankPlate", Vector3(0.17, 0.12, 0.018), Vector3(0.0, hy, hz), mat_carbon))
		elif light_style in ["projector", "daymaker_led"] or is_sport_gp:
			chassis.add_child(_cyl("HeadlightBezelL", 0.044, 0.048, Vector3(-0.076, hy, hz + 0.012), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_bore))
			chassis.add_child(_cyl("HeadlightBezelR", 0.044, 0.048, Vector3(0.076, hy, hz + 0.012), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_bore))
			chassis.add_child(_cyl("ProjectorL", 0.030, 0.052, Vector3(-0.076, hy, hz + 0.002), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_headlight))
			chassis.add_child(_cyl("ProjectorR", 0.030, 0.052, Vector3(0.076, hy, hz + 0.002), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_headlight))
			var brow_l := _box("DRLBrowL", Vector3(0.115, 0.011, 0.045), Vector3(-0.095, hy + 0.038, hz + 0.045), mat_headlight)
			brow_l.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(22.0), deg_to_rad(-18.0))
			chassis.add_child(brow_l)
			var brow_r := _box("DRLBrowR", Vector3(0.115, 0.011, 0.045), Vector3(0.095, hy + 0.038, hz + 0.045), mat_headlight)
			brow_r.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(-22.0), deg_to_rad(18.0))
			chassis.add_child(brow_r)
		else:
			chassis.add_child(_box("HeadlightHousing", Vector3(0.19, 0.058, 0.05), Vector3(0.0, hy, hz + 0.01), mat_bore))
			chassis.add_child(_cyl("DRLBar", 0.024, 0.16, Vector3(0.0, hy, hz - 0.005), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_headlight))
		var ty: float = 0.78 if is_sport_gp else 0.68
		var tz: float = 0.82 if is_sport_gp else 0.76
		chassis.add_child(_box("TaillightBezel", Vector3(0.165, 0.042, 0.045), Vector3(0.0, ty, tz), mat_bore))
		chassis.add_child(_box("TaillightBlade", Vector3(0.145, 0.024, 0.022), Vector3(0.0, ty, tz + 0.018), taillight_mat))

	# =========================================================================
	# 8. CURVED SWEPT EXHAUST HEADER & ANGULAR SPORT MUFFLER CAN
	# =========================================================================
	var exh_style: String = _slot_style(eq, BikePart.Slot.EXHAUST, "")
	if exh_style != "" and not _try_attach_glb(chassis, model_dir + "exhaust_%s.glb" % exh_style, mat_primary, mat_accent, mat_rim):
		var hdr_mat: Material = mat_titanium if (exh_style in ["titanium_gp", "megaphone", "full_ti_race"]) else mat_metal
		for pipe_off in [0.0, -0.028]:
			var hdr_pts: Array[Vector3] = [
				Vector3(0.04 + pipe_off, eng_pos.y + 0.04, eng_pos.z - 0.16),
				Vector3(0.11 + pipe_off * 0.5, eng_pos.y - 0.10, eng_pos.z - 0.18),
				Vector3(0.14, 0.18, eng_pos.z + 0.08),
				Vector3(0.15, 0.21, 0.36),
				Vector3(0.175, 0.28, 0.48),
			]
			_add_tube(chassis, "SweptExhaustHeader_%.2f" % pipe_off, hdr_pts, 0.018, 0.022, hdr_mat)

		match exh_style:
			"stock":
				_add_loft(chassis, "StockSportCan", [
					{"z": 0.47, "y": 0.28, "rx": 0.026, "ry": 0.028, "squash_bot": 0.85},
					{"z": 0.54, "y": 0.31, "rx": 0.044, "ry": 0.056, "squash_bot": 0.85},
					{"z": 0.79, "y": 0.40, "rx": 0.048, "ry": 0.062, "squash_bot": 0.85},
					{"z": 0.85, "y": 0.425, "rx": 0.036, "ry": 0.046, "squash_bot": 0.85},
				], mat_matte)
				chassis.add_child(_cyl("StockCarbonCap", 0.034, 0.042, Vector3(0.180, 0.432, 0.862), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_carbon))
				chassis.add_child(_cyl("StockBore", 0.022, 0.024, Vector3(0.180, 0.438, 0.878), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_bore))
			"open_pipe", "bass_touring":
				chassis.add_child(_cyl("OpenPipeCan", 0.046, 0.40, Vector3(0.18, 0.35, 0.64), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_carbon if exh_style == "bass_touring" else mat_chrome))
				chassis.add_child(_cyl("OpenPipeClamp", 0.050, 0.032, Vector3(0.18, 0.35, 0.64), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_carbon))
				chassis.add_child(_cyl("OpenPipeTip", 0.032, 0.09, Vector3(0.18, 0.42, 0.83), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_titanium))
				chassis.add_child(_cyl("OpenPipeBore", 0.026, 0.02, Vector3(0.18, 0.435, 0.87), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_bore))
			"megaphone":
				var mega := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.068
				cone.bottom_radius = 0.026
				cone.height = 0.46
				cone.radial_segments = 20
				mega.mesh = cone
				mega.position = Vector3(0.18, 0.36, 0.64)
				mega.rotation = Vector3(deg_to_rad(68.0), 0.0, 0.0)
				mega.material_override = mat_titanium
				chassis.add_child(mega)
				chassis.add_child(_cyl("MegaBore", 0.052, 0.02, Vector3(0.18, 0.445, 0.85), Vector3(deg_to_rad(68.0), 0.0, 0.0), mat_bore))
			"titanium_gp", "full_ti_race":
				chassis.add_child(_cyl("ShortyGPCan", 0.048, 0.32, Vector3(0.18, 0.36, 0.63), Vector3(deg_to_rad(64.0), 0.0, 0.0), mat_titanium))
				chassis.add_child(_cyl("ShortyGPBand", 0.051, 0.030, Vector3(0.18, 0.35, 0.61), Vector3(deg_to_rad(64.0), 0.0, 0.0), mat_gold if exh_style == "full_ti_race" else mat_carbon))
				chassis.add_child(_cyl("ShortyGPEnd", 0.050, 0.06, Vector3(0.18, 0.43, 0.77), Vector3(deg_to_rad(64.0), 0.0, 0.0), mat_carbon))
				chassis.add_child(_cyl("ShortyGPBore", 0.032, 0.02, Vector3(0.18, 0.444, 0.798), Vector3(deg_to_rad(64.0), 0.0, 0.0), mat_bore))
			"dual_carbon":
				for side in [-1.0, 1.0]:
					chassis.add_child(_cyl("DualCarbonCan_%.0f" % side, 0.038, 0.30, Vector3(side * 0.14, 0.64, 0.68), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_carbon))
					chassis.add_child(_cyl("DualCarbonBore_%.0f" % side, 0.026, 0.02, Vector3(side * 0.14, 0.67, 0.83), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_bore))

	# =========================================================================
	# 9. ACCESSORIES
	# =========================================================================
	var acc_style: String = _slot_style(eq, BikePart.Slot.ACCESSORIES, "")
	if acc_style == "sliders":
		chassis.add_child(_cyl("SliderL", 0.026, 0.10, Vector3(-0.22, 0.34, 0.06), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_red_anodized))
		chassis.add_child(_cyl("SliderR", 0.026, 0.10, Vector3(0.22, 0.34, 0.06), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_red_anodized))
	elif acc_style == "drag_bar":
		_add_tube(chassis, "WheelieGrabBar", [Vector3(-0.08, 0.68, 0.62), Vector3(-0.07, 0.72, 0.84), Vector3(0.07, 0.72, 0.84), Vector3(0.08, 0.68, 0.62)], 0.014, 0.014, mat_titanium)
	elif acc_style == "steering_damper":
		chassis.add_child(_cyl("SteeringDamperBody", 0.016, 0.22, Vector3(0.0, 0.78, -0.34), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_gold))
	elif acc_style == "oil_cooler":
		chassis.add_child(_box("OilCoolerCore", Vector3(0.18, 0.09, 0.032), Vector3(0.0, 0.28, -0.32), mat_gold))
	elif acc_style == "carbon_winglets":
		for side in [-1.0, 1.0]:
			var w := _box("DownforceWinglet_%.0f" % side, Vector3(0.13, 0.014, 0.09), Vector3(side * 0.20, 0.63, -0.48), mat_carbon)
			w.rotation = Vector3(deg_to_rad(-10.0), side * deg_to_rad(-18.0), side * deg_to_rad(-10.0))
			chassis.add_child(w)
	elif acc_style == "ti_bolt_kit":
		chassis.add_child(_cyl("TiPivotBoltL", 0.016, 0.02, Vector3(-0.15, 0.36, 0.14), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_titanium))
		chassis.add_child(_cyl("TiPivotBoltR", 0.016, 0.02, Vector3(0.15, 0.36, 0.14), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_titanium))

	# =========================================================================
	# 10. FRONT STEERING FORK, TRIPLE CLAMPS, TFT DASH, LEVERS & BRAKE HOSE
	# =========================================================================
	front_fork_pivot = Node3D.new()
	front_fork_pivot.name = "FrontForkPivot"
	front_fork_pivot.position = Vector3(0.0, 0.76 if is_motocross else 0.58, -0.46 if is_motocross else -0.42)
	add_child(front_fork_pivot)

	var bar_style: String = _slot_style(eq, BikePart.Slot.HANDLEBARS, "stock")
	var bar_y: float = 0.25 if (bar_style in ["clipon", "carbon_gp"] or is_sport_gp) else (0.28 if is_motocross else 0.35)
	var bar_half: float = 0.25 if (bar_style in ["clipon", "carbon_gp"] or is_sport_gp) else (0.40 if (is_motocross or bar_style == "mx_fatbar") else 0.31)

	if not _try_attach_glb(front_fork_pivot, model_dir + "front_fork.glb", mat_primary, mat_accent, mat_rim):
		var fork_raked := Node3D.new()
		var fork_len: float = 0.70 if is_motocross else (0.44 if susp_style == "drag_low" else 0.54)
		fork_raked.rotation.x = deg_to_rad(-27.0 if is_motocross else -23.0)
		front_fork_pivot.add_child(fork_raked)

		fork_raked.add_child(_box("UpperTriple", Vector3(0.22, 0.026, 0.078), Vector3(0.0, 0.08, 0.0), mat_frame))
		fork_raked.add_child(_box("LowerTriple", Vector3(0.22, 0.030, 0.082), Vector3(0.0, -0.06, 0.0), mat_frame))
		fork_raked.add_child(_cyl("StemNut", 0.016, 0.022, Vector3(0.0, 0.10, 0.0), Vector3.ZERO, mat_gold if susp_style == "pro_gold" else mat_chrome))
		fork_raked.add_child(_cyl("ForkUpperL", 0.026 if (susp_style == "pro_gold" or is_motocross or is_sport_gp) else 0.021, fork_len * 0.62, Vector3(-0.085, -0.10, 0.0), Vector3.ZERO, fork_mat))
		fork_raked.add_child(_cyl("ForkUpperR", 0.026 if (susp_style == "pro_gold" or is_motocross or is_sport_gp) else 0.021, fork_len * 0.62, Vector3(0.085, -0.10, 0.0), Vector3.ZERO, fork_mat))
		fork_raked.add_child(_cyl("ForkSliderL", 0.018, fork_len * 0.56, Vector3(-0.085, -0.34, 0.0), Vector3.ZERO, mat_chrome))
		fork_raked.add_child(_cyl("ForkSliderR", 0.018, fork_len * 0.56, Vector3(0.085, -0.34, 0.0), Vector3.ZERO, mat_chrome))
		fork_raked.add_child(_box("ForkAxleLugL", Vector3(0.036, 0.055, 0.048), Vector3(-0.085, -fork_len * 0.62 - 0.14, 0.0), mat_frame))
		fork_raked.add_child(_box("ForkAxleLugR", Vector3(0.036, 0.055, 0.048), Vector3(0.085, -fork_len * 0.62 - 0.14, 0.0), mat_frame))

		if fc_style != "":
			if is_motocross:
				_add_loft(fork_raked, "MXHighFender", [
					{"z": -0.34, "y": -0.04, "rx": 0.055, "ry": 0.015, "squash_bot": 0.4},
					{"z": -0.16, "y": -0.02, "rx": 0.075, "ry": 0.020, "squash_bot": 0.4},
					{"z": 0.02, "y": -0.04, "rx": 0.075, "ry": 0.018, "squash_bot": 0.4},
				], mat_primary)
			else:
				_add_loft(fork_raked, "SculptedFrontFender", [
					{"z": -0.22, "y": -0.27, "rx": 0.055, "ry": 0.018, "squash_bot": 0.4},
					{"z": -0.04, "y": -0.22, "rx": 0.078, "ry": 0.022, "squash_bot": 0.4},
					{"z": 0.12, "y": -0.26, "rx": 0.072, "ry": 0.018, "squash_bot": 0.4},
				], mat_primary)

		var bar_mat: Material = mat_carbon if bar_style == "carbon_gp" else (mat_metal if bar_style == "stock" else mat_gold)
		_add_tube(front_fork_pivot, "SweptHandlebar", [
			Vector3(-bar_half, bar_y - 0.03, 0.09),
			Vector3(-bar_half * 0.45, bar_y, 0.03),
			Vector3(0.0, bar_y, 0.02),
			Vector3(bar_half * 0.45, bar_y, 0.03),
			Vector3(bar_half, bar_y - 0.03, 0.09),
		], 0.014, 0.014, bar_mat)

		front_fork_pivot.add_child(_cyl("GripL", 0.019, 0.11, Vector3(-bar_half * 0.85, bar_y - 0.022, 0.075), Vector3(0.0, deg_to_rad(-16.0), deg_to_rad(90.0)), mat_matte))
		front_fork_pivot.add_child(_cyl("GripR", 0.019, 0.11, Vector3(bar_half * 0.85, bar_y - 0.022, 0.075), Vector3(0.0, deg_to_rad(16.0), deg_to_rad(90.0)), mat_matte))
		front_fork_pivot.add_child(_cyl("BarEndL", 0.017, 0.024, Vector3(-bar_half - 0.008, bar_y - 0.031, 0.092), Vector3(0.0, deg_to_rad(-16.0), deg_to_rad(90.0)), mat_red_anodized))
		front_fork_pivot.add_child(_cyl("BarEndR", 0.017, 0.024, Vector3(bar_half + 0.008, bar_y - 0.031, 0.092), Vector3(0.0, deg_to_rad(16.0), deg_to_rad(90.0)), mat_red_anodized))

		var lever_l := _box("ClutchLever", Vector3(0.115, 0.010, 0.018), Vector3(-bar_half * 0.76, bar_y - 0.018, 0.022), mat_chrome)
		lever_l.rotation.y = deg_to_rad(-12.0)
		front_fork_pivot.add_child(lever_l)
		var lever_r := _box("FrontBrakeLever", Vector3(0.115, 0.010, 0.018), Vector3(bar_half * 0.76, bar_y - 0.018, 0.022), mat_chrome)
		lever_r.rotation.y = deg_to_rad(12.0)
		front_fork_pivot.add_child(lever_r)
		front_fork_pivot.add_child(_cyl("BrakeFluidCup", 0.016, 0.030, Vector3(bar_half * 0.56, bar_y + 0.024, 0.025), Vector3.ZERO, mat_metal))
		_add_tube(front_fork_pivot, "BraidedBrakeHose", [
			Vector3(bar_half * 0.54, bar_y - 0.01, 0.01),
			Vector3(0.095, 0.05, -0.07),
			Vector3(0.088, -0.18, -0.15),
			Vector3(0.072, -0.34, -0.22),
		], 0.0055, 0.0055, mat_titanium)

		var dash_bezel := _box("TFTDashBezel", Vector3(0.125, 0.068, 0.022), Vector3(0.0, bar_y + 0.045, -0.045), mat_matte)
		dash_bezel.rotation.x = deg_to_rad(-34.0)
		front_fork_pivot.add_child(dash_bezel)
		var dash_screen := _box("TFTDashScreen", Vector3(0.106, 0.050, 0.008), Vector3(0.0, bar_y + 0.045, -0.035), mat_tft)
		dash_screen.rotation.x = deg_to_rad(-34.0)
		front_fork_pivot.add_child(dash_screen)

		if not is_chain_drive and fc_style != "" and bar_style == "stock":
			_add_loft(front_fork_pivot, "HandlebarCowl", [
				{"z": -0.05, "y": bar_y - 0.01, "rx": 0.12, "ry": 0.055, "squash_bot": 0.8},
				{"z": 0.06, "y": bar_y, "rx": 0.14, "ry": 0.048, "squash_bot": 0.8},
			], mat_matte)

		var mir_style: String = _slot_style(eq, BikePart.Slot.MIRRORS, "")
		if mir_style in ["stock", "stealth_wing"]:
			if is_sport_gp or mir_style == "stealth_wing":
				for side in [-1.0, 1.0]:
					_add_tube(chassis, "FairingMirrorStalk_%.0f" % side, [Vector3(side * 0.14, 0.81, -0.44), Vector3(side * 0.25, 0.90, -0.40)], 0.008, 0.006, mat_frame)
					var mh := _box("FairingMirrorHead_%.0f" % side, Vector3(0.115, 0.058 if mir_style != "stealth_wing" else 0.024, 0.032), Vector3(side * 0.26, 0.91, -0.39), mat_carbon if mir_style == "stealth_wing" else mat_matte)
					mh.rotation = Vector3(0.0, side * deg_to_rad(-18.0), side * deg_to_rad(10.0))
					chassis.add_child(mh)
			else:
				_add_tube(front_fork_pivot, "MirrorStemL", [Vector3(-0.16, bar_y, 0.04), Vector3(-0.26, bar_y + 0.10, 0.02)], 0.006, 0.006, mat_frame)
				_add_tube(front_fork_pivot, "MirrorStemR", [Vector3(0.16, bar_y, 0.04), Vector3(0.26, bar_y + 0.10, 0.02)], 0.006, 0.006, mat_frame)
				front_fork_pivot.add_child(_box("MirrorHeadL", Vector3(0.11, 0.065, 0.02), Vector3(-0.27, bar_y + 0.11, 0.02), mat_carbon))
				front_fork_pivot.add_child(_box("MirrorHeadR", Vector3(0.11, 0.065, 0.02), Vector3(0.27, bar_y + 0.11, 0.02), mat_carbon))
		elif mir_style == "bar_end":
			front_fork_pivot.add_child(_cyl("BarEndMirrorL", 0.036, 0.02, Vector3(-bar_half - 0.01, bar_y + 0.02, 0.09), Vector3(deg_to_rad(90.0), 0.0, 0.0), mat_carbon))
			front_fork_pivot.add_child(_cyl("BarEndMirrorR", 0.036, 0.02, Vector3(bar_half + 0.01, bar_y + 0.02, 0.09), Vector3(deg_to_rad(90.0), 0.0, 0.0), mat_carbon))

	# =========================================================================
	# 11. REAL PROFILED RADIAL WHEELS, Y-SPOKES, DUAL FLOATING BRAKE ROTORS
	# =========================================================================
	var wheel_style: String = _slot_style(eq, BikePart.Slot.WHEELS, "stock")
	var tire_style: String = _slot_style(eq, BikePart.Slot.TIRES, "stock")
	var brake_style: String = _slot_style(eq, BikePart.Slot.BRAKES, "stock")

	var f_width: float = 0.072 if (wheel_style == "drag_spoked" or tire_style == "drag_slick") else (0.116 if is_sport_gp else 0.10)
	var r_width: float = 0.082 if (wheel_style == "drag_spoked" or tire_style == "drag_slick") else (0.172 if (is_sport_gp or tire_style == "semi_slick") else 0.132)
	var is_dual_front_disc: bool = is_sport_gp or (brake_style in ["radial_4pot", "dual_carbon_gp"])

	front_wheel_hub = Node3D.new()
	front_wheel_hub.name = "FrontWheelHub"
	front_wheel_hub.position = Vector3(0.0, wheel_r_f, front_z)
	add_child(front_wheel_hub)
	var eff_rim_mat: Material = mat_carbon if wheel_style == "carbon_bst" else (mat_gold if wheel_style in ["magnesium_gp", "enduro_spoked"] else mat_rim)
	front_wheel_mesh = _create_wheel("FrontWheel", wheel_r_f, f_width, wheel_style, tire_style, brake_style, eff_rim_mat, mat_chrome, mat_gold, mat_primary, mat_bore, model_dir + "wheel_front.glb", mat_accent, is_dual_front_disc)
	front_wheel_hub.add_child(front_wheel_mesh)
	var f_disc_r: float = wheel_r_f * (0.60 if is_dual_front_disc else 0.46)
	var cal_mat: Material = mat_gold if brake_style in ["radial_4pot", "dual_carbon_gp"] else mat_red_anodized
	front_wheel_hub.add_child(_box("FrontCaliperR", Vector3(0.036, 0.064, 0.048), Vector3(f_width * 0.52, f_disc_r * 0.22, f_disc_r * 0.72), cal_mat))
	if is_dual_front_disc:
		front_wheel_hub.add_child(_box("FrontCaliperL", Vector3(0.036, 0.064, 0.048), Vector3(-f_width * 0.52, f_disc_r * 0.22, f_disc_r * 0.72), cal_mat))

	rear_wheel_hub = Node3D.new()
	rear_wheel_hub.name = "RearWheelHub"
	rear_wheel_hub.position = Vector3(0.0, wheel_r_r, rear_z)
	add_child(rear_wheel_hub)
	rear_wheel_mesh = _create_wheel("RearWheel", wheel_r_r, r_width, wheel_style, tire_style, brake_style, eff_rim_mat, mat_chrome, mat_gold, mat_primary, mat_bore, model_dir + "wheel_rear.glb", mat_accent, false)
	rear_wheel_hub.add_child(rear_wheel_mesh)
	rear_wheel_hub.add_child(_box("RearCaliper", Vector3(0.036, 0.054, 0.044), Vector3(r_width * 0.52, wheel_r_r * 0.36, -wheel_r_r * 0.15), mat_red_anodized))

	# =========================================================================
	# 12. ARTICULATED 3D RIDER RIG (WHEN RIDING/RACING)
	# =========================================================================
	if show_rider:
		rider_rig = RiderRig.new()
		rider_rig.name = "RiderRig"
		add_child(rider_rig)
		var r_style: String = "motocross" if is_motocross else ("sport_gp" if is_sport_gp else ("underbone" if is_underbone else "scooter"))
		var rider_grip: Vector3 = front_fork_pivot.position + Vector3(bar_half * 0.85, bar_y - 0.022, 0.075)
		var rider_peg: Vector3 = Vector3(0.22, 0.30, 0.12) if is_chain_drive else Vector3(0.18, 0.26, -0.04)
		rider_rig.build_rider(r_style, primary_col, accent_col, rider_seat_pos, rider_peg, rider_grip, front_fork_pivot.position)

	_apply_bike_lod_pass(self)


func _build_box_swingarm(parent: Node3D, pivot_y: float, pivot_z: float, axle_y: float, axle_z: float, half_w: float, mat_alloy: Material, mat_frame: Material, mat_adjuster: Material) -> void:
	var arm_len: float = Vector2(axle_z - pivot_z, axle_y - pivot_y).length()
	var mid_z: float = (pivot_z + axle_z) * 0.5
	var mid_y: float = (pivot_y + axle_y) * 0.5
	var pitch: float = atan2(axle_y - pivot_y, axle_z - pivot_z)
	for side in [-1.0, 1.0]:
		var arm := _box("BoxSwingarm_%.0f" % side, Vector3(0.034, 0.068, arm_len), Vector3(side * (half_w * 0.92), mid_y, mid_z), mat_alloy)
		arm.rotation.x = -pitch
		parent.add_child(arm)
	# Cross-brace bridge behind tire clearance
	parent.add_child(_box("SwingarmBridge", Vector3(half_w * 1.84, 0.056, 0.065), Vector3(0.0, lerpf(pivot_y, axle_y, 0.25), lerpf(pivot_z, axle_z, 0.25)), mat_alloy))
	# Red anodized axle adjuster blocks + rear paddock spools
	for side in [-1.0, 1.0]:
		parent.add_child(_box("AxleBlock_%.0f" % side, Vector3(0.024, 0.048, 0.062), Vector3(side * (half_w * 0.96), axle_y, axle_z), mat_adjuster))
		parent.add_child(_cyl("PaddockSpool_%.0f" % side, 0.011, 0.022, Vector3(side * (half_w * 1.08), axle_y - 0.032, axle_z - 0.04), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_frame))


func _try_attach_full_bike_glb(
	direct_path: String,
	subfolder_path: String,
	wheel_r_f: float,
	wheel_r_r: float,
	front_z: float,
	rear_z: float,
	mat_primary: Material,
	mat_accent: Material,
	mat_rim: Material,
	is_motocross: bool,
	is_sport_gp: bool,
	is_underbone: bool,
	is_chain_drive: bool,
	show_rider: bool,
	primary_col: Color,
	accent_col: Color
) -> bool:
	var target_path: String = ""
	for cand in [direct_path, subfolder_path, "res://assets/models/motorcycles/default_bike.glb"]:
		if ResourceLoader.exists(cand):
			target_path = cand
			break
	if target_path == "":
		return false
	var packed: Resource = ResourceLoader.load(target_path)
	if not (packed is PackedScene):
		return false
	var inst := (packed as PackedScene).instantiate() as Node3D
	if inst == null:
		return false
	var model_root := Node3D.new()
	model_root.name = "ImportedBikeRoot"
	add_child(model_root)
	model_root.add_child(inst)
	_recolor_imported_materials(inst, mat_primary, mat_accent, mat_rim)

	var all_meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(inst, all_meshes)
	if all_meshes.is_empty():
		return false

	# Compute robust bike AABB: ignore obvious huge backdrop/floor outliers (>4.5m) ONLY if normal bike meshes exist
	var has_meter_mesh: bool = false
	for mi in all_meshes:
		var ab_raw: AABB = _mesh_aabb_in_self(mi)
		var max_d: float = maxf(ab_raw.size.x, maxf(ab_raw.size.y, ab_raw.size.z))
		if max_d >= 0.25 and max_d <= 3.5:
			has_meter_mesh = true
			break

	var meshes: Array[MeshInstance3D] = []
	for mi in all_meshes:
		var ab_raw: AABB = _mesh_aabb_in_self(mi)
		var max_d: float = maxf(ab_raw.size.x, maxf(ab_raw.size.y, ab_raw.size.z))
		if has_meter_mesh and max_d > 4.2:
			continue
		meshes.append(mi)
	if meshes.is_empty():
		meshes = all_meshes

	# 1. Align bike length along Z axis if exported sideways along X (rotate clean wrapper, never inst directly)
	var total_aabb: AABB = _compute_meshes_aabb(meshes)
	if total_aabb.size.x > total_aabb.size.z * 1.20:
		model_root.rotation.y += PI * 0.5
		total_aabb = _compute_meshes_aabb(meshes)

	# 2. Only rescale if exported in cm/mm (>4.5m) or miniature (<0.6m); preserve realistic 1:1 meter models
	var target_len: float = maxf(1.88, (absf(front_z) + absf(rear_z)) + wheel_r_f + wheel_r_r)
	if total_aabb.size.z > 0.001 and (total_aabb.size.z < 0.60 or total_aabb.size.z > 4.5):
		var scale_factor: float = target_len / total_aabb.size.z
		model_root.scale *= scale_factor
		total_aabb = _compute_meshes_aabb(meshes)

	# 3. Auto-detect forward direction (-Z in Godot vs +Z in glTF/Sketchfab) and flip 180 if backwards
	var flipped_180: bool = _should_flip_glb_180(meshes, total_aabb)
	if flipped_180:
		model_root.rotation.y += PI
		total_aabb = _compute_meshes_aabb(meshes)

	# 4. Center laterally (X=0), ground tires at Y=0, and center wheelbase around Z
	var desired_mid_z: float = (front_z + rear_z) * 0.5
	var center_now: Vector3 = total_aabb.get_center()
	model_root.position += Vector3(-center_now.x, -total_aabb.position.y, desired_mid_z - center_now.z)
	total_aabb = _compute_meshes_aabb(meshes)

	# 5. Safely split any merged front+rear wheel mesh that spans both ends with NO vertices in the middle
	var bike_height: float = maxf(0.5, total_aabb.size.y)
	var split_any: bool = false
	for mi in meshes.duplicate():
		if mi.skin != null:
			continue
		var ab: AABB = _mesh_aabb_in_self(mi)
		var lname: String = mi.name.to_lower()
		if ab.size.z > total_aabb.size.z * 0.52 and ab.position.y < bike_height * 0.25 and ab.size.y < bike_height * 0.72 and ab.size.x < 0.60:
			if not (lname.contains("frame") or lname.contains("body") or lname.contains("fairing") or lname.contains("exhaust") or lname.contains("chassis")):
				if _mesh_has_empty_middle_z(mi, desired_mid_z, 0.12):
					_split_mesh_by_z(mi, desired_mid_z)
					split_any = true
	if split_any:
		meshes.clear()
		_collect_mesh_instances(inst, meshes)

	# 6. Locate Front & Rear Wheel meshes by name + 3D circular geometry near the ground
	var front_seed_aabb: AABB
	var rear_seed_aabb: AABB
	var has_front_seed: bool = false
	var has_rear_seed: bool = false
	var front_best_score: float = -1.0
	var rear_best_score: float = -1.0

	for mi in meshes:
		if mi.skin != null:
			continue
		var ab: AABB = _mesh_aabb_in_self(mi)
		var c: Vector3 = ab.get_center()
		var lname: String = mi.name.to_lower()
		if lname.contains("caliper") or lname.contains("fender") or lname.contains("hugger") or lname.contains("fork") or lname.contains("swing") or lname.contains("body") or lname.contains("fairing") or lname.contains("exhaust"):
			continue
		var aspect: float = ab.size.y / maxf(0.01, ab.size.z)
		var is_circular_wheel: bool = (
			ab.position.y < bike_height * 0.25
			and ab.size.y >= bike_height * 0.24
			and ab.size.y <= bike_height * 0.78
			and aspect >= 0.65 and aspect <= 1.50
			and ab.size.x < 0.58
			and absf(c.x) < 0.26
		)
		var pname: String = mi.get_parent().name.to_lower() if mi.get_parent() else ""
		var tag: String = lname + " " + pname
		var is_named_wheel: bool = (tag.contains("wheel") or tag.contains("tire") or tag.contains("tyre") or tag.contains("rim"))
		if not is_circular_wheel and not (is_named_wheel and ab.size.y < bike_height * 0.76 and ab.size.z < total_aabb.size.z * 0.52):
			continue
		var score: float = ab.size.y + (0.4 if (tag.contains("tire") or tag.contains("tyre") or tag.contains("wheel")) else 0.0)
		if c.z < desired_mid_z - 0.14 and score > front_best_score:
			front_best_score = score
			front_seed_aabb = ab
			has_front_seed = true
		elif c.z > desired_mid_z + 0.14 and score > rear_best_score:
			rear_best_score = score
			rear_seed_aabb = ab
			has_rear_seed = true

	var front_axle: Vector3 = front_seed_aabb.get_center() if has_front_seed else Vector3(0.0, wheel_r_f, front_z)
	var rear_axle: Vector3 = rear_seed_aabb.get_center() if has_rear_seed else Vector3(0.0, wheel_r_r, rear_z)
	front_axle.x = 0.0
	rear_axle.x = 0.0
	var front_r: float = maxf(0.22, front_seed_aabb.size.y * 0.5) if has_front_seed else wheel_r_f
	var rear_r: float = maxf(0.22, rear_seed_aabb.size.y * 0.5) if has_rear_seed else wheel_r_r

	var front_wheel_parts: Array[MeshInstance3D] = []
	var rear_wheel_parts: Array[MeshInstance3D] = []
	var fork_parts: Array[MeshInstance3D] = []

	if has_front_seed or has_rear_seed:
		for mi in meshes:
			if mi.skin != null:
				continue
			var ab: AABB = _mesh_aabb_in_self(mi)
			var c: Vector3 = ab.get_center()
			var lname: String = mi.name.to_lower()
			var pname: String = mi.get_parent().name.to_lower() if mi.get_parent() else ""
			var tag: String = lname + " " + pname
			var skip_wheel: bool = lname.contains("caliper") or lname.contains("fender") or lname.contains("hugger") or lname.contains("fork") or lname.contains("swing") or lname.contains("body") or lname.contains("fairing") or lname.contains("exhaust") or lname.contains("chain")

			if not skip_wheel:
				var dist_f: float = Vector2(c.y - front_axle.y, c.z - front_axle.z).length()
				var dist_r: float = Vector2(c.y - rear_axle.y, c.z - rear_axle.z).length()
				if has_front_seed and dist_f < front_r * 0.52 and ab.size.y <= front_r * 2.30 and ab.size.z <= front_r * 2.30 and absf(c.x) < 0.28:
					front_wheel_parts.append(mi)
					continue
				if has_rear_seed and dist_r < rear_r * 0.52 and ab.size.y <= rear_r * 2.30 and ab.size.z <= rear_r * 2.30 and absf(c.x) < 0.30:
					rear_wheel_parts.append(mi)
					continue

			if (tag.contains("fork") or tag.contains("handle") or tag.contains("clipon") or tag.contains("steer") or tag.contains("triple") or tag.contains("front_fender")) and c.z < desired_mid_z + 0.05 and ab.size.z < 0.85 and ab.size.y < bike_height * 0.85:
				fork_parts.append(mi)

	print("[ModularBikeBuilder] GLB=%s meshes=%d size=%s pos=%s flipped=%s fw=%d rw=%d" % [target_path, meshes.size(), total_aabb.size, model_root.position, flipped_180, front_wheel_parts.size(), rear_wheel_parts.size()])
	if front_wheel_parts.is_empty() or rear_wheel_parts.is_empty():
		var sample_count: int = mini(14, meshes.size())
		for si in range(sample_count):
			var smi: MeshInstance3D = meshes[si]
			var sab: AABB = _mesh_aabb_in_self(smi)
			print("  mesh[%d] '%s' (parent '%s') pos=%s size=%s skin=%s" % [si, smi.name, smi.get_parent().name if smi.get_parent() else "", sab.get_center(), sab.size, str(smi.skin != null)])

	# 6. Build Y-up / -Z-forward wheel hubs & steering fork pivot right at the true axles
	front_fork_pivot = Node3D.new()
	front_fork_pivot.name = "ImportedFrontForkPivot"
	front_fork_pivot.position = Vector3(0.0, front_axle.y, front_axle.z)
	add_child(front_fork_pivot)
	for fp in fork_parts:
		_reparent_preserving_self_transform(fp, front_fork_pivot)

	_front_hub_base_y = front_axle.y
	_rear_hub_base_y = rear_axle.y

	front_wheel_hub = Node3D.new()
	front_wheel_hub.name = "ImportedFrontWheelHub"
	front_wheel_hub.position = front_axle
	add_child(front_wheel_hub)
	front_wheel_mesh = Node3D.new()
	front_wheel_mesh.name = "ImportedFrontWheelSpin"
	front_wheel_hub.add_child(front_wheel_mesh)
	for fw in front_wheel_parts:
		_reparent_preserving_self_transform(fw, front_wheel_mesh)

	rear_wheel_hub = Node3D.new()
	rear_wheel_hub.name = "ImportedRearWheelHub"
	rear_wheel_hub.position = rear_axle
	add_child(rear_wheel_hub)
	rear_wheel_mesh = Node3D.new()
	rear_wheel_mesh.name = "ImportedRearWheelSpin"
	rear_wheel_hub.add_child(rear_wheel_mesh)
	for rw in rear_wheel_parts:
		_reparent_preserving_self_transform(rw, rear_wheel_mesh)

	if show_rider:
		rider_rig = RiderRig.new()
		rider_rig.name = "RiderRig"
		add_child(rider_rig)
		var r_style: String = "motocross" if is_motocross else ("sport_gp" if is_sport_gp else ("underbone" if is_underbone else "scooter"))
		var seat_y: float = clampf(bike_height * 0.64, 0.68, 0.86)
		var seat_p: Vector3 = Vector3(0.0, seat_y, 0.24)
		var grip_p: Vector3 = Vector3(0.24, clampf(bike_height * 0.74, 0.78, 0.96), -0.34)
		var peg_p: Vector3 = Vector3(0.22, 0.30, 0.12) if is_chain_drive else Vector3(0.18, 0.26, -0.04)
		rider_rig.build_rider(r_style, primary_col, accent_col, seat_p, peg_p, grip_p, front_fork_pivot.position)
	_apply_bike_lod_pass(self)
	return true


func _collect_mesh_instances(root: Node, out: Array[MeshInstance3D]) -> void:
	for c in root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null:
				out.append(mi)
		_collect_mesh_instances(c, out)


func _get_transform_relative_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _mesh_aabb_in_self(mi: MeshInstance3D) -> AABB:
	var rel_xf: Transform3D = _get_transform_relative_to(mi, self)
	return rel_xf * mi.get_aabb()


func _compute_meshes_aabb(meshes: Array[MeshInstance3D]) -> AABB:
	var has_any: bool = false
	var combined := AABB()
	for mi in meshes:
		var ab: AABB = _mesh_aabb_in_self(mi)
		if not has_any:
			combined = ab
			has_any = true
		else:
			combined = combined.merge(ab)
	return combined


func _should_flip_glb_180(meshes: Array[MeshInstance3D], total_aabb: AABB) -> bool:
	var mid_z: float = total_aabb.get_center().z
	var min_y: float = total_aabb.position.y
	var height: float = maxf(0.2, total_aabb.size.y)

	# Signal 1: Explicit front vs rear node naming
	var name_score: float = 0.0
	var name_hits: int = 0
	for mi in meshes:
		var lname: String = mi.name.to_lower()
		var pname: String = mi.get_parent().name.to_lower() if mi.get_parent() else ""
		var tag: String = lname + " " + pname
		var cz: float = _mesh_aabb_in_self(mi).get_center().z - mid_z
		if tag.contains("front") or tag.contains("headlight") or tag.contains("headlamp") or tag.contains("windshield") or tag.contains("windscreen") or tag.contains("fork") or tag.contains("handle") or tag.contains("mirror") or tag.contains("steer"):
			name_score += cz
			name_hits += 1
		elif tag.contains("rear") or tag.contains("tail") or tag.contains("exhaust") or tag.contains("muffler") or tag.contains("swing") or tag.contains("sprocket") or tag.contains("license") or tag.contains("plate"):
			name_score -= cz
			name_hits += 1
	if name_hits > 0 and absf(name_score) > 0.15:
		return name_score > 0.0

	# Signal 2: Geometry - top 20% vertices (windscreen, mirrors, handlebars) sit on the front half
	var top_cutoff: float = min_y + height * 0.78
	var top_z_sum: float = 0.0
	var top_count: int = 0
	for mi in meshes:
		var rel_xf: Transform3D = _get_transform_relative_to(mi, self)
		var mi_ab: AABB = rel_xf * mi.get_aabb()
		if mi_ab.end.y < top_cutoff:
			continue
		var faces: PackedVector3Array = mi.mesh.get_faces()
		var step: int = maxi(1, int(faces.size() / 600))
		for i in range(0, faces.size(), step):
			var v: Vector3 = rel_xf * faces[i]
			if v.y >= top_cutoff:
				top_z_sum += (v.z - mid_z)
				top_count += 1
	if top_count > 0 and absf(top_z_sum / float(top_count)) > 0.03:
		return (top_z_sum / float(top_count)) > 0.0

	# Default glTF / Sketchfab convention is +Z forward (opposite Godot -Z)
	return true


func _reparent_preserving_self_transform(mi: MeshInstance3D, new_parent: Node3D) -> void:
	var rel_xf: Transform3D = _get_transform_relative_to(mi, self)
	var parent_xf: Transform3D = _get_transform_relative_to(new_parent, self)
	var old_p: Node = mi.get_parent()
	if old_p:
		old_p.remove_child(mi)
	new_parent.add_child(mi)
	mi.transform = parent_xf.affine_inverse() * rel_xf


func _mesh_has_empty_middle_z(mi: MeshInstance3D, mid_z: float, half_gap: float) -> bool:
	if mi.mesh == null:
		return false
	var rel_xf: Transform3D = _get_transform_relative_to(mi, self)
	var faces: PackedVector3Array = mi.mesh.get_faces()
	if faces.is_empty():
		return false
	var step: int = maxi(1, int(faces.size() / 2400))
	for i in range(0, faces.size(), step):
		var v: Vector3 = rel_xf * faces[i]
		if absf(v.z - mid_z) < half_gap:
			return false
	return true


func _split_mesh_by_z(mi: MeshInstance3D, split_z: float) -> void:
	var mesh: Mesh = mi.mesh
	if not (mesh is ArrayMesh):
		return
	var rel_xf: Transform3D = _get_transform_relative_to(mi, self)
	var front_mesh := ArrayMesh.new()
	var rear_mesh := ArrayMesh.new()
	var front_has: bool = false
	var rear_has: bool = false

	for s in range(mesh.get_surface_count()):
		var mdt := MeshDataTool.new()
		if mdt.create_from_surface(mesh as ArrayMesh, s) != OK:
			continue
		var st_f := SurfaceTool.new()
		var st_r := SurfaceTool.new()
		st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		var f_cnt: int = 0
		var r_cnt: int = 0
		for f in range(mdt.get_face_count()):
			var i0: int = mdt.get_face_vertex(f, 0)
			var i1: int = mdt.get_face_vertex(f, 1)
			var i2: int = mdt.get_face_vertex(f, 2)
			var v0: Vector3 = mdt.get_vertex(i0)
			var v1: Vector3 = mdt.get_vertex(i1)
			var v2: Vector3 = mdt.get_vertex(i2)
			var cz: float = (rel_xf * ((v0 + v1 + v2) / 3.0)).z
			var target_st: SurfaceTool = st_f if cz < split_z else st_r
			if cz < split_z:
				f_cnt += 1
			else:
				r_cnt += 1
			for vi in [i0, i1, i2]:
				target_st.set_normal(mdt.get_vertex_normal(vi))
				target_st.set_uv(mdt.get_vertex_uv(vi))
				target_st.add_vertex(mdt.get_vertex(vi))
		var mat: Material = mi.get_active_material(s)
		if f_cnt > 0:
			var arr_f: Array = st_f.commit_to_arrays()
			front_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr_f)
			if mat:
				front_mesh.surface_set_material(front_mesh.get_surface_count() - 1, mat)
			front_has = true
		if r_cnt > 0:
			var arr_r: Array = st_r.commit_to_arrays()
			rear_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr_r)
			if mat:
				rear_mesh.surface_set_material(rear_mesh.get_surface_count() - 1, mat)
			rear_has = true

	if front_has and rear_has:
		var parent: Node = mi.get_parent()
		if parent:
			var f_mi := MeshInstance3D.new()
			f_mi.name = mi.name + "_FrontSplit"
			f_mi.transform = mi.transform
			f_mi.mesh = front_mesh
			f_mi.material_override = mi.material_override
			parent.add_child(f_mi)
			var r_mi := MeshInstance3D.new()
			r_mi.name = mi.name + "_RearSplit"
			r_mi.transform = mi.transform
			r_mi.mesh = rear_mesh
			r_mi.material_override = mi.material_override
			parent.add_child(r_mi)
			parent.remove_child(mi)
			mi.queue_free()


func _try_attach_glb(parent: Node3D, path: String, mat_primary: Material, mat_accent: Material, mat_rim: Material) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var packed: Resource = ResourceLoader.load(path)
	if packed is PackedScene:
		var inst: Node = (packed as PackedScene).instantiate()
		parent.add_child(inst)
		_recolor_imported_materials(inst, mat_primary, mat_accent, mat_rim)
		return true
	return false


func _recolor_imported_materials(node: Node, mat_primary: Material, mat_accent: Material, mat_rim: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var has_tex: bool = false
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var smat: Material = mi.get_active_material(s)
				if smat is BaseMaterial3D and (smat as BaseMaterial3D).albedo_texture != null:
					has_tex = true
					break
		if not has_tex:
			var lname: String = mi.name.to_lower()
			if lname.contains("paint") or lname.contains("fairing") or lname.contains("tank") or lname.contains("body"):
				mi.material_override = mat_primary
			elif lname.contains("accent") or lname.contains("stripe") or lname.contains("decals"):
				mi.material_override = mat_accent
			elif lname.contains("rim"):
				mi.material_override = mat_rim
	for c in node.get_children():
		_recolor_imported_materials(c, mat_primary, mat_accent, mat_rim)


func set_brake_light(braking: bool) -> void:
	if taillight_mat:
		taillight_mat.emission_energy_multiplier = 4.2 if braking else 1.15


func set_rider_head_visible(vis: bool) -> void:
	if rider_rig:
		rider_rig.set_head_visible(vis)


func update_rider(speed_kmh: float, lean_deg: float, steer_rad: float, weight_shift: float, delta: float, throttle_in: float = 0.0, brake_in: float = 0.0, is_grounded: bool = true) -> void:
	if rider_rig:
		rider_rig.update_pose(speed_kmh, lean_deg, steer_rad, weight_shift, delta, throttle_in, brake_in, is_grounded)


func update_visuals(steer_rad: float, front_spin_delta: float, rear_spin_delta: float, front_y_offset: float, rear_y_offset: float) -> void:
	if front_fork_pivot:
		front_fork_pivot.rotation.y = steer_rad
	if front_wheel_hub:
		front_wheel_hub.rotation.y = steer_rad
		front_wheel_hub.position.y = _front_hub_base_y + (front_y_offset - _spec_wheel_r_f)
	if rear_wheel_hub:
		rear_wheel_hub.position.y = _rear_hub_base_y + (rear_y_offset - _spec_wheel_r_r)
	if front_wheel_mesh:
		front_wheel_mesh.rotate_x(-front_spin_delta)
	if rear_wheel_mesh:
		rear_wheel_mesh.rotate_x(-rear_spin_delta)


func _create_wheel(
	node_name: String,
	radius: float,
	width: float,
	wheel_style: String,
	tire_style: String,
	brake_style: String,
	mat_rim: Material,
	mat_metal: Material,
	mat_gold: Material,
	mat_pinstripe: Material,
	mat_dark: Material,
	glb_path: String = "",
	mat_accent: Material = null,
	dual_disc: bool = false
) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = node_name

	if glb_path != "" and _try_attach_glb(wheel, glb_path, mat_pinstripe, mat_accent if mat_accent else mat_pinstripe, mat_rim):
		return wheel

	var is_slick: bool = (tire_style == "semi_slick" or tire_style == "drag_slick")
	var mat_tire := ProceduralPBR.make_tire_material(tire_style == "knobby", is_slick)

	# True sculpted radial motorcycle tire profile (no TorusMesh squash distortion!)
	var rim_r: float = radius * 0.66
	var tire_mi := MeshInstance3D.new()
	tire_mi.name = "RadialTire"
	var tire_rings: int = 20 if _low_spec_lod else 36
	var tire_segs: int = 10 if _low_spec_lod else 16
	tire_mi.mesh = ProceduralPBR.create_tire_mesh(radius, rim_r * 0.96, width, tire_rings, tire_segs)
	tire_mi.material_override = mat_tire
	wheel.add_child(tire_mi)

	if tire_style == "knobby":
		for k in range(16):
			var ang: float = float(k) * (TAU / 16.0)
			var lug := _box("Lug_%d" % k, Vector3(width * 0.88, 0.022, 0.026), Vector3(0.0, sin(ang) * (radius - 0.003), cos(ang) * (radius - 0.003)), mat_tire)
			lug.rotation.x = -ang
			wheel.add_child(lug)

	# Metallic Rim Barrel + Body-Color Pinstripe Accent + Machined Hub + Axle Nut
	var rim_lip := MeshInstance3D.new()
	var rlm := TorusMesh.new()
	rlm.outer_radius = rim_r * 1.02
	rlm.inner_radius = rim_r * 0.86
	rlm.rings = 18 if _low_spec_lod else 28
	rlm.ring_segments = 8 if _low_spec_lod else 12
	rim_lip.mesh = rlm
	rim_lip.rotation = Vector3(0.0, 0.0, deg_to_rad(90.0))
	rim_lip.material_override = mat_rim
	wheel.add_child(rim_lip)

	var pinstripe := MeshInstance3D.new()
	var ptm := TorusMesh.new()
	ptm.outer_radius = rim_r * 0.99
	ptm.inner_radius = rim_r * 0.93
	ptm.rings = 18 if _low_spec_lod else 28
	ptm.ring_segments = 6 if _low_spec_lod else 8
	pinstripe.mesh = ptm
	pinstripe.rotation = Vector3(0.0, 0.0, deg_to_rad(90.0))
	pinstripe.scale = Vector3(1.0, 1.35, 1.0)
	pinstripe.material_override = mat_pinstripe
	wheel.add_child(pinstripe)

	wheel.add_child(_cyl("WheelHub", rim_r * 0.28, width * 1.06, Vector3.ZERO, Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_metal))
	wheel.add_child(_cyl("AxleCapL", rim_r * 0.14, width * 1.16, Vector3.ZERO, Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_gold))

	if wheel_style in ["drag_spoked", "enduro_spoked"]:
		var wire_count: int = 10 if _low_spec_lod else 16
		for s in range(wire_count):
			var ang: float = float(s) * (TAU / float(wire_count))
			var flange_x: float = 0.018 if (s % 2 == 0) else -0.018
			var sp := _cyl("WireSpoke_%d" % s, 0.0038, rim_r * 0.92, Vector3(flange_x * 0.5, sin(ang) * rim_r * 0.48, cos(ang) * rim_r * 0.48), Vector3(-ang + PI * 0.5, 0.0, flange_x * 2.2), mat_metal)
			wheel.add_child(sp)
	else:
		var spoke_pairs: int = 6 if wheel_style in ["forged_mags", "magnesium_gp"] else 5
		for s in range(spoke_pairs):
			var base_ang: float = float(s) * (TAU / float(spoke_pairs))
			for arm in [-0.14, 0.14]:
				var ang: float = base_ang + arm
				var sp := _cyl("YSpoke_%d_%.2f" % [s, arm], 0.0095, rim_r * 0.90, Vector3(0.0, sin(ang) * rim_r * 0.48, cos(ang) * rim_r * 0.48), Vector3(-ang + PI * 0.5, 0.0, 0.0), mat_rim)
				wheel.add_child(sp)

	# Single or Dual Two-Piece Floating Drilled Brake Rotors
	var disc_r: float = radius * (0.60 if (dual_disc or brake_style in ["radial_4pot", "dual_carbon_gp"]) else (0.36 if brake_style == "drag_mini_disc" else 0.46))
	var disc_sides: Array[float] = [width * 0.54, -width * 0.54]
	if not dual_disc:
		disc_sides = [width * 0.52]
	for d_idx in range(disc_sides.size()):
		var disc_x: float = disc_sides[d_idx]
		wheel.add_child(_cyl("BrakeDiscOuter_%d" % d_idx, disc_r, 0.008, Vector3(disc_x, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_metal))
		wheel.add_child(_cyl("BrakeCarrier_%d" % d_idx, disc_r * 0.62, 0.010, Vector3(disc_x, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_gold if (dual_disc or brake_style in ["radial_4pot", "dual_carbon_gp"]) else mat_dark))
		if not _low_spec_lod:
			for h in range(10):
				var ha: float = float(h) * (TAU / 10.0)
				wheel.add_child(_cyl("DiscVent_%d_%d" % [d_idx, h], 0.007, 0.010, Vector3(disc_x, sin(ha) * disc_r * 0.80, cos(ha) * disc_r * 0.80), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_dark))

	return wheel


func _apply_bike_lod_pass(root: Node) -> void:
	var lod_scale: float = GameSettings.get_lod_distance_scale()
	for child in root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			var n: String = mi.name
			var is_micro: bool = (
				n.begins_with("CoverBolt")
				or n.begins_with("DiscVent")
				or n.begins_with("PaddockSpool")
				or n.begins_with("Blinker")
				or n.begins_with("BarEnd")
				or n.begins_with("Lug_")
				or n == "BrakeFluidCup"
				or n == "StemNut"
				or n == "ClutchWindow"
				or n == "RearCaliper"
				or n.begins_with("FrontCaliper")
			)
			if is_micro:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 28.0 * lod_scale
				mi.visibility_range_end_margin = 4.0
			elif _low_spec_lod:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 420.0 * lod_scale
				mi.visibility_range_end_margin = 20.0
		_apply_bike_lod_pass(child)


func _add_loft(parent: Node3D, node_name: String, stations: Array[Dictionary], mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = ProceduralPBR.create_loft_mesh(stations, 24)
	mi.material_override = mat
	parent.add_child(mi)


func _add_tube(parent: Node3D, node_name: String, pts: Array[Vector3], r_start: float, r_end: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = ProceduralPBR.create_tube_mesh(pts, r_start, r_end, 14)
	mi.material_override = mat
	parent.add_child(mi)


func _slot_style(eq: Dictionary, slot: BikePart.Slot, fallback: String) -> String:
	var key: String = str(int(slot))
	if not eq.has(key):
		return fallback
	var p: BikePart = PartsCatalog.get_part(str(eq[key]))
	if p:
		return p.mesh_style
	return fallback


func _std_mat(col: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	return m


func _box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = mat
	return mi


func _cyl(node_name: String, radius: float, height: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 20
	mi.mesh = cyl
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	return mi
