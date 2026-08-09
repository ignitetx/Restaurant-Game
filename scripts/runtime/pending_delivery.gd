class_name PendingDelivery
extends RefCounted

var id: String = ""
var location_id: String = ""
var supplier_id: String = ""
var ingredient_id: String = ""
var qty: float = 0.0
var unit_cost: float = 0.0
var arrives_day: int = 0


func to_dict() -> Dictionary:
	return {
		"id": id,
		"location_id": location_id,
		"supplier_id": supplier_id,
		"ingredient_id": ingredient_id,
		"qty": qty,
		"unit_cost": unit_cost,
		"arrives_day": arrives_day,
	}


static func from_dict(data: Dictionary) -> PendingDelivery:
	var delivery := PendingDelivery.new()
	delivery.id = String(data.get("id", ""))
	delivery.location_id = String(data.get("location_id", ""))
	delivery.supplier_id = String(data.get("supplier_id", ""))
	delivery.ingredient_id = String(data.get("ingredient_id", ""))
	delivery.qty = float(data.get("qty", 0.0))
	delivery.unit_cost = float(data.get("unit_cost", 0.0))
	delivery.arrives_day = int(data.get("arrives_day", 0))
	return delivery
