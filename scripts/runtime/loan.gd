class_name Loan
extends RefCounted

var id: String = ""
var principal: float = 0.0
var balance: float = 0.0
var annual_rate: float = 0.12
var term_months: int = 36
var monthly_payment: float = 0.0
var originated_day: int = 0
var next_due_day: int = 0
var months_remaining: int = 0


static func create_amortized(id: String, principal: float, annual_rate: float, term_months: int, start_day: int) -> Loan:
	var loan := Loan.new()
	loan.id = id
	loan.principal = principal
	loan.balance = principal
	loan.annual_rate = annual_rate
	loan.term_months = term_months
	loan.months_remaining = term_months
	loan.originated_day = start_day
	loan.next_due_day = start_day + 30
	loan.monthly_payment = _calc_monthly_payment(principal, annual_rate, term_months)
	return loan


static func _calc_monthly_payment(principal: float, annual_rate: float, term_months: int) -> float:
	if term_months <= 0:
		return principal
	var r := annual_rate / 12.0
	if is_zero_approx(r):
		return snappedf(principal / float(term_months), 0.01)
	var factor := pow(1.0 + r, term_months)
	return snappedf(principal * r * factor / (factor - 1.0), 0.01)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"principal": principal,
		"balance": balance,
		"annual_rate": annual_rate,
		"term_months": term_months,
		"monthly_payment": monthly_payment,
		"originated_day": originated_day,
		"next_due_day": next_due_day,
		"months_remaining": months_remaining,
	}


static func from_dict(data: Dictionary) -> Loan:
	var loan := Loan.new()
	loan.id = String(data.get("id", ""))
	loan.principal = float(data.get("principal", 0.0))
	loan.balance = float(data.get("balance", 0.0))
	loan.annual_rate = float(data.get("annual_rate", 0.12))
	loan.term_months = int(data.get("term_months", 36))
	loan.monthly_payment = float(data.get("monthly_payment", 0.0))
	loan.originated_day = int(data.get("originated_day", 0))
	loan.next_due_day = int(data.get("next_due_day", 0))
	loan.months_remaining = int(data.get("months_remaining", 0))
	return loan
