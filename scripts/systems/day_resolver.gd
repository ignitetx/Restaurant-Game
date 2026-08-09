class_name DayResolver
extends RefCounted

const BASE_DEMAND := 18.0
const WAITER_TABLE_FACTOR := 1.5


static func advance_day(business: Business, catalog: Node) -> Dictionary:
	var report := {
		"day_started": business.current_day,
		"events": [],
		"location_reports": {},
	}

	business.current_day += 1
	var day := business.current_day
	report["day"] = day
	report["weekday"] = business.weekday_name()

	_progress_buildouts(business, report)
	_receive_deliveries(business, catalog, report)
	_create_calendar_payables(business, catalog, report)

	for location in business.locations:
		var spoil_report := InventorySystem.spoil(location, day)
		var loc_report := {
			"location_id": location.id,
			"location_name": location.display_name,
			"is_open": location.is_open,
			"spoiled_value": spoil_report["spoiled_value"],
			"customers": 0,
			"demand": 0,
			"served": 0,
			"unserved_ingredients": 0,
			"revenue": 0.0,
			"cook_ticks_used": 0,
			"cook_ticks_available": 0,
			"stockouts": 0,
			"popularity": location.popularity,
			"served_by_recipe": {},
			"unavailable_recipes": [],
		}
		if location.can_operate():
			_resolve_service(business, location, catalog, loc_report)
		loc_report["customers"] = int(loc_report["demand"])
		location.last_day_report = loc_report
		report["location_reports"][location.id] = loc_report

	_age_payables_and_credit(business, report)
	_handle_payroll_consequences(business, report)
	_handle_evictions(business, catalog, report)

	report["cash"] = business.cash
	report["credit_score"] = business.credit_score
	report["summary"] = _build_day_summary(business, catalog, report)
	return report


static func _build_day_summary(business: Business, catalog: Node, report: Dictionary) -> Dictionary:
	var weekly_payroll := 0.0
	var monthly_rent := 0.0
	for location in business.locations:
		for employee in location.staff:
			if employee.is_owner:
				continue
			weekly_payroll += employee.weekly_wage
		var facility: FacilityDef = catalog.get_facility(location.facility_id)
		if facility:
			monthly_rent += facility.monthly_rent
	var payables_total := 0.0
	var past_due_total := 0.0
	for payable in business.open_payables():
		payables_total += payable.amount
		if payable.status == Payable.Status.PAST_DUE:
			past_due_total += payable.amount
	var daily_payroll := weekly_payroll / 7.0
	var daily_rent := monthly_rent / 30.0
	return {
		"completed_day": int(report.get("day", business.current_day)),
		"weekday": String(report.get("weekday", business.weekday_name())),
		"projected_daily_payroll": snappedf(daily_payroll, 0.01),
		"projected_daily_rent": snappedf(daily_rent, 0.01),
		"projected_daily_expenses": snappedf(daily_payroll + daily_rent, 0.01),
		"payables_total": snappedf(payables_total, 0.01),
		"past_due_total": snappedf(past_due_total, 0.01),
	}


static func _progress_buildouts(business: Business, report: Dictionary) -> void:
	for location in business.locations:
		if location.buildout_days_remaining > 0:
			location.buildout_days_remaining -= 1
			if location.buildout_days_remaining == 0:
				report["events"].append("%s buildout complete." % location.display_name)


static func _receive_deliveries(business: Business, catalog: Node, report: Dictionary) -> void:
	var remaining: Array = []
	for delivery in business.pending_deliveries:
		if delivery.arrives_day > business.current_day:
			remaining.append(delivery)
			continue
		var location: LocationState = business.get_location(delivery.location_id)
		if location == null:
			continue
		var ingredient: IngredientDef = catalog.get_ingredient(delivery.ingredient_id)
		var lot := IngredientLot.new()
		lot.ingredient_id = delivery.ingredient_id
		lot.qty = delivery.qty
		lot.unit_cost = delivery.unit_cost
		lot.received_day = business.current_day
		lot.expires_day = business.current_day + (ingredient.spoil_days if ingredient else 14)
		InventorySystem.add_lot(location, lot)
		report["events"].append(
			"Delivery arrived at %s: %s x%s" % [location.display_name, delivery.ingredient_id, str(delivery.qty)]
		)
	business.pending_deliveries = remaining


static func _create_calendar_payables(business: Business, catalog: Node, report: Dictionary) -> void:
	# Payroll every Friday (weekday index 4), due next Friday.
	if business.weekday_index() == 4:
		var payroll_total := 0.0
		for location in business.locations:
			for employee in location.staff:
				if employee.is_owner:
					continue
				payroll_total += employee.weekly_wage
		if payroll_total > 0.0:
			var payable := Payable.new()
			payable.id = business.make_id("payable")
			payable.type = Payable.Type.PAYROLL
			payable.amount = snappedf(payroll_total, 0.01)
			payable.created_day = business.current_day
			payable.due_day = business.current_day + 7
			payable.description = "Weekly payroll"
			business.payables.append(payable)
			report["events"].append("Payroll payable created: $%.2f" % payable.amount)

	# Monthly rent on each 30-day boundary after day 1 (day 31, 61, ...).
	if business.current_day > 1 and (business.current_day - 1) % 30 == 0:
		for location in business.locations:
			var facility: FacilityDef = catalog.get_facility(location.facility_id)
			if facility == null:
				continue
			var payable := Payable.new()
			payable.id = business.make_id("payable")
			payable.type = Payable.Type.RENT
			payable.amount = facility.monthly_rent
			payable.created_day = business.current_day
			payable.due_day = business.current_day + 5
			payable.location_id = location.id
			payable.description = "Rent: %s" % location.display_name
			business.payables.append(payable)
			report["events"].append("Rent payable created for %s: $%.2f" % [location.display_name, payable.amount])

	# Monthly loan payments.
	for loan in business.loans:
		if loan.months_remaining <= 0 or loan.balance <= 0.0:
			continue
		if business.current_day < loan.next_due_day:
			continue
		var payment := minf(loan.monthly_payment, loan.balance)
		var payable := Payable.new()
		payable.id = business.make_id("payable")
		payable.type = Payable.Type.LOAN
		payable.amount = snappedf(payment, 0.01)
		payable.created_day = business.current_day
		payable.due_day = business.current_day + 5
		payable.description = "Loan payment (%s)" % loan.id
		payable.meta = {"loan_id": loan.id}
		business.payables.append(payable)
		loan.months_remaining = max(0, loan.months_remaining - 1)
		loan.next_due_day = business.current_day + 30
		report["events"].append("Loan payable created: $%.2f" % payable.amount)


static func _resolve_service(business: Business, location: LocationState, catalog: Node, loc_report: Dictionary) -> void:
	var facility: FacilityDef = catalog.get_facility(location.facility_id)
	if facility == null:
		return

	var cook_ticks := 0
	var waiter_capacity := 0
	var hired_cooks := 0
	for employee in location.staff:
		cook_ticks += employee.daily_cook_ticks()
		waiter_capacity += employee.daily_waiter_capacity()
		if employee.role == Employee.Role.COOK and not employee.is_owner:
			hired_cooks += 1
	# Kitchen capacity limits hired cooks; owner always works.
	if hired_cooks > facility.kitchen_capacity:
		# Soft cap: scale non-owner cook ticks.
		var scale := float(facility.kitchen_capacity) / float(hired_cooks)
		cook_ticks = 0
		for employee in location.staff:
			if employee.role != Employee.Role.COOK:
				continue
			var ticks: int = int(employee.daily_cook_ticks())
			if employee.is_owner:
				cook_ticks += ticks
			else:
				cook_ticks += int(round(float(ticks) * scale))

	var table_cap := int(round(facility.table_count * WAITER_TABLE_FACTOR))
	var service_cap := mini(waiter_capacity + 5, table_cap)

	var demand := int(round(BASE_DEMAND * (location.popularity / 50.0) * facility.storefront_value))
	demand = max(0, demand)
	loc_report["demand"] = demand
	loc_report["cook_ticks_available"] = cook_ticks

	var available_menu: Array = []
	for recipe_id in business.menu.keys():
		var item: MenuItemState = business.menu[recipe_id]
		if not item.unlocked:
			continue
		var recipe: RecipeDef = catalog.get_recipe(recipe_id)
		if recipe == null:
			continue
		if InventorySystem.can_make(location, recipe):
			available_menu.append({"item": item, "recipe": recipe})
		else:
			loc_report["stockouts"] += 1
			var unavailable: Array = loc_report["unavailable_recipes"]
			if recipe_id not in unavailable:
				unavailable.append(recipe_id)

	if available_menu.is_empty() or demand <= 0 or cook_ticks <= 0 or service_cap <= 0:
		if demand > 0 and available_menu.is_empty():
			loc_report["unserved_ingredients"] = demand
		location.popularity = clampf(location.popularity - 2.5, 1.0, 100.0)
		loc_report["popularity"] = location.popularity
		return

	var total_weight := 0.0
	for entry in available_menu:
		total_weight += entry["item"].effective_popularity(entry["recipe"].base_popularity)

	var served := 0
	var revenue := 0.0
	var ticks_used := 0
	var popularity_hits := 0.0
	var attempts := mini(demand, service_cap)

	for _i in range(attempts):
		if ticks_used >= cook_ticks:
			break
		var pick = _weighted_pick(available_menu, total_weight)
		if pick == null:
			break
		var recipe: RecipeDef = pick["recipe"]
		var item: MenuItemState = pick["item"]
		if ticks_used + recipe.cook_ticks > cook_ticks:
			continue
		if not InventorySystem.can_make(location, recipe):
			loc_report["stockouts"] += 1
			loc_report["unserved_ingredients"] += 1
			# Rebuild available menu weights.
			available_menu = available_menu.filter(func(entry): return InventorySystem.can_make(location, entry["recipe"]))
			total_weight = 0.0
			for entry in available_menu:
				total_weight += entry["item"].effective_popularity(entry["recipe"].base_popularity)
			if available_menu.is_empty():
				var already := int(loc_report["unserved_ingredients"])
				loc_report["unserved_ingredients"] = already + maxi(0, attempts - served - already)
				break
			continue
		InventorySystem.consume(location, recipe)
		ticks_used += recipe.cook_ticks
		served += 1
		revenue += item.price
		item.times_sold += 1
		var by_recipe: Dictionary = loc_report["served_by_recipe"]
		by_recipe[recipe.id] = int(by_recipe.get(recipe.id, 0)) + 1
		popularity_hits += item.effective_popularity(recipe.base_popularity)

	business.cash = snappedf(business.cash + revenue, 0.01)
	loc_report["served"] = served
	loc_report["revenue"] = snappedf(revenue, 0.01)
	loc_report["cook_ticks_used"] = ticks_used

	# Popularity: service rate, dish quality, stockouts.
	var service_ratio := 0.0 if demand == 0 else float(served) / float(demand)
	var dish_score := 50.0
	if served > 0:
		dish_score = popularity_hits / float(served)
	var delta := (service_ratio - 0.75) * 4.0 + (dish_score - 50.0) * 0.04 - float(loc_report["stockouts"]) * 0.15
	location.popularity = clampf(location.popularity + delta, 1.0, 100.0)
	loc_report["popularity"] = location.popularity


static func _weighted_pick(entries: Array, total_weight: float):
	if entries.is_empty() or total_weight <= 0.0:
		return null
	var roll := randf() * total_weight
	var acc := 0.0
	for entry in entries:
		acc += entry["item"].effective_popularity(entry["recipe"].base_popularity)
		if roll <= acc:
			return entry
	return entries.back()


static func _age_payables_and_credit(business: Business, report: Dictionary) -> void:
	var penalty := 0
	for payable in business.payables:
		if payable.status == Payable.Status.PAID:
			continue
		payable.refresh_status(business.current_day)
		var late: int = int(payable.days_past_due(business.current_day))
		if late <= 0:
			continue
		penalty += mini(5, 1 + int(late / 7))
		if payable.type == Payable.Type.RENT and late > 0 and (late % 30) == 1:
			var location: LocationState = business.get_location(payable.location_id)
			if location:
				location.rent_months_past_due += 1
	if penalty > 0:
		business.credit_score = max(300, business.credit_score - penalty)
		report["events"].append("Credit impacted by past-due payables (-%d)." % penalty)


static func _handle_payroll_consequences(business: Business, report: Dictionary) -> void:
	var overdue_payroll := false
	for payable in business.payables:
		if payable.type == Payable.Type.PAYROLL and payable.status == Payable.Status.PAST_DUE:
			overdue_payroll = true
			break
	if overdue_payroll:
		business.late_payroll_weeks += 1
	else:
		business.late_payroll_weeks = max(0, business.late_payroll_weeks - 1)

	if business.late_payroll_weeks >= 2:
		for location in business.locations:
			var kept: Array = []
			for employee in location.staff:
				if employee.is_owner:
					kept.append(employee)
					continue
				if randf() < 0.35:
					report["events"].append("%s quit at %s over late payroll." % [employee.display_name, location.display_name])
				else:
					kept.append(employee)
			location.staff = kept


static func _handle_evictions(business: Business, catalog: Node, report: Dictionary) -> void:
	var kept_locations: Array = []
	for location in business.locations:
		if location.rent_months_past_due >= 3:
			report["events"].append("EVICTED from %s (rent 3 months past due)." % location.display_name)
			if business.active_location_id == location.id:
				business.active_location_id = ""
			continue
		kept_locations.append(location)
	business.locations = kept_locations
	if business.active_location_id == "" and not business.locations.is_empty():
		business.active_location_id = business.locations[0].id
	# catalog unused for now; reserved for re-rent eligibility checks.
	var _unused = catalog
