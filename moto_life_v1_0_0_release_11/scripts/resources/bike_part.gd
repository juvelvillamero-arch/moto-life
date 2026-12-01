class_name BikePart
extends Resource
## Defines an individual customizable 3D motorcycle component, its compatibility
## rules, MOTO CASH price, visual style key, and mechanical physics modifiers.

enum Slot {
	FRONT_COVER,
	SIDE_FAIRINGS,
	TAIL_COVER,
	EXHAUST,
	WHEELS,
	TIRES,
	SUSPENSION,
	ENGINE_BLOCK,
	ECU,
	INTAKE,
	TRANSMISSION,
	BRAKES,
	HANDLEBARS,
	MIRRORS,
	LIGHTS,
	SEAT,
	ACCESSORIES,
}

@export var part_id: String = ""
@export var display_name: String = ""
@export var slot: Slot = Slot.EXHAUST
@export var price_mc: int = 0
@export var is_stock: bool = false
@export var removable: bool = true
@export var mesh_style: String = "stock"
@export var description: String = ""

## Compatibility: empty array means universal across all motorcycles.
@export var compatible_categories: Array[int] = []
@export var compatible_bike_ids: Array[String] = []

## Mechanical physics deltas applied to base MotorcycleSpec
@export var mass_delta_kg: float = 0.0
@export var displacement_delta_cc: float = 0.0
@export var torque_delta_nm: float = 0.0
@export var max_rpm_delta: float = 0.0
@export var cvt_min_ratio_delta: float = 0.0
@export var final_drive_delta: float = 0.0
@export var grip_delta: float = 0.0
@export var brake_torque_delta_nm: float = 0.0
@export var suspension_stiffness_delta: float = 0.0
@export var drag_cda_delta: float = 0.0
@export var max_lean_delta_deg: float = 0.0
@export var exhaust_profile: int = -1 # -1 = unchanged, 0=Stock, 1=Open Pipe, 2=Megaphone, 3=Titanium GP


static func get_slot_label(s: Slot) -> String:
	match s:
		Slot.FRONT_COVER: return "Front Cover"
		Slot.SIDE_FAIRINGS: return "Side Fairings"
		Slot.TAIL_COVER: return "Tail Cover"
		Slot.EXHAUST: return "Exhaust"
		Slot.WHEELS: return "Wheels / Rims"
		Slot.TIRES: return "Tires"
		Slot.SUSPENSION: return "Suspension"
		Slot.ENGINE_BLOCK: return "Engine Bore"
		Slot.ECU: return "ECU & Fuel"
		Slot.INTAKE: return "Intake"
		Slot.TRANSMISSION: return "CVT / Sprocket"
		Slot.BRAKES: return "Brakes"
		Slot.HANDLEBARS: return "Handlebars"
		Slot.MIRRORS: return "Mirrors"
		Slot.LIGHTS: return "Lights"
		Slot.SEAT: return "Seat"
		Slot.ACCESSORIES: return "Accessories"
	return "Part"


func check_compatibility(bike_id: String, bike_category: int) -> Dictionary:
	if not compatible_bike_ids.is_empty() and not compatible_bike_ids.has(bike_id):
		return {
			"ok": false,
			"reason": "%s is engineered specifically for %s and will not bolt onto this chassis." % [display_name, ", ".join(compatible_bike_ids)]
		}
	if not compatible_categories.is_empty() and not compatible_categories.has(bike_category):
		var cat_names: PackedStringArray = []
		for c in compatible_categories:
			cat_names.append(MotorcycleSpec.get_category_label(c))
		return {
			"ok": false,
			"reason": "%s only fits %s motorcycles (incompatible with %s)." % [display_name, "/".join(cat_names), MotorcycleSpec.get_category_label(bike_category)]
		}
	return {"ok": true, "reason": ""}
