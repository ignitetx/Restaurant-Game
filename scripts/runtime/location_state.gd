class_name LocationState
extends RefCounted

var id: String = ""
var facility_id: String = ""
var display_name: String = ""
var is_open: bool = false
var buildout_days_remaining: int = 0
var popularity: float = 50.0
var inventory: Array = [] # IngredientLot
var staff: Array = [] # Employee
var rent_months_past_due: int = 0
var last_day_report: Dictionary = {}


func is_buildout_complete() -> bool:
	return buildout_days_remaining <= 0


func can_operate() -> bool:
	return is_open and is_buildout_complete()


func get_lots_for(ingredient_id: String) -> Array:
	var lots: Array = []
	for lot in inventory:
		if lot.ingredient_id == ingredient_id and lot.qty > 0.0:
			lots.append(lot)
	return lots


func stock_qty(ingredient_id: String) -> float:
	var total := 0.0
	for lot in get_lots_for(ingredient_id):
		total += lot.qty
	return total


func weighted_avg_unit_cost(ingredient_id: String, fallback: float) -> float:
	var total_qty := 0.0
	var total_value := 0.0
	for lot in get_lots_for(ingredient_id):
		total_qty += lot.qty
		total_value += lot.qty * lot.unit_cost
	if total_qty <= 0.0:
		return fallback
	return snappedf(total_value / total_qty, 0.01)


func cook_count_excluding_owner() -> int:
	var count := 0
	for employee in staff:
		if employee.role == Employee.Role.COOK and not employee.is_owner:
			count += 1
	return count


func to_dict() -> Dictionary:
	var inventory_data: Array = []
	for lot in inventory:
		inventory_data.append(lot.to_dict())
	var staff_data: Array = []
	for employee in staff:
		staff_data.append(employee.to_dict())
	return {
		"id": id,
		"facility_id": facility_id,
		"display_name": display_name,
		"is_open": is_open,
		"buildout_days_remaining": buildout_days_remaining,
		"popularity": popularity,
		"inventory": inventory_data,
		"staff": staff_data,
		"rent_months_past_due": rent_months_past_due,
		"last_day_report": last_day_report.duplicate(true),
	}


static func from_dict(data: Dictionary) -> LocationState:
	var location := LocationState.new()
	location.id = String(data.get("id", ""))
	location.facility_id = String(data.get("facility_id", ""))
	location.display_name = String(data.get("display_name", ""))
	location.is_open = bool(data.get("is_open", false))
	location.buildout_days_remaining = int(data.get("buildout_days_remaining", 0))
	location.popularity = float(data.get("popularity", 50.0))
	location.rent_months_past_due = int(data.get("rent_months_past_due", 0))
	location.last_day_report = data.get("last_day_report", {}).duplicate(true)
	location.inventory.clear()
	for lot_data in data.get("inventory", []):
		location.inventory.append(IngredientLot.from_dict(lot_data))
	location.staff.clear()
	for employee_data in data.get("staff", []):
		location.staff.append(Employee.from_dict(employee_data))
	return location
