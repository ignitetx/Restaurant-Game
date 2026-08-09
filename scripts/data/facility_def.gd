class_name FacilityDef
extends RefCounted

var id: String = ""
var name: String = ""
var description: String = ""
var kitchen_capacity: int = 1
var table_count: int = 4
var storefront_value: float = 1.0
var buildout_cost: float = 0.0
var buildout_days: int = 7
var monthly_rent: float = 0.0


static func from_dict(data: Dictionary) -> FacilityDef:
	var def := FacilityDef.new()
	def.id = String(data.get("id", ""))
	def.name = String(data.get("name", def.id))
	def.description = String(data.get("description", ""))
	def.kitchen_capacity = int(data.get("kitchen_capacity", 1))
	def.table_count = int(data.get("table_count", 4))
	def.storefront_value = float(data.get("storefront_value", 1.0))
	def.buildout_cost = float(data.get("buildout_cost", 0.0))
	def.buildout_days = int(data.get("buildout_days", 7))
	def.monthly_rent = float(data.get("monthly_rent", 0.0))
	return def
