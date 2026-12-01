extends Node
## Central catalog of motorcycles and modular 3D upgrade/cosmetic parts
## with compatibility rules, MOTO CASH pricing, and physics effects.

var bike_order: Array[String] = [
	"kalye_125",
	"beat_110",
	"kubo_125",
	"barako_175",
	"aero_155",
	"bullets_150",
	"kalye_200_nk",
	"nmax_155_gt",
	"adv_160",
	"sniper_155",
	"raider_150",
	"mx_250",
	"gp_150",
	"xmax_300",
	"lahar_450_mx",
	"r3_320",
	"ninja_250_4",
	"super_600_gp",
]
var base_bikes: Dictionary = {} # bike_id -> {spec: MotorcycleSpec, price_mc: int, default_color: Color}
var parts: Dictionary = {}      # part_id -> BikePart
var parts_by_slot: Dictionary = {} # BikePart.Slot -> Array[BikePart]


func _ready() -> void:
	_register_bikes()
	_register_parts()


func _register_bikes() -> void:
	var kalye := load("res://resources/bike_specs/kalye_125_spec.tres") as MotorcycleSpec
	var beat := load("res://resources/bike_specs/beat_110_spec.tres") as MotorcycleSpec
	var kubo := load("res://resources/bike_specs/kubo_125_spec.tres") as MotorcycleSpec
	var barako := load("res://resources/bike_specs/barako_175_spec.tres") as MotorcycleSpec
	var aero := load("res://resources/bike_specs/aero_155_spec.tres") as MotorcycleSpec
	var bullets := load("res://resources/bike_specs/bullets_150_spec.tres") as MotorcycleSpec
	var kalye_200 := load("res://resources/bike_specs/kalye_200_nk_spec.tres") as MotorcycleSpec
	var nmax := load("res://resources/bike_specs/nmax_155_gt_spec.tres") as MotorcycleSpec
	var adv := load("res://resources/bike_specs/adv_160_spec.tres") as MotorcycleSpec
	var sniper := load("res://resources/bike_specs/sniper_155_spec.tres") as MotorcycleSpec
	var raider := load("res://resources/bike_specs/raider_150_spec.tres") as MotorcycleSpec
	var mx := load("res://resources/bike_specs/mx_250_spec.tres") as MotorcycleSpec
	var gp := load("res://resources/bike_specs/gp_150_spec.tres") as MotorcycleSpec
	var xmax := load("res://resources/bike_specs/xmax_300_spec.tres") as MotorcycleSpec
	var lahar := load("res://resources/bike_specs/lahar_450_mx_spec.tres") as MotorcycleSpec
	var r3 := load("res://resources/bike_specs/r3_320_spec.tres") as MotorcycleSpec
	var ninja250 := load("res://resources/bike_specs/ninja_250_4_spec.tres") as MotorcycleSpec
	var super600 := load("res://resources/bike_specs/super_600_gp_spec.tres") as MotorcycleSpec

	base_bikes["kalye_125"] = {
		"spec": kalye,
		"price_mc": 25000,
		"default_color": Color(0.86, 0.14, 0.14),
		"default_accent": Color(0.11, 0.12, 0.15),
		"default_rim": Color(0.75, 0.77, 0.80),
	}
	base_bikes["beat_110"] = {
		"spec": beat,
		"price_mc": 29000,
		"default_color": Color(0.88, 0.12, 0.28),
		"default_accent": Color(0.95, 0.96, 0.98),
		"default_rim": Color(0.86, 0.88, 0.90),
	}
	base_bikes["kubo_125"] = {
		"spec": kubo,
		"price_mc": 36000,
		"default_color": Color(0.74, 0.11, 0.11),
		"default_accent": Color(0.15, 0.16, 0.19),
		"default_rim": Color(0.82, 0.84, 0.88),
	}
	base_bikes["barako_175"] = {
		"spec": barako,
		"price_mc": 44000,
		"default_color": Color(0.14, 0.16, 0.22),
		"default_accent": Color(0.82, 0.18, 0.14),
		"default_rim": Color(0.84, 0.86, 0.88),
	}
	base_bikes["aero_155"] = {
		"spec": aero,
		"price_mc": 62000,
		"default_color": Color(0.11, 0.38, 0.86),
		"default_accent": Color(0.95, 0.72, 0.12),
		"default_rim": Color(0.88, 0.65, 0.12),
	}
	base_bikes["bullets_150"] = {
		"spec": bullets,
		"price_mc": 65000,
		"default_color": Color(0.12, 0.13, 0.16),
		"default_accent": Color(0.92, 0.34, 0.08),
		"default_rim": Color(0.85, 0.86, 0.88),
	}
	base_bikes["kalye_200_nk"] = {
		"spec": kalye_200,
		"price_mc": 68000,
		"default_color": Color(0.94, 0.58, 0.06),
		"default_accent": Color(0.12, 0.13, 0.16),
		"default_rim": Color(0.16, 0.17, 0.20),
	}
	base_bikes["nmax_155_gt"] = {
		"spec": nmax,
		"price_mc": 72000,
		"default_color": Color(0.06, 0.44, 0.78),
		"default_accent": Color(0.94, 0.95, 0.98),
		"default_rim": Color(0.86, 0.66, 0.14),
	}
	base_bikes["adv_160"] = {
		"spec": adv,
		"price_mc": 74000,
		"default_color": Color(0.16, 0.42, 0.34),
		"default_accent": Color(0.12, 0.14, 0.17),
		"default_rim": Color(0.84, 0.62, 0.14),
	}
	base_bikes["sniper_155"] = {
		"spec": sniper,
		"price_mc": 78000,
		"default_color": Color(0.08, 0.32, 0.78),
		"default_accent": Color(0.96, 0.96, 0.98),
		"default_rim": Color(0.14, 0.48, 0.92),
	}
	base_bikes["raider_150"] = {
		"spec": raider,
		"price_mc": 84000,
		"default_color": Color(0.14, 0.38, 0.92),
		"default_accent": Color(0.96, 0.86, 0.14),
		"default_rim": Color(0.92, 0.94, 0.96),
	}
	base_bikes["mx_250"] = {
		"spec": mx,
		"price_mc": 88000,
		"default_color": Color(0.94, 0.42, 0.08),
		"default_accent": Color(0.96, 0.96, 0.98),
		"default_rim": Color(0.14, 0.15, 0.17),
	}
	base_bikes["gp_150"] = {
		"spec": gp,
		"price_mc": 95000,
		"default_color": Color(0.08, 0.48, 0.88),
		"default_accent": Color(0.95, 0.22, 0.16),
		"default_rim": Color(0.92, 0.72, 0.14),
	}
	base_bikes["xmax_300"] = {
		"spec": xmax,
		"price_mc": 118000,
		"default_color": Color(0.16, 0.19, 0.24),
		"default_accent": Color(0.86, 0.65, 0.16),
		"default_rim": Color(0.84, 0.64, 0.16),
	}
	base_bikes["lahar_450_mx"] = {
		"spec": lahar,
		"price_mc": 138000,
		"default_color": Color(0.92, 0.34, 0.06),
		"default_accent": Color(0.12, 0.13, 0.16),
		"default_rim": Color(0.88, 0.66, 0.14),
	}
	base_bikes["r3_320"] = {
		"spec": r3,
		"price_mc": 148000,
		"default_color": Color(0.88, 0.12, 0.16),
		"default_accent": Color(0.96, 0.96, 0.98),
		"default_rim": Color(0.88, 0.66, 0.14),
	}
	base_bikes["ninja_250_4"] = {
		"spec": ninja250,
		"price_mc": 168000,
		"default_color": Color(0.12, 0.72, 0.24),
		"default_accent": Color(0.10, 0.12, 0.14),
		"default_rim": Color(0.14, 0.80, 0.28),
	}
	base_bikes["super_600_gp"] = {
		"spec": super600,
		"price_mc": 240000,
		"default_color": Color(0.76, 0.08, 0.12),
		"default_accent": Color(0.96, 0.96, 0.98),
		"default_rim": Color(0.90, 0.70, 0.14),
	}


func _register_parts() -> void:
	var scoot_cats: Array[int] = [MotorcycleSpec.Category.AUTOMATIC_SCOOTER, MotorcycleSpec.Category.MAXI_SCOOTER]
	var underbone_cats: Array[int] = [MotorcycleSpec.Category.UNDERBONE, MotorcycleSpec.Category.COMMUTER, MotorcycleSpec.Category.SPORT_SMALL, MotorcycleSpec.Category.MOTOCROSS]
	var all_cats: Array[int] = []

	# --- BODY PANELS (Removable in stages: Full / Partial / Stripped) ---
	_add_part("front_cover_stock", "Factory Front Apron", BikePart.Slot.FRONT_COVER, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Original molded front fairing cover.")
	_add_part("front_cover_drag_mask", "Minimalist 201M Drag Number Mask", BikePart.Slot.FRONT_COVER, 3100, false, true, "drag_mask",
		all_cats, [], -1.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.028, 0.0, -1,
		"Ultra-slim drag nose plate shedding heavy stock apron brackets.")
	_add_part("front_cover_aero", "Carbon Vented Front Shield", BikePart.Slot.FRONT_COVER, 4200, false, true, "aero_vented",
		all_cats, [], -0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.025, 0.0, -1,
		"Lightweight vented front shield reducing aerodynamic drag and front weight.")
	_add_part("front_cover_gp_nose", "MotoGP Aero Nosecone + Bubble Screen", BikePart.Slot.FRONT_COVER, 6800, false, true, "gp_nose",
		all_cats, [], -1.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.036, 0.5, -1,
		"Wind-tunnel double-bubble fairing nose slicing through 200+ km/h headwind.")

	_add_part("side_fairing_stock", "Factory Side Body Panels", BikePart.Slot.SIDE_FAIRINGS, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Full factory side panels enclosing the tubular frame.")
	_add_part("side_fairing_mx_shrouds", "Vented Dirt Radiator Shrouds", BikePart.Slot.SIDE_FAIRINGS, 3400, false, true, "mx_shrouds",
		all_cats, [], -1.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.008, 0.5, -1,
		"Flexible ribbed MX shrouds built to survive roost and dirt crashes.")
	_add_part("side_fairing_street", "Trimmed Sunmori Side Cowls", BikePart.Slot.SIDE_FAIRINGS, 3800, false, true, "trimmed",
		all_cats, [], -1.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.01, 0.0, -1,
		"Cut-away street fairings exposing lower engine case and shedding 1.4 kg.")
	_add_part("side_fairing_carbon_wings", "Carbon Track Fairings + Aero Winglets", BikePart.Slot.SIDE_FAIRINGS, 7900, false, true, "carbon_wings",
		all_cats, [], -1.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.04, 0.0, 0.0, -0.022, 1.5, -1,
		"Full carbon-weave GP side cowls with integrated cornering winglets.")

	_add_part("tail_cover_stock", "Factory Tail Fairing", BikePart.Slot.TAIL_COVER, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard rear tail cowl and grab rail.")
	_add_part("tail_cover_drag", "Shorty Drag Tail Cowl", BikePart.Slot.TAIL_COVER, 3200, false, true, "drag_cut",
		all_cats, [], -1.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.012, 0.0, -1,
		"Bobbed lightweight drag tail exposing rear subframe.")
	_add_part("tail_cover_monoposto", "Track Monoposto Carbon Tail Cowl", BikePart.Slot.TAIL_COVER, 6200, false, true, "monoposto",
		all_cats, [], -1.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.018, 0.5, -1,
		"Solo GP race tail unit with integrated aerodynamic rear fin.")

	# --- EXHAUST SYSTEMS (Alters 3D mesh, weight, power, AND sound profile) ---
	_add_part("exhaust_stock", "Factory Quiet Muffler", BikePart.Slot.EXHAUST, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0,
		"Stock catalytic silencer with quiet street exhaust note.")
	_add_part("exhaust_bass_touring", "Sunmori Touring Chamber Silencer", BikePart.Slot.EXHAUST, 5400, false, true, "bass_touring",
		all_cats, [], -1.6, 0.0, 0.65, 200.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1,
		"Deep street-legal touring chamber with crisp midrange response.")
	_add_part("exhaust_open_pipe", "Kalye Stainless Open Pipe", BikePart.Slot.EXHAUST, 6800, false, true, "open_pipe",
		all_cats, [], -2.2, 0.0, 0.9, 300.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1,
		"Free-flow stainless header & canister with punchy street exhaust bark.")
	_add_part("exhaust_megaphone", "201M Drag Megaphone Pipe", BikePart.Slot.EXHAUST, 11500, false, true, "megaphone",
		all_cats, [], -2.9, 0.0, 1.6, 650.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2,
		"Stepped straight-through drag megaphone built for high-RPM pull and loud crackle.")
	_add_part("exhaust_titanium_gp", "Titanium Shorty GP Can", BikePart.Slot.EXHAUST, 16500, false, true, "titanium_gp",
		all_cats, [], -3.4, 0.0, 1.9, 750.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.008, 0.0, 3,
		"Featherweight titanium GP slip-on delivering sharp throttle snap and top-end power.")
	_add_part("exhaust_dual_carbon", "Dual Carbon Underseat GP Exhaust", BikePart.Slot.EXHAUST, 19500, false, true, "dual_carbon",
		all_cats, [], -3.1, 0.0, 2.2, 850.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.010, 0.5, 2,
		"Twin carbon-fiber canisters built for screaming inline and twin track builds.")
	_add_part("exhaust_full_ti_race", "Full Titanium Header + Carbon Cone Race System", BikePart.Slot.EXHAUST, 24500, false, true, "full_ti_race",
		all_cats, [], -4.1, 0.0, 2.9, 1050.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.014, 1.0, 3,
		"Blue-burnt hydroformed titanium full system shedding 4.1 kg with pro GP roar.")

	# --- WHEELS / RIMS ---
	_add_part("wheels_stock", "Factory Cast Alloy Wheels", BikePart.Slot.WHEELS, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Durable OEM cast 5-spoke alloy rims.")
	_add_part("wheels_enduro_spoked", "Heavy-Duty Gold Enduro Spoked Rims", BikePart.Slot.WHEELS, 7600, false, false, "enduro_spoked",
		all_cats, [], -1.2, 0.0, 0.15, 0.0, 0.0, 0.0, 0.06, 0.0, 0.0, 0.0, 1.0, -1,
		"7075 billet hubs with high-tensile gold anodized off-road rims.")
	_add_part("wheels_forged_mags", "Forged 6-Spoke Racing Mags", BikePart.Slot.WHEELS, 9500, false, false, "forged_mags",
		all_cats, [], -2.8, 0.0, 0.35, 0.0, 0.0, 0.0, 0.04, 0.0, 0.0, 0.0, 1.5, -1,
		"Lightweight forged aluminum mags reducing unsprung rotational inertia.")
	_add_part("wheels_drag_spoked", "201M Thin Spoked Drag Rims", BikePart.Slot.WHEELS, 12000, false, false, "drag_spoked",
		all_cats, [], -4.2, 0.0, 0.55, 0.0, 0.0, 0.0, -0.04, 0.0, 0.0, -0.015, -2.0, -1,
		"Ultra-narrow wire-spoked drag rims minimizing weight & rolling resistance.")
	_add_part("wheels_magnesium_gp", "Forged Magnesium MotoGP Wheelset", BikePart.Slot.WHEELS, 16500, false, false, "magnesium_gp",
		all_cats, [], -3.9, 0.0, 0.55, 0.0, 0.0, 0.0, 0.05, 0.0, 0.0, -0.008, 2.0, -1,
		"Race-grade forged magnesium wheels for lightning flickability.")
	_add_part("wheels_carbon_bst", "Carbon Fiber 5-Spoke Racing Wheels", BikePart.Slot.WHEELS, 21000, false, false, "carbon_bst",
		all_cats, [], -4.8, 0.0, 0.75, 0.0, 0.0, 0.0, 0.05, 0.0, 0.0, -0.012, 2.5, -1,
		"Autoclave carbon wheelset slashing rotational mass for ultimate acceleration & braking.")

	# --- TIRES ---
	_add_part("tires_stock", "All-Weather Commuter Tires", BikePart.Slot.TIRES, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Long-wear Philippine street rubber.")
	_add_part("tires_street_sport", "Corsa Sport Touring Radials", BikePart.Slot.TIRES, 4600, false, false, "street_sport",
		all_cats, [], -0.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.14, 25.0, 0.0, 0.0, 2.5, -1,
		"Dual-compound street tires warming up fast for canyon & highway runs.")
	_add_part("tires_dirt_knobby", "Motocross Dual-Sport Knobbies", BikePart.Slot.TIRES, 6400, false, false, "knobby",
		all_cats, [], 0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.14, 0.0, 0.0, 0.02, 1.0, -1,
		"Deep-tread dirt & mud tires ready for rough trails.")
	_add_part("tires_semi_slick", "Diablo Track Semi-Slicks", BikePart.Slot.TIRES, 7200, false, false, "semi_slick",
		all_cats, [], -0.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.24, 45.0, 0.0, 0.0, 4.0, -1,
		"Soft-compound cornering rubber for aggressive lean angles and circuit grip.")
	_add_part("tires_drag_slick", "201M Soft Launch Drag Slicks", BikePart.Slot.TIRES, 8400, false, false, "drag_slick",
		all_cats, [], -1.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.30, 0.0, 0.0, -0.01, -3.0, -1,
		"Sticky straight-line launch compound maximizing rear traction off the line.")
	_add_part("tires_pro_beadlock_drag", "201M Pro Street Radial Drag Tire", BikePart.Slot.TIRES, 11400, false, false, "drag_slick",
		all_cats, [], -1.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.38, 0.0, 0.0, -0.014, -2.5, -1,
		"Wrinkle-wall soft compound drag slick gripping hard on high-HP big-bore launches.")
	_add_part("tires_gp_pro_slick", "Circuit Pro Soft Compound Slicks", BikePart.Slot.TIRES, 12800, false, false, "semi_slick",
		all_cats, [], -0.7, 0.0, 0.0, 0.0, 0.0, 0.0, 0.34, 60.0, 0.0, 0.0, 5.5, -1,
		"Full GP slick rubber holding 58+ deg knee-down cornering speeds.")

	# --- SUSPENSION ---
	_add_part("susp_stock", "Factory Telescopic + Coil Shock", BikePart.Slot.SUSPENSION, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard commuter suspension damping.")
	_add_part("susp_street_lowering", "Progressive Street Lowering Kit", BikePart.Slot.SUSPENSION, 5800, false, false, "drag_low",
		all_cats, [], -0.7, 0.0, 0.0, 0.0, 0.0, 0.0, 0.04, 0.0, 1800.0, -0.010, -0.5, -1,
		"Shortened progressive springs lowering seat height and center of gravity.")
	_add_part("susp_drag_lowered", "Slammed Drag Fork + Rigid Link", BikePart.Slot.SUSPENSION, 9800, false, false, "drag_low",
		all_cats, [], -1.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.05, 0.0, 4600.0, -0.022, -2.0, -1,
		"Lowered drag-spec front end minimizing wheelie lift and aerodynamic drag.")
	_add_part("susp_pro_reservoir", "Gold USD Fork + Piggyback Shock", BikePart.Slot.SUSPENSION, 13500, false, false, "pro_gold",
		all_cats, [], -0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.08, 0.0, 3200.0, 0.0, 2.5, -1,
		"Stiffened inverted forks and gas-charged rear shock preventing mid-corner squat.")
	_add_part("susp_mx_long_travel", "Long-Travel Factory MX Air Forks + Linkage", BikePart.Slot.SUSPENSION, 15200, false, false, "pro_gold",
		all_cats, [], -0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.11, 0.0, 2900.0, 0.0, 2.0, -1,
		"Plush big-landing damping tuned for Cordillera & Pampanga MX whoops and jumps.")
	_add_part("susp_ohlins_gp", "Pro Titanium Nitride GP Forks + Remote Monoshock", BikePart.Slot.SUSPENSION, 22000, false, false, "pro_gold",
		all_cats, [], -1.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.14, 0.0, 4800.0, -0.008, 4.0, -1,
		"WorldSBK-spec TiN coated cartridge forks with hydraulic preload monoshock.")

	# --- ENGINE BLOCK / DISPLACEMENT / PISTONS ---
	_add_part("eng_stock", "Stock Cylinder & Piston", BikePart.Slot.ENGINE_BLOCK, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Factory reliable daily engine internals.")
	_add_part("eng_cam_stage1", "High-Lift Stage 1 Race Camshaft", BikePart.Slot.ENGINE_BLOCK, 5200, false, false, "billet_fin",
		all_cats, [], 0.0, 0.0, 1.4, 400.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Aggressive cam lobe profile boosting midrange and top-end breathing.")
	_add_part("eng_port_polish", "CNC Ported & Polished Cylinder Head", BikePart.Slot.ENGINE_BLOCK, 8500, false, false, "billet_fin",
		all_cats, [], -0.4, 0.0, 2.1, 650.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Precision CNC intake & exhaust port flow bench optimization.")
	_add_part("eng_bore_160", "Stage 1 Forged Bore-Up Kit (+25cc)", BikePart.Slot.ENGINE_BLOCK, 12500, false, false, "billet_fin",
		all_cats, [], -0.3, 25.0, 2.8, 500.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Ceramic-coated cylinder, high-comp forged piston, and Stage 1 cam.")
	_add_part("eng_ti_valvetrain", "Titanium Retainers + Forged High-Comp Piston", BikePart.Slot.ENGINE_BLOCK, 18500, false, false, "ti_valvetrain",
		all_cats, [], -0.7, 0.0, 4.1, 1200.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Ultra-light valvetrain eliminating valve float at extreme RPM.")
	_add_part("eng_stroker_200", "201M Billet Big-Bore + Stroker (+55cc)", BikePart.Slot.ENGINE_BLOCK, 26000, false, false, "stroker_pro",
		all_cats, [], 0.4, 55.0, 6.2, 1100.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Full CNC billet cylinder head, oversized valves, and forged stroker crank.")
	_add_part("eng_stage3_super", "Stage 3 Forged 66mm Super-Open + Ti Valves", BikePart.Slot.ENGINE_BLOCK, 38500, false, false, "stage3_super",
		all_cats, [], 0.8, 75.0, 8.4, 1500.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Maximum-displacement billet race block built for undefeated Open Category runs.")

	# --- ECU & FUEL INJECTION ---
	_add_part("ecu_stock", "Factory Locked ECU", BikePart.Slot.ECU, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Factory emissions-tuned ignition & rev limit.")
	_add_part("ecu_piggyback_pro", "Tunable Piggyback Fuel Controller", BikePart.Slot.ECU, 4800, false, false, "race_red",
		all_cats, [], 0.0, 0.0, 0.7, 450.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Plug-and-play fuel & ignition trim box for bolt-on pipe and intake mods.")
	_add_part("ecu_race_remapped", "Programmable Racing ECU + Injector", BikePart.Slot.ECU, 9200, false, false, "race_red",
		all_cats, [], -0.1, 0.0, 1.3, 950.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Unlocks higher rev limiter, sharper ignition timing, and high-flow fuel injector.")
	_add_part("ecu_drag_launch", "201M Two-Step Launch Control ECU", BikePart.Slot.ECU, 13200, false, false, "race_gold",
		all_cats, [], -0.1, 0.0, 1.8, 1150.0, 0.0, 0.0, 0.06, 0.0, 0.0, 0.0, 0.0, -1,
		"Drag-calibrated spark cut launch limiter for violent zero-spin starts.")
	_add_part("ecu_standalone_motec", "Standalone Racing ECU + Quickshifter Map", BikePart.Slot.ECU, 16800, false, false, "race_gold",
		all_cats, [], -0.2, 0.0, 2.3, 1450.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Full motorsport engine management with closed-loop wideband fueling.")

	# --- INTAKE / AIR FILTER ---
	_add_part("intake_stock", "Factory Enclosed Airbox", BikePart.Slot.INTAKE, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Quiet paper-element airbox.")
	_add_part("intake_panel_hi_flow", "Street Hi-Flow Foam Air Filter", BikePart.Slot.INTAKE, 1800, false, true, "stock",
		all_cats, [], -0.2, 0.0, 0.35, 100.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Washable dual-stage foam element inside factory airbox.")
	_add_part("intake_cone_pod", "High-Flow Red Cone Pod Filter", BikePart.Slot.INTAKE, 2800, false, true, "cone_pod",
		all_cats, [], -0.6, 0.0, 0.55, 200.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Exposed mesh cone intake increasing midrange airflow.")
	_add_part("intake_velocity_stack", "CNC Velocity Stack + Big Throttle Body", BikePart.Slot.INTAKE, 5900, false, true, "velocity_stack",
		all_cats, [], -0.8, 0.0, 1.05, 350.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"34mm big throttle body with open aluminum horn for drag builds.")
	_add_part("intake_tb_38mm", "38mm Billet Throttle Body + Twin Injectors", BikePart.Slot.INTAKE, 8900, false, true, "tb_38mm",
		all_cats, [], -0.9, 0.0, 1.55, 500.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Twin-spray high-atomization billet intake built for stroker & GP motors.")
	_add_part("intake_ram_air", "Carbon Ram-Air Scoop + Velocity Funnel", BikePart.Slot.INTAKE, 12400, false, true, "ram_air",
		all_cats, [], -1.0, 0.0, 1.95, 650.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.015, 0.0, -1,
		"Pressurized carbon airbox scoop feeding cold air at high speed.")

	# --- TRANSMISSION (Demonstrates real CVT vs Manual compatibility!) ---
	_add_part("trans_cvt_stock", "Stock CVT Pulley & Belt", BikePart.Slot.TRANSMISSION, 0, true, false, "stock",
		scoot_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard scooter CVT variator and clutch.")
	_add_part("trans_cvt_kevlar", "Kevlar Race Belt + Carbon Clutch Bell", BikePart.Slot.TRANSMISSION, 4200, false, false, "cut_cvt",
		scoot_cats, [], -0.5, 0.0, 0.45, 0.0, -0.05, -0.25, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Heat-resistant Kevlar CVT belt preventing slip on hard scooter launches.")
	_add_part("trans_cvt_racing", "Racing CVT Pulley + 11g Flyballs", BikePart.Slot.TRANSMISSION, 6500, false, false, "cut_cvt",
		scoot_cats, [], -0.9, 0.0, 0.7, 0.0, -0.09, -0.45, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"CNC-machined variator face & lightweight rollers for harder launch and higher top gear.")
	_add_part("trans_cvt_hyper", "Hyper-Cut Variator + Torquer Spring Kit", BikePart.Slot.TRANSMISSION, 11800, false, false, "hyper_cvt",
		scoot_cats, [], -1.3, 0.0, 1.25, 0.0, -0.14, -0.75, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"13.5 deg drag-cut pulley ramp + 1500 RPM center spring maximizing scooter top speed.")
	_add_part("trans_manual_stock", "Stock 6-Speed + 14/43 Sprocket", BikePart.Slot.TRANSMISSION, 0, true, false, "stock",
		underbone_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Factory gearbox and standard street sprocket ratio.")
	_add_part("trans_drag_sprocket", "Gold Racing Chain + 15/39 Drag Sprocket", BikePart.Slot.TRANSMISSION, 5400, false, false, "gold_sprocket",
		underbone_cats, [], -1.1, 0.0, 0.4, 0.0, 0.0, -1.35, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Alloy rear sprocket and 428H racing chain extending top speed for 402m-2000m runs.")
	_add_part("trans_chain_415", "Ultra-Light 415 Drag Chain + Alloy 14/36 Gear", BikePart.Slot.TRANSMISSION, 7800, false, false, "drag_415",
		underbone_cats, [], -1.6, 0.0, 0.75, 0.0, 0.0, -1.75, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Razor-thin 415 drag chain cutting drivetrain friction for record 402m-1000m trap speeds.")
	_add_part("trans_gp_cassette", "Close-Ratio GP Quick-Shift Cassette + Slipper Clutch", BikePart.Slot.TRANSMISSION, 14500, false, false, "gp_cassette",
		underbone_cats, [], -1.4, 0.0, 1.15, 0.0, 0.0, -0.65, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Factory slipper clutch + close-ratio gears keeping engine locked in peak powerband.")

	# --- BRAKES ---
	_add_part("brakes_stock", "Factory Disc / Drum Brake Setup", BikePart.Slot.BRAKES, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard hydraulic front caliper.")
	_add_part("brakes_steel_line", "Braided Steel Lines + Sintered Race Pads", BikePart.Slot.BRAKES, 2600, false, false, "stock",
		all_cats, [], -0.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 110.0, 0.0, 0.0, 0.0, -1,
		"Zero-expansion stainless braided brake hoses with high-friction sintered pads.")
	_add_part("brakes_drag_mini_disc", "Ultra-Light Drilled 220mm Drag Rotor", BikePart.Slot.BRAKES, 4900, false, false, "drag_mini_disc",
		all_cats, [], -1.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 60.0, 0.0, 0.0, 0.0, -1,
		"Featherweight CNC drilled drag rotor minimizing front wheel rotational mass.")
	_add_part("brakes_radial_4pot", "260mm Wave Rotor + 4-Pot Radial Caliper", BikePart.Slot.BRAKES, 8200, false, false, "radial_4pot",
		all_cats, [], -0.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 280.0, 0.0, 0.0, 1.5, -1,
		"Oversized floating wave disc with anodized 4-piston caliper for late braking.")
	_add_part("brakes_dual_carbon_gp", "Dual 320mm Floating Rotors + Monobloc Calipers", BikePart.Slot.BRAKES, 15800, false, false, "dual_carbon_gp",
		all_cats, [], -0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 480.0, 0.0, 0.0, 2.5, -1,
		"Twin GP floating discs with billet monobloc calipers for late-apex track braking.")

	# --- HANDLEBARS ---
	_add_part("bars_stock", "Factory Street Handlebars", BikePart.Slot.HANDLEBARS, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Comfortable upright street riding bars.")
	_add_part("bars_mx_fatbar", "Tapered Pro MX Alloy Fatbar", BikePart.Slot.HANDLEBARS, 3200, false, false, "mx_fatbar",
		all_cats, [], -0.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.5, -1,
		"Wide 28.6mm oversized dirt & streetfighter bar for effortless counter-steering.")
	_add_part("bars_drag_clipon", "Low Drag Clip-On Handlebars", BikePart.Slot.HANDLEBARS, 3600, false, false, "clipon",
		all_cats, [], -0.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.025, 1.0, -1,
		"Aggressive tucked bar position lowering rider frontal wind area.")
	_add_part("bars_carbon_gp", "Carbon Forged GP Clip-Ons + Grips", BikePart.Slot.HANDLEBARS, 6400, false, false, "carbon_gp",
		all_cats, [], -0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.032, 2.0, -1,
		"Adjustable 7 deg drop carbon race bars with Domino-style waffle grips.")

	# --- MIRRORS (Removable!) ---
	_add_part("mirrors_stock", "Factory Dual Rearview Mirrors", BikePart.Slot.MIRRORS, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard street-legal dual mirrors.")
	_add_part("mirrors_gp_blockoff", "CNC Mirror Block-Off Plates", BikePart.Slot.MIRRORS, 1600, false, true, "gp_blockoff",
		all_cats, [], -0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.012, 0.0, -1,
		"Track-day billet mirror delete caps for clean aerodynamic fairings.")
	_add_part("mirrors_barend", "CNC Bar-End Mirrors", BikePart.Slot.MIRRORS, 2100, false, true, "bar_end",
		all_cats, [], -0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.008, 0.0, -1,
		"Low-profile anodized bar-end mirrors.")
	_add_part("mirrors_stealth_wing", "Stealth Aero Winglet Mirrors", BikePart.Slot.MIRRORS, 4400, false, true, "stealth_wing",
		all_cats, [], -0.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.02, 0.0, 0.0, -0.014, 0.0, -1,
		"Folding stealth mirrors doubling as front downforce wings.")

	# --- LIGHTS ---
	_add_part("lights_stock", "Factory LED Headlamp + Tail", BikePart.Slot.LIGHTS, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"OEM lighting assembly.")
	_add_part("lights_gp_blank", "Track Carbon Headlight Blanking Plate", BikePart.Slot.LIGHTS, 2500, false, true, "gp_blank",
		all_cats, [], -1.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.016, 0.0, -1,
		"Lightweight race number plate deleting heavy glass headlamp assembly.")
	_add_part("lights_daymaker_led", "Quad Halo Daymaker LED Assembly", BikePart.Slot.LIGHTS, 3800, false, true, "daymaker_led",
		all_cats, [], -0.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Crisp angel-eye LED projector array for late-night Tambike meets.")
	_add_part("lights_projector", "Smoked Dual Projector + Sequential Tail", BikePart.Slot.LIGHTS, 4500, false, true, "projector",
		all_cats, [], -0.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"High-output dual projector beam with smoked track lens.")

	# --- SEAT ---
	_add_part("seat_stock", "Factory Stepped Dual Seat", BikePart.Slot.SEAT, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Cushioned commuter saddle.")
	_add_part("seat_flat_drag", "Slim Flat Drag Saddle", BikePart.Slot.SEAT, 2900, false, false, "flat_drag",
		all_cats, [], -1.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.008, 0.0, -1,
		"Ultra-thin grippy drag seat cutting 1.2 kg.")
	_add_part("seat_alcantara_gp", "Alcantara Stepped GP Race Saddle", BikePart.Slot.SEAT, 4800, false, false, "alcantara_gp",
		all_cats, [], -0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.004, 1.0, -1,
		"High-grip suede race foam locking rider hip position during hard knee-downs.")

	# --- ACCESSORIES ---
	_add_part("acc_sliders", "CNC Frame Crash Sliders", BikePart.Slot.ACCESSORIES, 2400, false, true, "sliders",
		all_cats, [], 0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.5, -1,
		"Billet axle and frame sliders.")
	_add_part("acc_drag_bar", "Rear Wheelie Grab Bar + Number Plate", BikePart.Slot.ACCESSORIES, 3500, false, true, "drag_bar",
		all_cats, [], 0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.04, 0.0, 0.0, -0.005, 0.0, -1,
		"Rear titanium-look drag grab rail & front race number plate.")
	_add_part("acc_ti_bolt_kit", "Full Titanium Chassis Bolt & Axle Kit", BikePart.Slot.ACCESSORIES, 4900, false, true, "ti_bolt_kit",
		all_cats, [], -1.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Hollow-drilled Grade-5 titanium axles and engine bolts.")
	_add_part("acc_steering_damper", "CNC Adjustable Steering Damper", BikePart.Slot.ACCESSORIES, 5600, false, true, "steering_damper",
		all_cats, [], 0.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.04, 0.0, 0.0, 0.0, 1.5, -1,
		"24-click rotary steering stabilizer eliminating headshake over bumps at 200+ km/h.")
	_add_part("acc_oil_cooler", "Braided Billet Engine Oil Cooler Kit", BikePart.Slot.ACCESSORIES, 6200, false, true, "oil_cooler",
		all_cats, [], 0.4, 0.0, 0.8, 300.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Front-mounted aluminum oil radiator keeping high-compression motors cool.")
	_add_part("acc_carbon_winglets", "Forged Carbon Downforce Winglets", BikePart.Slot.ACCESSORIES, 7200, false, true, "carbon_winglets",
		all_cats, [], -0.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.06, 0.0, 0.0, -0.006, 1.5, -1,
		"MotoGP-inspired carbon front aero wings planting the front tire on launch.")


func _add_part(
	part_id: String,
	display_name: String,
	slot: BikePart.Slot,
	price_mc: int,
	is_stock: bool,
	removable: bool,
	mesh_style: String,
	compat_cats: Array[int],
	compat_bikes: Array[String],
	mass_d: float,
	cc_d: float,
	torque_d: float,
	rpm_d: float,
	cvt_d: float,
	final_d: float,
	grip_d: float,
	brake_d: float,
	susp_d: float,
	cda_d: float,
	lean_d: float,
	exh_profile: int,
	desc: String
) -> void:
	var p := BikePart.new()
	p.part_id = part_id
	p.display_name = display_name
	p.slot = slot
	p.price_mc = price_mc
	p.is_stock = is_stock
	p.removable = removable
	p.mesh_style = mesh_style
	p.compatible_categories = compat_cats.duplicate()
	p.compatible_bike_ids = compat_bikes.duplicate()
	p.mass_delta_kg = mass_d
	p.displacement_delta_cc = cc_d
	p.torque_delta_nm = torque_d
	p.max_rpm_delta = rpm_d
	p.cvt_min_ratio_delta = cvt_d
	p.final_drive_delta = final_d
	p.grip_delta = grip_d
	p.brake_torque_delta_nm = brake_d
	p.suspension_stiffness_delta = susp_d
	p.drag_cda_delta = cda_d
	p.max_lean_delta_deg = lean_d
	p.exhaust_profile = exh_profile
	p.description = desc

	parts[part_id] = p
	if not parts_by_slot.has(slot):
		parts_by_slot[slot] = []
	parts_by_slot[slot].append(p)


func get_part(part_id: String) -> BikePart:
	return parts.get(part_id, null) as BikePart


func get_parts_for_slot(slot: BikePart.Slot) -> Array:
	return parts_by_slot.get(slot, [])


func get_stock_part_for_bike(bike_id: String, slot: BikePart.Slot) -> String:
	var bike_data: Dictionary = base_bikes.get(bike_id, {})
	if bike_data.is_empty():
		return ""
	var spec: MotorcycleSpec = bike_data["spec"]
	for p_var in get_parts_for_slot(slot):
		var p: BikePart = p_var as BikePart
		if p.is_stock:
			var check: Dictionary = p.check_compatibility(bike_id, int(spec.category))
			if check["ok"]:
				return p.part_id
	return ""
