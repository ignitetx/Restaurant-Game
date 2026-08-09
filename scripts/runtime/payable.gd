class_name Payable
extends RefCounted

enum Type { RENT, PAYROLL, INGREDIENTS, LOAN }
enum Status { OPEN, PAST_DUE, PAID }

var id: String = ""
var type: Type = Type.RENT
var amount: float = 0.0
var created_day: int = 0
var due_day: int = 0
var status: Status = Status.OPEN
var location_id: String = ""
var description: String = ""
var meta: Dictionary = {}


func days_past_due(current_day: int) -> int:
	if status == Status.PAID:
		return 0
	return max(0, current_day - due_day)


func refresh_status(current_day: int) -> void:
	if status == Status.PAID:
		return
	status = Status.PAST_DUE if current_day > due_day else Status.OPEN


func type_name() -> String:
	match type:
		Type.RENT:
			return "Rent"
		Type.PAYROLL:
			return "Payroll"
		Type.INGREDIENTS:
			return "Ingredients"
		Type.LOAN:
			return "Loan"
		_:
			return "Payable"


func to_dict() -> Dictionary:
	return {
		"id": id,
		"type": int(type),
		"amount": amount,
		"created_day": created_day,
		"due_day": due_day,
		"status": int(status),
		"location_id": location_id,
		"description": description,
		"meta": meta.duplicate(true),
	}


static func from_dict(data: Dictionary) -> Payable:
	var payable := Payable.new()
	payable.id = String(data.get("id", ""))
	payable.type = int(data.get("type", Type.RENT)) as Type
	payable.amount = float(data.get("amount", 0.0))
	payable.created_day = int(data.get("created_day", 0))
	payable.due_day = int(data.get("due_day", 0))
	payable.status = int(data.get("status", Status.OPEN)) as Status
	payable.location_id = String(data.get("location_id", ""))
	payable.description = String(data.get("description", ""))
	payable.meta = data.get("meta", {}).duplicate(true)
	return payable
