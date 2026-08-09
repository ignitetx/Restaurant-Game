class_name RecipeDef
extends RefCounted

var id: String = ""
var name: String = ""
var description: String = ""
var cook_ticks: int = 10
var base_popularity: float = 50.0
var default_price: float = 9.99
var is_starter: bool = false
var purchase_cost: float = 0.0
## Array of {ingredient_id: String, qty: float}
var components: Array = []


static func from_dict(data: Dictionary) -> RecipeDef:
	var def := RecipeDef.new()
	def.id = String(data.get("id", ""))
	def.name = String(data.get("name", def.id))
	def.description = String(data.get("description", ""))
	def.cook_ticks = int(data.get("cook_ticks", 10))
	def.base_popularity = float(data.get("base_popularity", 50.0))
	def.default_price = float(data.get("default_price", 9.99))
	def.is_starter = bool(data.get("is_starter", false))
	def.purchase_cost = float(data.get("purchase_cost", 0.0))
	def.components = []
	for component in data.get("components", []):
		if typeof(component) != TYPE_DICTIONARY:
			continue
		def.components.append({
			"ingredient_id": String(component.get("ingredient_id", "")),
			"qty": float(component.get("qty", 0.0)),
		})
	return def


func catalog_avg_cost(catalog: Node) -> float:
	var total := 0.0
	for component in components:
		var ingredient: IngredientDef = catalog.get_ingredient(component["ingredient_id"])
		if ingredient == null:
			continue
		total += ingredient.catalog_unit_cost * float(component["qty"])
	return snappedf(total, 0.01)
