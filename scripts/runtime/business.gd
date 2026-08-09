class_name Business
extends RefCounted

var restaurant_name: String = "Untitled Restaurant"
var color_theme_id: String = "ember"
var logo_id: String = "fork_circle"
var cash: float = 0.0
var credit_score: int = 700
var current_day: int = 1
var locations: Array = [] # LocationState
var active_location_id: String = ""
var menu: Dictionary = {} # recipe_id -> MenuItemState
var payables: Array = [] # Payable
var loans: Array = [] # Loan
var pending_deliveries: Array = [] # PendingDelivery
var standing_orders: Array = [] # StandingOrder — weekly ingredient schedules
var next_entity_id: int = 1
var late_payroll_weeks: int = 0
var game_started: bool = false
var setup_complete: bool = false


func weekday_index() -> int:
	# Day 1 = Monday.
	return (current_day - 1) % 7


func weekday_name() -> String:
	var names := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
	return names[weekday_index()]


func calendar_parts(for_day: int = -1) -> Dictionary:
	# Day 1 = Monday, 01/05/26.
	var day := current_day if for_day < 1 else for_day
	var y := 2026
	var m := 1
	var d := 5 + (day - 1)
	var days_in_month := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	while true:
		var dim := int(days_in_month[m - 1])
		if y % 4 == 0 and (y % 100 != 0 or y % 400 == 0) and m == 2:
			dim = 29
		if d <= dim:
			break
		d -= dim
		m += 1
		if m > 12:
			m = 1
			y += 1
	var names: Array[String] = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
	var weekday: String = names[(day - 1) % 7]
	return {"year": y, "month": m, "day": d, "weekday": weekday}


func format_calendar_date(for_day: int = -1) -> String:
	var p := calendar_parts(for_day)
	return "%02d/%02d/%02d %s" % [int(p["month"]), int(p["day"]), int(p["year"]) % 100, String(p["weekday"]).to_upper()]


func week_number() -> int:
	return int(ceil(float(current_day) / 7.0))


func month_number() -> int:
	return int(ceil(float(current_day) / 30.0))


func make_id(prefix: String) -> String:
	var id := "%s_%d" % [prefix, next_entity_id]
	next_entity_id += 1
	return id


func get_location(location_id: String) -> LocationState:
	for location in locations:
		if location.id == location_id:
			return location
	return null


func get_active_location() -> LocationState:
	return get_location(active_location_id)


func open_payables() -> Array:
	var result: Array = []
	for payable in payables:
		if payable.status != Payable.Status.PAID:
			result.append(payable)
	return result


func to_dict() -> Dictionary:
	var locations_data: Array = []
	for location in locations:
		locations_data.append(location.to_dict())
	var menu_data: Dictionary = {}
	for recipe_id in menu.keys():
		menu_data[recipe_id] = menu[recipe_id].to_dict()
	var payables_data: Array = []
	for payable in payables:
		payables_data.append(payable.to_dict())
	var loans_data: Array = []
	for loan in loans:
		loans_data.append(loan.to_dict())
	var deliveries_data: Array = []
	for delivery in pending_deliveries:
		deliveries_data.append(delivery.to_dict())
	var standing_data: Array = []
	for order in standing_orders:
		standing_data.append(order.to_dict())
	return {
		"restaurant_name": restaurant_name,
		"color_theme_id": color_theme_id,
		"logo_id": logo_id,
		"cash": cash,
		"credit_score": credit_score,
		"current_day": current_day,
		"locations": locations_data,
		"active_location_id": active_location_id,
		"menu": menu_data,
		"payables": payables_data,
		"loans": loans_data,
		"pending_deliveries": deliveries_data,
		"standing_orders": standing_data,
		"next_entity_id": next_entity_id,
		"late_payroll_weeks": late_payroll_weeks,
		"game_started": game_started,
		"setup_complete": setup_complete,
	}


static func from_dict(data: Dictionary) -> Business:
	var business := Business.new()
	business.restaurant_name = String(data.get("restaurant_name", "Untitled Restaurant"))
	business.color_theme_id = String(data.get("color_theme_id", "ember"))
	business.logo_id = String(data.get("logo_id", "fork_circle"))
	business.cash = float(data.get("cash", 0.0))
	business.credit_score = int(data.get("credit_score", 700))
	business.current_day = int(data.get("current_day", 1))
	business.active_location_id = String(data.get("active_location_id", ""))
	business.next_entity_id = int(data.get("next_entity_id", 1))
	business.late_payroll_weeks = int(data.get("late_payroll_weeks", 0))
	business.game_started = bool(data.get("game_started", false))
	business.setup_complete = bool(data.get("setup_complete", false))
	business.locations.clear()
	for location_data in data.get("locations", []):
		business.locations.append(LocationState.from_dict(location_data))
	business.menu.clear()
	var menu_data: Dictionary = data.get("menu", {})
	for recipe_id in menu_data.keys():
		business.menu[String(recipe_id)] = MenuItemState.from_dict(menu_data[recipe_id])
	business.payables.clear()
	for payable_data in data.get("payables", []):
		business.payables.append(Payable.from_dict(payable_data))
	business.loans.clear()
	for loan_data in data.get("loans", []):
		business.loans.append(Loan.from_dict(loan_data))
	business.pending_deliveries.clear()
	for delivery_data in data.get("pending_deliveries", []):
		business.pending_deliveries.append(PendingDelivery.from_dict(delivery_data))
	business.standing_orders.clear()
	for order_data in data.get("standing_orders", []):
		business.standing_orders.append(StandingOrder.from_dict(order_data))
	return business


func get_standing_order(location_id: String, ingredient_id: String) -> StandingOrder:
	for order in standing_orders:
		if order.location_id == location_id and order.ingredient_id == ingredient_id and order.active:
			return order
	return null


func standing_orders_for(location_id: String) -> Array:
	var result: Array = []
	for order in standing_orders:
		if order.location_id == location_id and order.active:
			result.append(order)
	return result
