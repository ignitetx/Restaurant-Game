class_name InventorySystem
extends RefCounted


static func recipe_avg_cost(location: LocationState, recipe: RecipeDef, catalog: Node) -> float:
	var total := 0.0
	for component in recipe.components:
		var ingredient_id: String = component["ingredient_id"]
		var qty: float = float(component["qty"])
		var ingredient: IngredientDef = catalog.get_ingredient(ingredient_id)
		var fallback := ingredient.catalog_unit_cost if ingredient else 0.0
		total += location.weighted_avg_unit_cost(ingredient_id, fallback) * qty
	return snappedf(total, 0.01)


static func can_make(location: LocationState, recipe: RecipeDef, servings: int = 1) -> bool:
	for component in recipe.components:
		var need: float = float(component["qty"]) * float(servings)
		if location.stock_qty(component["ingredient_id"]) + 0.0001 < need:
			return false
	return true


static func max_servings(location: LocationState, recipe: RecipeDef) -> int:
	var max_possible := 999999
	for component in recipe.components:
		var qty_each: float = float(component["qty"])
		if qty_each <= 0.0:
			continue
		var available := location.stock_qty(component["ingredient_id"])
		max_possible = mini(max_possible, int(floor(available / qty_each)))
	return maxi(0, max_possible)


static func consume(location: LocationState, recipe: RecipeDef, servings: int = 1) -> bool:
	if not can_make(location, recipe, servings):
		return false
	for component in recipe.components:
		var remaining: float = float(component["qty"]) * float(servings)
		var lots := location.get_lots_for(component["ingredient_id"])
		lots.sort_custom(func(a, b): return a.expires_day < b.expires_day)
		for lot in lots:
			if remaining <= 0.0:
				break
			var take: float = minf(lot.qty, remaining)
			lot.qty -= take
			remaining -= take
	_prune_empty_lots(location)
	return true


static func add_lot(location: LocationState, lot: IngredientLot) -> void:
	location.inventory.append(lot)


static func spoil(location: LocationState, current_day: int) -> Dictionary:
	var spoiled_value := 0.0
	var spoiled_qty_by_ingredient := {}
	var kept: Array = []
	for lot in location.inventory:
		if lot.is_expired(current_day):
			spoiled_value += lot.qty * lot.unit_cost
			var prev: float = float(spoiled_qty_by_ingredient.get(lot.ingredient_id, 0.0))
			spoiled_qty_by_ingredient[lot.ingredient_id] = prev + lot.qty
		elif lot.qty > 0.0:
			kept.append(lot)
	location.inventory = kept
	return {
		"spoiled_value": snappedf(spoiled_value, 0.01),
		"spoiled_qty_by_ingredient": spoiled_qty_by_ingredient,
	}


static func _prune_empty_lots(location: LocationState) -> void:
	var kept: Array = []
	for lot in location.inventory:
		if lot.qty > 0.0001:
			kept.append(lot)
	location.inventory = kept
