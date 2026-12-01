extends Node
## Persists offline Drag Racing personal best records across all 5 distances
## (201m, 402m, 805m, 1000m, 2000m) and generates calibrated AI drag opponents.

signal records_updated

const RECORDS_PATH: String = "user://moto_life_drag_records.json"
const DISTANCES: Array[int] = [201, 402, 805, 1000, 2000]

var best_by_distance: Dictionary = {} # str(distance_m) -> {et_s, trap_kmh, reaction_s, t0_60, t0_100, bike_name}


func _ready() -> void:
	load_records()


func submit_run(distance_m: int, et_s: float, trap_kmh: float, reaction_s: float, t0_60: float, t0_100: float, bike_name: String) -> bool:
	var key: String = str(distance_m)
	var is_new_best: bool = false
	if not best_by_distance.has(key) or et_s < float(best_by_distance[key]["et_s"]):
		is_new_best = true
		best_by_distance[key] = {
			"et_s": et_s,
			"trap_kmh": trap_kmh,
			"reaction_s": reaction_s,
			"t0_60": t0_60,
			"t0_100": t0_100,
			"bike_name": bike_name,
		}
		save_records()
		records_updated.emit()
		if FirebaseClient.has_cloud_session():
			var src_mode: String = "ONLINE_ROOM" if NetworkManager.is_online_match else "GODOT_SYNC"
			FirebaseClient.submit_leaderboard_entry(
				"DRAG_%d" % distance_m,
				GarageManager.active_bike_id,
				et_s,
				trap_kmh,
				reaction_s,
				src_mode,
				NetworkManager.room_code
			)
	return is_new_best


func get_best(distance_m: int) -> Dictionary:
	return best_by_distance.get(str(distance_m), {})


func build_ai_opponent(difficulty: int, distance_m: int) -> Dictionary:
	var base_reward: int = 1200
	match distance_m:
		201: base_reward = 1400
		402: base_reward = 2200
		805: base_reward = 3200
		1000: base_reward = 4000
		2000: base_reward = 5500

	match difficulty:
		0: # Street Rookie
			var spec0: MotorcycleSpec = (GarageManager.get_base_spec("kalye_125").duplicate()) as MotorcycleSpec
			var cfg0 := {
				"equipped": {
					str(int(BikePart.Slot.FRONT_COVER)): "front_cover_stock",
					str(int(BikePart.Slot.SIDE_FAIRINGS)): "side_fairing_stock",
					str(int(BikePart.Slot.TAIL_COVER)): "tail_cover_stock",
					str(int(BikePart.Slot.EXHAUST)): "exhaust_stock",
					str(int(BikePart.Slot.WHEELS)): "wheels_stock",
					str(int(BikePart.Slot.TIRES)): "tires_stock",
					str(int(BikePart.Slot.SEAT)): "seat_stock",
					str(int(BikePart.Slot.LIGHTS)): "lights_stock",
				},
				"primary_hex": "2563eb",
				"accent_hex": "f8fafc",
				"rim_hex": "cbd5e1",
				"livery": int(GarageManager.LiveryStyle.SOLID),
			}
			return {
				"bike_id": "kalye_125",
				"label": "Street Rookie (Kalye 125)",
				"spec": spec0,
				"config": cfg0,
				"reaction_delay": 0.36,
				"throttle_cap": 0.90,
				"reward_mc": base_reward,
			}

		1: # Sunmori Tuned
			var spec1: MotorcycleSpec = (GarageManager.get_base_spec("aero_155").duplicate()) as MotorcycleSpec
			spec1.displacement_cc += 25.0
			spec1.peak_torque_nm += 3.7
			spec1.max_rpm += 800.0
			spec1.peak_torque_rpm += 360.0
			spec1.cvt_shift_rpm += 560.0
			spec1.dry_mass_kg -= 6.5
			spec1.tire_longitudinal_grip += 0.22
			var cfg1 := {
				"equipped": {
					str(int(BikePart.Slot.FRONT_COVER)): "front_cover_aero",
					str(int(BikePart.Slot.SIDE_FAIRINGS)): "side_fairing_street",
					str(int(BikePart.Slot.TAIL_COVER)): "tail_cover_drag",
					str(int(BikePart.Slot.EXHAUST)): "exhaust_open_pipe",
					str(int(BikePart.Slot.WHEELS)): "wheels_forged_mags",
					str(int(BikePart.Slot.TIRES)): "tires_semi_slick",
					str(int(BikePart.Slot.ENGINE_BLOCK)): "eng_bore_160",
					str(int(BikePart.Slot.INTAKE)): "intake_cone_pod",
					str(int(BikePart.Slot.SEAT)): "seat_flat_drag",
					str(int(BikePart.Slot.LIGHTS)): "lights_projector",
				},
				"primary_hex": "f97316",
				"accent_hex": "111827",
				"rim_hex": "facc15",
				"livery": int(GarageManager.LiveryStyle.RACING_STRIPE),
			}
			return {
				"bike_id": "aero_155",
				"label": "Sunmori Tuned (Aero 180)",
				"spec": spec1,
				"config": cfg1,
				"reaction_delay": 0.20,
				"throttle_cap": 0.96,
				"reward_mc": int(round(base_reward * 1.85)),
			}

		_: # 201M Pro Spec
			var spec2: MotorcycleSpec = (GarageManager.get_base_spec("bullets_150").duplicate()) as MotorcycleSpec
			spec2.displacement_cc += 55.0
			spec2.peak_torque_nm += 8.6
			spec2.max_rpm += 1800.0
			spec2.peak_torque_rpm += 810.0
			spec2.dry_mass_kg -= 14.5
			spec2.drag_area_cda -= 0.055
			spec2.tire_longitudinal_grip += 0.32
			spec2.final_drive_ratio -= 1.35
			var cfg2 := {
				"equipped": {
					str(int(BikePart.Slot.EXHAUST)): "exhaust_megaphone",
					str(int(BikePart.Slot.WHEELS)): "wheels_drag_spoked",
					str(int(BikePart.Slot.TIRES)): "tires_drag_slick",
					str(int(BikePart.Slot.SUSPENSION)): "susp_drag_lowered",
					str(int(BikePart.Slot.ENGINE_BLOCK)): "eng_stroker_200",
					str(int(BikePart.Slot.ECU)): "ecu_race_remapped",
					str(int(BikePart.Slot.INTAKE)): "intake_velocity_stack",
					str(int(BikePart.Slot.TRANSMISSION)): "trans_drag_sprocket",
					str(int(BikePart.Slot.HANDLEBARS)): "bars_drag_clipon",
					str(int(BikePart.Slot.SEAT)): "seat_flat_drag",
					str(int(BikePart.Slot.ACCESSORIES)): "acc_drag_bar",
				},
				"primary_hex": "111827",
				"accent_hex": "dc2626",
				"rim_hex": "e5e7eb",
				"livery": int(GarageManager.LiveryStyle.DRAG_NUMBER),
			}
			return {
				"bike_id": "bullets_150",
				"label": "201M Pro Spec (Bullets 205)",
				"spec": spec2,
				"config": cfg2,
				"reaction_delay": 0.11,
				"throttle_cap": 1.0,
				"reward_mc": int(round(base_reward * 3.0)),
			}


func save_records() -> void:
	var f := FileAccess.open(RECORDS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(best_by_distance, "\t"))
		f.close()


func load_records() -> void:
	if not FileAccess.file_exists(RECORDS_PATH):
		return
	var f := FileAccess.open(RECORDS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		best_by_distance = parsed
