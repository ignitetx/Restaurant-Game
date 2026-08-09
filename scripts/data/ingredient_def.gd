class_name IngredientDef
extends RefCounted

var id: String = ""
var name: String = ""
var unit: String = "each"
var category: String = "dry"
var spoil_days: int = 30
var catalog_unit_cost: float = 0.0


static func from_dict(data: Dictionary) -> IngredientDef:
	var def := IngredientDef.new()
	def.id = String(data.get("id", ""))
	def.name = String(data.get("name", def.id))
	def.unit = String(data.get("unit", "each"))
	def.category = String(data.get("category", "dry"))
	def.spoil_days = int(data.get("spoil_days", 30))
	def.catalog_unit_cost = float(data.get("catalog_unit_cost", 0.0))
	return def
