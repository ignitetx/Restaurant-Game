class_name StandingOrder
extends RefCounted

var id: String = ""
var location_id: String = ""
var supplier_id: String = ""
var ingredient_id: String = ""
var qty_per_week: float = 0.0
## Locked unit price for this weekly schedule ("X per week at $X").
var unit_cost: float = 0.0
var active: bool = true


func weekly_total() -> float:
	return snappedf(unit_cost * qty_per_week, 0.01)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"location_id": location_id,
		"supplier_id": supplier_id,
		"ingredient_id": ingredient_id,
		"qty_per_week": qty_per_week,
		"unit_cost": unit_cost,
		"active": active,
	}


static func from_dict(data: Dictionary) -> StandingOrder:
	var order := StandingOrder.new()
	order.id = String(data.get("id", ""))
	order.location_id = String(data.get("location_id", ""))
	order.supplier_id = String(data.get("supplier_id", ""))
	order.ingredient_id = String(data.get("ingredient_id", ""))
	order.qty_per_week = float(data.get("qty_per_week", 0.0))
	order.unit_cost = float(data.get("unit_cost", 0.0))
	order.active = bool(data.get("active", true))
	return order
