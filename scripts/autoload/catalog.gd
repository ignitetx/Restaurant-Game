extends Node

var ingredients: Dictionary = {} # id -> IngredientDef
var recipes: Dictionary = {} # id -> RecipeDef
var facilities: Dictionary = {} # id -> FacilityDef
var suppliers: Dictionary = {} # id -> SupplierDef
var color_themes: Array = []
var logos: Array = []


func _ready() -> void:
	reload()


func reload() -> void:
	ingredients.clear()
	recipes.clear()
	facilities.clear()
	suppliers.clear()
	color_themes.clear()
	logos.clear()

	for item in _load_json_array("res://data/ingredients.json"):
		var def := IngredientDef.from_dict(item)
		ingredients[def.id] = def

	for item in _load_json_array("res://data/recipes.json"):
		var def := RecipeDef.from_dict(item)
		recipes[def.id] = def

	for item in _load_json_array("res://data/facilities.json"):
		var def := FacilityDef.from_dict(item)
		facilities[def.id] = def

	for item in _load_json_array("res://data/suppliers.json"):
		var def := SupplierDef.from_dict(item)
		suppliers[def.id] = def

	var brand: Dictionary = _load_json_dict("res://data/brand.json")
	color_themes = brand.get("color_themes", [])
	logos = brand.get("logos", [])


func get_ingredient(id: String) -> IngredientDef:
	return ingredients.get(id, null)


func get_recipe(id: String) -> RecipeDef:
	return recipes.get(id, null)


func get_facility(id: String) -> FacilityDef:
	return facilities.get(id, null)


func get_supplier(id: String) -> SupplierDef:
	return suppliers.get(id, null)


func starter_recipes() -> Array:
	var result: Array = []
	for recipe in recipes.values():
		if recipe.is_starter:
			result.append(recipe)
	return result


func purchasable_recipes() -> Array:
	var result: Array = []
	for recipe in recipes.values():
		if not recipe.is_starter and recipe.purchase_cost > 0.0:
			result.append(recipe)
	return result


func available_suppliers(credit_score: int) -> Array:
	var result: Array = []
	for supplier in suppliers.values():
		if supplier.accepts_credit(credit_score):
			result.append(supplier)
	result.sort_custom(func(a, b): return a.term_days < b.term_days)
	return result


func _load_json_array(path: String) -> Array:
	var data = _read_json(path)
	return data if typeof(data) == TYPE_ARRAY else []


func _load_json_dict(path: String) -> Dictionary:
	var data = _read_json(path)
	return data if typeof(data) == TYPE_DICTIONARY else {}


func _read_json(path: String):
	if not FileAccess.file_exists(path):
		push_error("Missing catalog file: %s" % path)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Could not open catalog file: %s" % path)
		return null
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed
