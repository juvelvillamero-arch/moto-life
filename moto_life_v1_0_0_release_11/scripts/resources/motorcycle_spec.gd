class_name MotorcycleSpec
extends Resource
## Defines physical, engine, transmission, suspension, and tire specifications
## for any motorcycle category in MOTO LIFE.

enum Category {
	AUTOMATIC_SCOOTER,
	MAXI_SCOOTER,
	UNDERBONE,
	COMMUTER,
	SPORT_SMALL,
	MOTOCROSS,
}

enum TransmissionType {
	CVT_AUTOMATIC,
	MANUAL_CLUTCH,
	SEMI_AUTOMATIC,
}

@export_group("Identity")
@export var id: String = "kalye_125"
@export var display_name: String = "Manila Motors Kalye 125"
@export var category: Category = Category.AUTOMATIC_SCOOTER
@export var displacement_cc: float = 124.8
@export var transmission: TransmissionType = TransmissionType.CVT_AUTOMATIC

@export_group("Chassis & Geometry")
@export var dry_mass_kg: float = 112.0
@export var rider_mass_kg: float = 68.0
@export var wheelbase_m: float = 1.28
@export var front_axle_offset_z: float = -0.64
@export var rear_axle_offset_z: float = 0.64
@export var center_of_mass_offset: Vector3 = Vector3(0.0, -0.14, 0.06)
@export var wheel_radius_front_m: float = 0.255
@export var wheel_radius_rear_m: float = 0.255
@export var drag_area_cda: float = 0.48

@export_group("Engine & Transmission")
@export var idle_rpm: float = 1650.0
@export var max_rpm: float = 8800.0
@export var peak_torque_nm: float = 10.8
@export var peak_torque_rpm: float = 5500.0
@export var cvt_engagement_rpm: float = 2800.0
@export var cvt_shift_rpm: float = 6900.0
@export var cvt_min_ratio: float = 0.82
@export var cvt_max_ratio: float = 2.45
@export var final_drive_ratio: float = 9.45
@export var manual_gear_ratios: PackedFloat32Array = PackedFloat32Array([2.83, 1.87, 1.41, 1.14, 0.96, 0.85])
@export var drivetrain_efficiency: float = 0.86

@export_group("Suspension")
@export var front_rest_length_m: float = 0.34
@export var rear_rest_length_m: float = 0.32
@export var front_spring_stiffness: float = 13500.0
@export var rear_spring_stiffness: float = 15800.0
@export var front_damping_compression: float = 1450.0
@export var front_damping_rebound: float = 1850.0
@export var rear_damping_compression: float = 1600.0
@export var rear_damping_rebound: float = 2100.0

@export_group("Tires & Brakes")
@export var tire_longitudinal_grip: float = 1.18
@export var tire_lateral_grip: float = 1.32
@export var front_brake_max_torque_nm: float = 680.0
@export var rear_brake_max_torque_nm: float = 420.0
@export var abs_equipped: bool = false

@export_group("Handling & Lean")
@export var max_steer_angle_deg: float = 29.0
@export var high_speed_steer_deg: float = 7.5
@export var max_lean_angle_deg: float = 44.0
@export var crash_lean_angle_deg: float = 68.0
@export var lean_response_speed: float = 7.5
@export var wheelie_torque_multiplier: float = 1.15


static func get_category_label(cat: int) -> String:
	match cat:
		Category.AUTOMATIC_SCOOTER: return "Automatic Scooter"
		Category.MAXI_SCOOTER: return "Maxi Scooter"
		Category.UNDERBONE: return "Underbone"
		Category.COMMUTER: return "Commuter"
		Category.SPORT_SMALL: return "Sport"
		Category.MOTOCROSS: return "Motocross"
	return "Motorcycle"


func evaluate_engine_torque(rpm: float) -> float:
	if rpm < idle_rpm * 0.7 or rpm > max_rpm * 1.025:
		return 0.0
	var normalized: float = clampf((rpm - idle_rpm) / maxf(1.0, max_rpm - idle_rpm), 0.0, 1.0)
	var peak_norm: float = clampf((peak_torque_rpm - idle_rpm) / maxf(1.0, max_rpm - idle_rpm), 0.15, 0.85)
	var delta: float = (normalized - peak_norm) / 0.55
	var curve_factor: float = clampf(1.0 - (delta * delta) * 0.42, 0.48, 1.0)
	if rpm > max_rpm * 0.985:
		curve_factor *= clampf(1.0 - (rpm - max_rpm * 0.985) / (max_rpm * 0.04), 0.0, 1.0)
	return peak_torque_nm * curve_factor


func get_total_mass_kg() -> float:
	return dry_mass_kg + rider_mass_kg


func compute_estimated_stats() -> Dictionary:
	var peak_hp: float = 0.0
	var rpm_step: float = 250.0
	var rpm_iter: float = idle_rpm
	while rpm_iter <= max_rpm:
		var t: float = evaluate_engine_torque(rpm_iter)
		var hp: float = (t * rpm_iter) / 7127.0
		if hp > peak_hp:
			peak_hp = hp
		rpm_iter += rpm_step

	# Forward integration (36s at 0.04s) matching MotorcycleController drivetrain, rev limiter, and aero/rolling drag
	var total_m: float = get_total_mass_kg()
	var v: float = 0.0
	var dt: float = 0.04
	var t_60: float = -1.0
	var cvt_r: float = cvt_max_ratio
	var sim_gear: int = 1
	var sim_rpm: float = idle_rpm

	for i in range(900):
		var kmh: float = v * 3.6
		if kmh >= 60.0 and t_60 < 0.0:
			t_60 = float(i) * dt
		var wheel_rpm: float = (v / maxf(0.05, TAU * wheel_radius_rear_m)) * 60.0
		var ratio_now: float = cvt_min_ratio * final_drive_ratio
		var clutch_eng: float = 1.0

		if transmission == TransmissionType.CVT_AUTOMATIC:
			var target_cvt_r: float = cvt_max_ratio
			if sim_rpm > cvt_engagement_rpm:
				var ideal_r: float = cvt_shift_rpm / maxf(1.0, wheel_rpm * final_drive_ratio)
				target_cvt_r = clampf(ideal_r, cvt_min_ratio, cvt_max_ratio)
			cvt_r = lerpf(cvt_r, target_cvt_r, clampf(dt * 6.0, 0.0, 1.0))
			ratio_now = cvt_r * final_drive_ratio
			var target_rpm: float = maxf(cvt_shift_rpm, wheel_rpm * ratio_now)
			sim_rpm = lerpf(sim_rpm, clampf(target_rpm, idle_rpm, max_rpm * 1.02), clampf(dt * 12.0, 0.0, 1.0))
			clutch_eng = clampf((sim_rpm - cvt_engagement_rpm * 0.72) / 700.0, 0.30, 1.0)
		else:
			if manual_gear_ratios.size() > 0:
				if sim_rpm >= max_rpm * 0.945 and sim_gear < manual_gear_ratios.size():
					sim_gear += 1
				var g_idx: int = clampi(sim_gear - 1, 0, manual_gear_ratios.size() - 1)
				ratio_now = manual_gear_ratios[g_idx] * final_drive_ratio
			var target_rpm: float = maxf(idle_rpm, wheel_rpm * ratio_now)
			var launch_blend: float = clampf(1.0 - kmh / 32.0, 0.0, 1.0)
			if launch_blend > 0.0:
				target_rpm = maxf(target_rpm, peak_torque_rpm * 0.88 * launch_blend)
			sim_rpm = lerpf(sim_rpm, clampf(target_rpm, idle_rpm, max_rpm * 1.02), clampf(dt * 16.0, 0.0, 1.0))

		var drive_force: float = (evaluate_engine_torque(sim_rpm) * ratio_now * drivetrain_efficiency * clutch_eng) / maxf(0.1, wheel_radius_rear_m)
		var max_grip: float = total_m * 9.81 * 0.62 * tire_longitudinal_grip
		drive_force = minf(drive_force, max_grip)
		var drag: float = 0.5 * 1.225 * drag_area_cda * v * v
		var roll: float = total_m * 9.81 * 0.015 * clampf(v / 2.0, 0.0, 1.0)
		v = maxf(0.0, v + ((drive_force - drag - roll) / total_m) * dt)

	var top_speed_kmh: float = v * 3.6
	var pwr_to_weight: float = (peak_hp / maxf(1.0, dry_mass_kg)) * 1000.0
	var handling_score: float = clampf((tire_lateral_grip * 38.0) + (max_lean_angle_deg * 0.85) - (dry_mass_kg * 0.14), 10.0, 100.0)
	var braking_score: float = clampf(((front_brake_max_torque_nm + rear_brake_max_torque_nm) / maxf(1.0, total_m)) * 11.5, 10.0, 100.0)

	return {
		"displacement_cc": displacement_cc,
		"horsepower": peak_hp,
		"torque_nm": peak_torque_nm,
		"weight_kg": dry_mass_kg,
		"power_to_weight": pwr_to_weight,
		"top_speed_kmh": top_speed_kmh,
		"zero_to_60_s": t_60,
		"handling": handling_score,
		"braking": braking_score,
	}
