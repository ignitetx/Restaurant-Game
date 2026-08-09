class_name SupplierDef
extends RefCounted

var id: String = ""
var name: String = ""
var min_credit: int = 500
var price_multiplier: float = 1.0
var term_days: int = 14
var reliability: float = 0.95


static func from_dict(data: Dictionary) -> SupplierDef:
	var def := SupplierDef.new()
	def.id = String(data.get("id", ""))
	def.name = String(data.get("name", def.id))
	def.min_credit = int(data.get("min_credit", 500))
	def.price_multiplier = float(data.get("price_multiplier", 1.0))
	def.term_days = int(data.get("term_days", 14))
	def.reliability = float(data.get("reliability", 0.95))
	return def


func accepts_credit(credit_score: int) -> bool:
	return credit_score >= min_credit
