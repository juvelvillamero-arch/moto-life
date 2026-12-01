extends Node
## Manages the player's garage collection, workshop part inventory, local Phase 2
## MOTO CASH workshop balance, compatibility-checked part installs/removals,
## body-panel stage stripping, paint/livery customization, and saved tuning presets.

signal garage_changed
signal active_bike_changed(bike_id: String)

const SAVE_PATH: String = "user://moto_life_garage.json"

enum BodyStage { FULL = 0, PARTIAL = 1, STRIPPED = 2 }
enum LiveryStyle { SOLID = 0, RACING_STRIPE = 1, TWO_TONE = 2, DRAG_NUMBER = 3 }

var local_mc_balance: int = 150000 # Phase 2+ offline workshop budget (replaced by Firebase wallet in Phase 6)
var active_bike_id: String = "kalye_125"
var owned_bikes: Array[String] = ["kalye_125", "aero_155", "bullets_150", "mx_250", "gp_150"]
var owned_parts: Array[String] = [] # Shared workshop inventory (compatible parts exchange across bikes!)
var bike_configs: Dictionary = {}   # bike_id -> {equipped: Dictionary, primary_hex, accent_hex, rim_hex, livery, saved_presets: Dictionary}


func _ready() -> void:
	_init_defaults()
	load_garage()


func _init_defaults() -> void:
	owned_parts.clear()
	for p_id in PartsCatalog.parts.keys():
		var part: BikePart = PartsCatalog.parts[p_id]
		if part.is_stock and not owned_parts.has(p_id):
			owned_parts.append(p_id)
	# Ensure MX bike & GP bike have their signature stock tires owned by default
	for default_extra in ["tires_dirt_knobby", "tires_semi_slick"]:
		if not owned_parts.has(default_extra):
			owned_parts.append(default_extra)

	bike_configs.clear()
	for bike_id in PartsCatalog.base_bikes.keys():
		bike_configs[bike_id] = _create_default_config(bike_id)


func _create_default_config(bike_id: String) -> Dictionary:
	var base: Dictionary = PartsCatalog.base_bikes[bike_id]
	var equipped: Dictionary = {}
	for slot_val in BikePart.Slot.values():
		var stock_id: String = PartsCatalog.get_stock_part_for_bike(bike_id, slot_val)
		if stock_id != "":
			equipped[str(slot_val)] = stock_id
	if bike_id in ["mx_250", "lahar_450_mx"]:
		equipped[str(int(BikePart.Slot.TIRES))] = "tires_dirt_knobby"
	elif bike_id in ["gp_150", "r3_320", "ninja_250_4", "super_600_gp"]:
		equipped[str(int(BikePart.Slot.TIRES))] = "tires_semi_slick"

	var def_prim: Color = base["default_color"]
	var def_acc: Color = base["default_accent"]
	var def_rim: Color = base["default_rim"]

	return {
		"equipped": equipped,
		"primary_hex": def_prim.to_html(false),
		"accent_hex": def_acc.to_html(false),
		"rim_hex": def_rim.to_html(false),
		"livery": int(LiveryStyle.SOLID),
		"saved_presets": {
			"Stock Street": {
				"equipped": equipped.duplicate(true),
				"primary_hex": def_prim.to_html(false),
				"accent_hex": def_acc.to_html(false),
				"rim_hex": def_rim.to_html(false),
				"livery": int(LiveryStyle.SOLID),
			}
		},
	}


func get_active_config() -> Dictionary:
	if not bike_configs.has(active_bike_id):
		bike_configs[active_bike_id] = _create_default_config(active_bike_id)
	return bike_configs[active_bike_id]


func get_base_spec(bike_id: String = "") -> MotorcycleSpec:
	var target_id: String = bike_id if bike_id != "" else active_bike_id
	var base: Dictionary = PartsCatalog.base_bikes.get(target_id, {})
	if base.is_empty():
		return null
	return base["spec"] as MotorcycleSpec


func set_active_bike(bike_id: String) -> void:
	if not owned_bikes.has(bike_id):
		return
	active_bike_id = bike_id
	save_garage()
	active_bike_changed.emit(bike_id)
	garage_changed.emit()
	if FirebaseClient.has_cloud_session():
		FirebaseClient.update_public_profile(AccountManager.rider_tag, bike_id)


func get_equipped_part_id(slot: BikePart.Slot, bike_id: String = "") -> String:
	var target_id: String = bike_id if bike_id != "" else active_bike_id
	var cfg: Dictionary = bike_configs.get(target_id, {})
	var eq: Dictionary = cfg.get("equipped", {})
	return str(eq.get(str(int(slot)), ""))


func is_part_owned(part_id: String) -> bool:
	return owned_parts.has(part_id)


func is_part_equipped_on_other_bike(part_id: String) -> String:
	for b_id in bike_configs.keys():
		if b_id == active_bike_id:
			continue
		var eq: Dictionary = bike_configs[b_id].get("equipped", {})
		for s_key in eq.keys():
			if eq[s_key] == part_id:
				return b_id
	return ""


func is_bike_owned(bike_id: String) -> bool:
	return owned_bikes.has(bike_id)


func buy_bike(bike_id: String) -> Dictionary:
	var base: Dictionary = PartsCatalog.base_bikes.get(bike_id, {})
	if base.is_empty():
		return {"ok": false, "reason": "Motorcycle model not found in dealership catalog."}
	if is_bike_owned(bike_id):
		return {"ok": false, "reason": "You already own this motorcycle in your garage."}
	var price_mc: int = int(base.get("price_mc", 0))
	var spec: MotorcycleSpec = base["spec"] as MotorcycleSpec
	if local_mc_balance < price_mc:
		return {"ok": false, "reason": "Insufficient MOTO CASH (need %d MC)." % price_mc}

	var bal_before: int = local_mc_balance
	local_mc_balance -= price_mc
	owned_bikes.append(bike_id)
	if not bike_configs.has(bike_id):
		bike_configs[bike_id] = _create_default_config(bike_id)
	active_bike_id = bike_id
	var tx := WalletManager.record_transaction("BIKE_PURCHASE", -price_mc, bal_before, local_mc_balance, "Bought %s" % spec.display_name)
	save_garage()
	active_bike_changed.emit(bike_id)
	garage_changed.emit()
	if FirebaseClient.has_cloud_session() and not tx.is_empty():
		FirebaseClient.commit_wallet_delta(
			str(tx.get("txId", "")),
			"BIKE_PURCHASE",
			-price_mc,
			str(tx.get("description", "")),
			owned_bikes,
			{
				"itemId": bike_id,
				"itemKind": "BIKE",
				"category": MotorcycleSpec.get_category_label(int(spec.category)),
				"displayName": spec.display_name,
				"priceMc": price_mc,
				"acquiredVia": "DEALERSHIP",
			}
		)
		FirebaseClient.update_public_profile(AccountManager.rider_tag, bike_id)
	return {"ok": true, "reason": ""}


func buy_part(part_id: String) -> Dictionary:
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part == null:
		return {"ok": false, "reason": "Part not found."}
	if is_part_owned(part_id):
		return {"ok": false, "reason": "You already own this component in your workshop."}
	if local_mc_balance < part.price_mc:
		return {"ok": false, "reason": "Insufficient MOTO CASH (need %d MC)." % part.price_mc}

	var bal_before: int = local_mc_balance
	local_mc_balance -= part.price_mc
	owned_parts.append(part_id)
	var tx := WalletManager.record_transaction("PART_PURCHASE", -part.price_mc, bal_before, local_mc_balance, "Bought %s" % part.display_name)
	save_garage()
	garage_changed.emit()
	if FirebaseClient.has_cloud_session() and not tx.is_empty():
		FirebaseClient.commit_wallet_delta(
			str(tx.get("txId", "")),
			"PART_PURCHASE",
			-part.price_mc,
			str(tx.get("description", "")),
			[],
			{
				"itemId": part_id,
				"itemKind": "PART",
				"category": BikePart.get_slot_label(part.slot),
				"displayName": part.display_name,
				"priceMc": part.price_mc,
				"acquiredVia": "WORKSHOP",
			}
		)
	return {"ok": true, "reason": ""}


func award_mc(amount: int, reason: String = "Race Payout") -> void:
	if amount <= 0:
		return
	var bal_before: int = local_mc_balance
	local_mc_balance += amount
	var tx := WalletManager.record_transaction("RACE_REWARD", amount, bal_before, local_mc_balance, reason)
	save_garage()
	garage_changed.emit()
	if FirebaseClient.has_cloud_session() and not tx.is_empty():
		FirebaseClient.commit_wallet_delta(str(tx.get("txId", "")), "RACE_REWARD", amount, str(tx.get("description", "")))


func deduct_bet_stake(amount: int, reason: String = "Match Bet Entry") -> Dictionary:
	if amount <= 0:
		return {"ok": true}
	if local_mc_balance < amount:
		return {"ok": false, "reason": "Insufficient MOTO CASH (need %d MC)." % amount}
	var bal_before: int = local_mc_balance
	local_mc_balance -= amount
	var tx := WalletManager.record_transaction("OFFLINE_SYNC", -amount, bal_before, local_mc_balance, reason)
	save_garage()
	garage_changed.emit()
	if FirebaseClient.has_cloud_session() and not tx.is_empty():
		FirebaseClient.commit_wallet_delta(str(tx.get("txId", "")), "OFFLINE_SYNC", -amount, str(tx.get("description", "")))
	return {"ok": true}


func sell_part(part_id: String) -> Dictionary:
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part == null or part.is_stock:
		return {"ok": false, "reason": "Factory stock parts cannot be sold."}
	if not is_part_owned(part_id):
		return {"ok": false, "reason": "Part is not in your workshop inventory."}

	# Unequip from any bike using it first (revert to stock or empty)
	for b_id in bike_configs.keys():
		var eq: Dictionary = bike_configs[b_id]["equipped"]
		var slot_key: String = str(int(part.slot))
		if eq.get(slot_key, "") == part_id:
			var stock_id: String = PartsCatalog.get_stock_part_for_bike(b_id, part.slot)
			if stock_id != "":
				eq[slot_key] = stock_id
			else:
				eq.erase(slot_key)

	owned_parts.erase(part_id)
	var refund: int = int(round(part.price_mc * 0.5))
	var bal_before: int = local_mc_balance
	local_mc_balance += refund
	var tx := WalletManager.record_transaction("PART_SALE", refund, bal_before, local_mc_balance, "Sold %s" % part.display_name)
	save_garage()
	garage_changed.emit()
	if FirebaseClient.has_cloud_session() and not tx.is_empty():
		FirebaseClient.commit_wallet_delta(str(tx.get("txId", "")), "PART_SALE", refund, str(tx.get("description", "")), [], {}, part_id)
	return {"ok": true, "refund": refund}



func equip_part(part_id: String) -> Dictionary:
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part == null:
		return {"ok": false, "reason": "Part not found."}
	if not is_part_owned(part_id):
		return {"ok": false, "reason": "Purchase this part first before installing."}

	var base_spec: MotorcycleSpec = get_base_spec(active_bike_id)
	if base_spec == null:
		return {"ok": false, "reason": "Invalid active motorcycle."}

	var compat: Dictionary = part.check_compatibility(active_bike_id, int(base_spec.category))
	if not compat["ok"]:
		return compat

	# If non-stock part is currently bolted onto another bike, transfer it (exchangeable parts!)
	if not part.is_stock:
		var other_bike: String = is_part_equipped_on_other_bike(part_id)
		if other_bike != "":
			var other_eq: Dictionary = bike_configs[other_bike]["equipped"]
			var stock_other: String = PartsCatalog.get_stock_part_for_bike(other_bike, part.slot)
			if stock_other != "":
				other_eq[str(int(part.slot))] = stock_other
			else:
				other_eq.erase(str(int(part.slot)))

	var cfg: Dictionary = get_active_config()
	cfg["equipped"][str(int(part.slot))] = part_id
	save_garage()
	garage_changed.emit()
	return {"ok": true, "reason": ""}


func remove_part(slot: BikePart.Slot) -> Dictionary:
	var eq_id: String = get_equipped_part_id(slot)
	if eq_id == "":
		return {"ok": false, "reason": "This slot is already removed."}
	var part: BikePart = PartsCatalog.get_part(eq_id)
	if part and not part.removable:
		return {"ok": false, "reason": "%s is a structural component and must be replaced rather than removed." % BikePart.get_slot_label(slot)}

	var cfg: Dictionary = get_active_config()
	cfg["equipped"].erase(str(int(slot)))
	save_garage()
	garage_changed.emit()
	return {"ok": true, "reason": ""}


func apply_body_stage(stage: BodyStage) -> void:
	var cfg: Dictionary = get_active_config()
	var eq: Dictionary = cfg["equipped"]
	match stage:
		BodyStage.FULL:
			for s in [BikePart.Slot.FRONT_COVER, BikePart.Slot.SIDE_FAIRINGS, BikePart.Slot.TAIL_COVER, BikePart.Slot.MIRRORS, BikePart.Slot.LIGHTS]:
				if not eq.has(str(int(s))):
					var stock_id: String = PartsCatalog.get_stock_part_for_bike(active_bike_id, s)
					if stock_id != "":
						eq[str(int(s))] = stock_id
		BodyStage.PARTIAL:
			eq.erase(str(int(BikePart.Slot.SIDE_FAIRINGS)))
			eq.erase(str(int(BikePart.Slot.MIRRORS)))
			for s in [BikePart.Slot.FRONT_COVER, BikePart.Slot.TAIL_COVER, BikePart.Slot.LIGHTS]:
				if not eq.has(str(int(s))):
					var stock_id: String = PartsCatalog.get_stock_part_for_bike(active_bike_id, s)
					if stock_id != "":
						eq[str(int(s))] = stock_id
		BodyStage.STRIPPED:
			for s in [BikePart.Slot.FRONT_COVER, BikePart.Slot.SIDE_FAIRINGS, BikePart.Slot.TAIL_COVER, BikePart.Slot.MIRRORS]:
				eq.erase(str(int(s)))
	save_garage()
	garage_changed.emit()


func set_appearance(primary: Color, accent: Color, rim: Color, livery: LiveryStyle) -> void:
	var cfg: Dictionary = get_active_config()
	cfg["primary_hex"] = primary.to_html(false)
	cfg["accent_hex"] = accent.to_html(false)
	cfg["rim_hex"] = rim.to_html(false)
	cfg["livery"] = int(livery)
	save_garage()
	garage_changed.emit()


func save_build_preset(preset_name: String) -> void:
	var clean_name: String = preset_name.strip_edges()
	if clean_name == "":
		return
	var cfg: Dictionary = get_active_config()
	if not cfg.has("saved_presets"):
		cfg["saved_presets"] = {}
	cfg["saved_presets"][clean_name] = {
		"equipped": cfg["equipped"].duplicate(true),
		"primary_hex": cfg["primary_hex"],
		"accent_hex": cfg["accent_hex"],
		"rim_hex": cfg["rim_hex"],
		"livery": cfg["livery"],
	}
	save_garage()
	garage_changed.emit()


func load_build_preset(preset_name: String) -> void:
	var cfg: Dictionary = get_active_config()
	var presets: Dictionary = cfg.get("saved_presets", {})
	if not presets.has(preset_name):
		return
	var p: Dictionary = presets[preset_name]
	cfg["equipped"] = p["equipped"].duplicate(true)
	cfg["primary_hex"] = p["primary_hex"]
	cfg["accent_hex"] = p["accent_hex"]
	cfg["rim_hex"] = p["rim_hex"]
	cfg["livery"] = p["livery"]
	save_garage()
	garage_changed.emit()


func apply_tuning_mode_preset(mode_name: String) -> void:
	# Applies a discipline-specific build setup (Drag, Motocross, Circuit) using owned parts
	# or installs compatible free/owned upgrades and adjusts body configuration.
	var cfg: Dictionary = get_active_config()
	var base: MotorcycleSpec = get_base_spec()
	if base == null:
		return

	var preferred: Array[String] = []
	match mode_name:
		"Drag":
			apply_body_stage(BodyStage.STRIPPED)
			preferred = [
				"exhaust_full_ti_race", "exhaust_megaphone", "exhaust_titanium_gp", "exhaust_open_pipe",
				"wheels_carbon_bst", "wheels_drag_spoked", "wheels_forged_mags",
				"tires_pro_beadlock_drag", "tires_drag_slick",
				"susp_drag_lowered", "susp_street_lowering",
				"eng_stage3_super", "eng_stroker_200", "eng_ti_valvetrain", "eng_bore_160", "eng_port_polish", "eng_cam_stage1",
				"ecu_standalone_motec", "ecu_drag_launch", "ecu_race_remapped", "ecu_piggyback_pro",
				"intake_ram_air", "intake_tb_38mm", "intake_velocity_stack", "intake_cone_pod",
				"trans_cvt_hyper", "trans_cvt_racing", "trans_cvt_kevlar", "trans_chain_415", "trans_drag_sprocket",
				"brakes_drag_mini_disc", "bars_carbon_gp", "bars_drag_clipon", "seat_flat_drag", "acc_drag_bar", "acc_ti_bolt_kit"
			]
		"Motocross":
			apply_body_stage(BodyStage.PARTIAL)
			preferred = [
				"tires_dirt_knobby", "wheels_enduro_spoked", "susp_mx_long_travel", "susp_pro_reservoir",
				"exhaust_full_ti_race", "exhaust_open_pipe", "side_fairing_mx_shrouds",
				"eng_stage3_super", "eng_stroker_200", "eng_bore_160", "eng_cam_stage1",
				"intake_cone_pod", "ecu_race_remapped", "bars_mx_fatbar", "acc_sliders"
			]
		"Circuit":
			apply_body_stage(BodyStage.FULL)
			preferred = [
				"front_cover_gp_nose", "front_cover_aero",
				"side_fairing_carbon_wings", "side_fairing_street",
				"tail_cover_monoposto", "tail_cover_drag",
				"exhaust_full_ti_race", "exhaust_dual_carbon", "exhaust_titanium_gp", "exhaust_open_pipe",
				"wheels_carbon_bst", "wheels_magnesium_gp", "wheels_forged_mags",
				"tires_gp_pro_slick", "tires_semi_slick", "tires_street_sport",
				"susp_ohlins_gp", "susp_pro_reservoir",
				"brakes_dual_carbon_gp", "brakes_radial_4pot", "brakes_steel_line",
				"eng_stage3_super", "eng_stroker_200", "eng_ti_valvetrain", "eng_bore_160", "eng_port_polish",
				"ecu_standalone_motec", "ecu_race_remapped",
				"intake_ram_air", "intake_tb_38mm", "intake_velocity_stack",
				"trans_cvt_hyper", "trans_cvt_racing", "trans_gp_cassette", "trans_drag_sprocket",
				"bars_carbon_gp", "bars_drag_clipon", "mirrors_stealth_wing", "seat_alcantara_gp", "acc_carbon_winglets", "acc_steering_damper", "acc_sliders"
			]

	var applied_slots: Array[int] = []
	for p_id in preferred:
		if not is_part_owned(p_id):
			continue
		var part: BikePart = PartsCatalog.get_part(p_id)
		if part == null or applied_slots.has(int(part.slot)):
			continue
		var compat: Dictionary = part.check_compatibility(active_bike_id, int(base.category))
		if compat["ok"]:
			cfg["equipped"][str(int(part.slot))] = p_id
			applied_slots.append(int(part.slot))

	save_build_preset("%s Setup" % mode_name)
	save_garage()
	garage_changed.emit()


func build_preview_config_with_part(part_id: String, bike_id: String = "") -> Dictionary:
	var target_id: String = bike_id if bike_id != "" else active_bike_id
	var base_cfg: Dictionary = bike_configs.get(target_id, _create_default_config(target_id))
	var preview_cfg: Dictionary = base_cfg.duplicate(true)
	if not preview_cfg.has("equipped") or typeof(preview_cfg["equipped"]) != TYPE_DICTIONARY:
		preview_cfg["equipped"] = {}
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part != null:
		preview_cfg["equipped"][str(int(part.slot))] = part_id
	return preview_cfg


func build_modified_spec(bike_id: String = "") -> MotorcycleSpec:
	var target_id: String = bike_id if bike_id != "" else active_bike_id
	var cfg: Dictionary = bike_configs.get(target_id, {})
	return build_modified_spec_with_config(target_id, cfg)


func build_modified_spec_with_config(bike_id: String, custom_cfg: Dictionary) -> MotorcycleSpec:
	var target_id: String = bike_id if bike_id != "" else active_bike_id
	var base: MotorcycleSpec = get_base_spec(target_id)
	if base == null:
		return null
	var modified: MotorcycleSpec = base.duplicate() as MotorcycleSpec
	var eq: Dictionary = custom_cfg.get("equipped", {})

	# Weight & drag reduction for removed removable body panels
	var panel_mass_penalties: Dictionary = {
		int(BikePart.Slot.FRONT_COVER): -1.8,
		int(BikePart.Slot.SIDE_FAIRINGS): -2.4,
		int(BikePart.Slot.TAIL_COVER): -1.5,
		int(BikePart.Slot.MIRRORS): -0.6,
		int(BikePart.Slot.LIGHTS): -0.9,
		int(BikePart.Slot.INTAKE): -0.7,
		int(BikePart.Slot.EXHAUST): -3.2,
	}

	for s_val in BikePart.Slot.values():
		var s_key: String = str(int(s_val))
		if not eq.has(s_key):
			if panel_mass_penalties.has(int(s_val)):
				modified.dry_mass_kg += float(panel_mass_penalties[int(s_val)])
				modified.drag_area_cda += 0.008 # Naked frame slight aero turbulence
			continue

		var part: BikePart = PartsCatalog.get_part(str(eq[s_key]))
		if part == null:
			continue
		modified.dry_mass_kg += part.mass_delta_kg
		modified.displacement_cc += part.displacement_delta_cc
		modified.peak_torque_nm += part.torque_delta_nm
		modified.max_rpm += part.max_rpm_delta
		modified.peak_torque_rpm += part.max_rpm_delta * 0.45
		modified.cvt_shift_rpm += part.max_rpm_delta * 0.70
		if part.cvt_min_ratio_delta < -0.01:
			modified.cvt_shift_rpm += 450.0
		modified.cvt_min_ratio = clampf(modified.cvt_min_ratio + part.cvt_min_ratio_delta, 0.62, 1.2)
		modified.final_drive_ratio = maxf(2.2, modified.final_drive_ratio + part.final_drive_delta)
		modified.tire_longitudinal_grip += part.grip_delta
		modified.tire_lateral_grip += part.grip_delta * 0.9
		modified.front_brake_max_torque_nm += part.brake_torque_delta_nm
		modified.rear_brake_max_torque_nm += part.brake_torque_delta_nm * 0.45
		modified.front_spring_stiffness += part.suspension_stiffness_delta
		modified.rear_spring_stiffness += part.suspension_stiffness_delta * 1.15
		modified.drag_area_cda = maxf(0.28, modified.drag_area_cda + part.drag_cda_delta)
		modified.max_lean_angle_deg = clampf(modified.max_lean_angle_deg + part.max_lean_delta_deg, 32.0, 58.0)

	modified.cvt_shift_rpm = minf(modified.cvt_shift_rpm, modified.max_rpm * 0.90)
	modified.dry_mass_kg = maxf(68.0, modified.dry_mass_kg)
	return modified


func get_exhaust_profile_for_config(cfg: Dictionary) -> int:
	var eq: Dictionary = cfg.get("equipped", {})
	var exh_id: String = str(eq.get(str(int(BikePart.Slot.EXHAUST)), ""))
	if exh_id == "":
		return 2 # Open header sound when muffler removed
	var part: BikePart = PartsCatalog.get_part(exh_id)
	if part and part.exhaust_profile >= 0:
		return part.exhaust_profile
	return 0


func get_active_exhaust_profile() -> int:
	return get_exhaust_profile_for_config(get_active_config())


func save_garage() -> void:
	var payload := {
		"local_mc_balance": local_mc_balance,
		"active_bike_id": active_bike_id,
		"owned_bikes": owned_bikes,
		"owned_parts": owned_parts,
		"bike_configs": bike_configs,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func load_garage() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	local_mc_balance = int(data.get("local_mc_balance", local_mc_balance))
	active_bike_id = str(data.get("active_bike_id", active_bike_id))
	if data.has("owned_bikes") and typeof(data["owned_bikes"]) == TYPE_ARRAY:
		var loaded_bikes: Array[String] = []
		for b_item in data["owned_bikes"]:
			var b_str: String = str(b_item)
			if PartsCatalog.base_bikes.has(b_str) and not loaded_bikes.has(b_str):
				loaded_bikes.append(b_str)
		for starter_id in ["kalye_125", "aero_155", "bullets_150", "mx_250", "gp_150"]:
			if not loaded_bikes.has(starter_id):
				loaded_bikes.append(starter_id)
		owned_bikes = loaded_bikes
	if not owned_bikes.has(active_bike_id):
		active_bike_id = "kalye_125"
	if data.has("owned_parts") and typeof(data["owned_parts"]) == TYPE_ARRAY:
		var loaded_parts: Array[String] = []
		for item in data["owned_parts"]:
			loaded_parts.append(str(item))
		for p_id in PartsCatalog.parts.keys():
			if PartsCatalog.parts[p_id].is_stock and not loaded_parts.has(p_id):
				loaded_parts.append(p_id)
		for extra_p in ["tires_dirt_knobby", "tires_semi_slick"]:
			if not loaded_parts.has(extra_p):
				loaded_parts.append(extra_p)
		owned_parts = loaded_parts
	if data.has("bike_configs") and typeof(data["bike_configs"]) == TYPE_ARRAY:
		pass
	if data.has("bike_configs") and typeof(data["bike_configs"]) == TYPE_DICTIONARY:
		for b_id in data["bike_configs"].keys():
			bike_configs[b_id] = data["bike_configs"][b_id]
