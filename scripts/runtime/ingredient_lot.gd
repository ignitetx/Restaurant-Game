class_name IngredientLot
extends RefCounted

var ingredient_id: String = ""
var qty: float = 0.0
var unit_cost: float = 0.0
var received_day: int = 0
var expires_day: int = 0


func is_expired(current_day: int) -> bool:
	return current_day >= expires_day


func to_dict() -> Dictionary:
	return {
		"ingredient_id": ingredient_id,
		"qty": qty,
		"unit_cost": unit_cost,
		"received_day": received_day,
		"expires_day": expires_day,
	}


static func from_dict(data: Dictionary) -> IngredientLot:
	var lot := IngredientLot.new()
	lot.ingredient_id = String(data.get("ingredient_id", ""))
	lot.qty = float(data.get("qty", 0.0))
	lot.unit_cost = float(data.get("unit_cost", 0.0))
	lot.received_day = int(data.get("received_day", 0))
	lot.expires_day = int(data.get("expires_day", 0))
	return lot
