extends Node

signal state_changed
signal day_advanced(report: Dictionary)
signal message_emitted(text: String)

const SAVE_PATH := "user://restaurant_save.json"

var business: Business = Business.new()
var last_day_report: Dictionary = {}
var custom_recipe_defs: Array = []
var day_ledger: Dictionary = {
	"starting_cash": 0.0,
	"loans_funded": 0.0,
	"income": 0.0,
	"buildout_cost": 0.0,
	"payables_paid": 0.0,
}


func _ready() -> void:
	randomize()


func _reset_day_ledger(starting_cash: float) -> void:
	day_ledger = {
		"starting_cash": snappedf(starting_cash, 0.01),
		"loans_funded": 0.0,
		"income": 0.0,
		"buildout_cost": 0.0,
		"payables_paid": 0.0,
	}


func _record_loan_funded(amount: float) -> void:
	day_ledger["loans_funded"] = snappedf(float(day_ledger.get("loans_funded", 0.0)) + amount, 0.01)


func _record_buildout(amount: float) -> void:
	day_ledger["buildout_cost"] = snappedf(float(day_ledger.get("buildout_cost", 0.0)) + amount, 0.01)


func _record_payable_paid(amount: float) -> void:
	day_ledger["payables_paid"] = snappedf(float(day_ledger.get("payables_paid", 0.0)) + amount, 0.01)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	if not business.game_started:
		return false
	var payload := {
		"version": 1,
		"business": business.to_dict(),
		"custom_recipes": custom_recipe_defs.duplicate(true),
		"last_day_report": last_day_report.duplicate(true),
		"day_ledger": day_ledger.duplicate(true),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_emit_message("Could not save game.")
		return false
	file.store_string(JSON.stringify(payload))
	_emit_message("Game saved.")
	return true


func load_game() -> bool:
	if not has_save():
		_emit_message("No saved restaurant found.")
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		_emit_message("Could not open save file.")
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		_emit_message("Save file is corrupted.")
		return false
	custom_recipe_defs = parsed.get("custom_recipes", []).duplicate(true)
	for recipe_data in custom_recipe_defs:
		if typeof(recipe_data) != TYPE_DICTIONARY:
			continue
		var def := RecipeDef.from_dict(recipe_data)
		Catalog.recipes[def.id] = def
	business = Business.from_dict(parsed.get("business", {}))
	last_day_report = parsed.get("last_day_report", {}).duplicate(true)
	day_ledger = parsed.get("day_ledger", {
		"starting_cash": business.cash,
		"loans_funded": 0.0,
		"income": 0.0,
		"buildout_cost": 0.0,
		"payables_paid": 0.0,
	}).duplicate(true)
	_emit_message("Welcome back to %s." % business.restaurant_name)
	state_changed.emit()
	return true


func return_to_title(save_first: bool = true) -> void:
	if save_first and business.game_started:
		save_game()
	business = Business.new()
	last_day_report = {}
	custom_recipe_defs.clear()
	_reset_day_ledger(0.0)
	state_changed.emit()


func new_game(restaurant_name: String, color_theme_id: String, logo_id: String) -> void:
	custom_recipe_defs.clear()
	business = Business.new()
	business.restaurant_name = restaurant_name.strip_edges()
	if business.restaurant_name.is_empty():
		business.restaurant_name = "Untitled Restaurant"
	business.color_theme_id = color_theme_id
	business.logo_id = logo_id
	business.credit_score = 700
	business.current_day = 1
	business.game_started = true
	business.setup_complete = false

	_reset_day_ledger(0.0)
	var loan := Loan.create_amortized(business.make_id("loan"), 100000.0, 0.12, 36, business.current_day)
	business.loans.append(loan)
	business.cash = 100000.0
	_record_loan_funded(100000.0)

	for recipe in Catalog.starter_recipes():
		var item := MenuItemState.new()
		item.recipe_id = recipe.id
		item.price = recipe.default_price
		item.unlocked = true
		item.source = "starter"
		business.menu[recipe.id] = item

	_emit_message("New game started with a $100,000 loan. Choose a location and begin buildout.")
	save_game()
	state_changed.emit()


func lease_location(facility_id: String) -> bool:
	var facility: FacilityDef = Catalog.get_facility(facility_id)
	if facility == null:
		_emit_message("Unknown facility.")
		return false
	if business.cash + 0.001 < facility.buildout_cost:
		_emit_message("Not enough cash for buildout ($%.2f)." % facility.buildout_cost)
		return false

	business.cash = snappedf(business.cash - facility.buildout_cost, 0.01)
	_record_buildout(facility.buildout_cost)
	var location := LocationState.new()
	location.id = business.make_id("loc")
	location.facility_id = facility.id
	location.display_name = facility.name
	location.is_open = false
	location.buildout_days_remaining = facility.buildout_days
	location.popularity = 50.0
	location.staff = [
		Employee.make_owner_cook(location.id),
		Employee.make_owner_waiter(location.id),
	]
	business.locations.append(location)
	business.active_location_id = location.id
	_emit_message(
		"Leased %s. Buildout will take %d days. Rent $%.2f/month."
		% [facility.name, facility.buildout_days, facility.monthly_rent]
	)
	state_changed.emit()
	return true


func set_active_location(location_id: String) -> void:
	if business.get_location(location_id) == null:
		return
	business.active_location_id = location_id
	state_changed.emit()


func set_location_open(location_id: String, open: bool) -> bool:
	var location := business.get_location(location_id)
	if location == null:
		return false
	if open and not location.is_buildout_complete():
		_emit_message("Cannot open until buildout is finished.")
		return false
	if open:
		# Require at least one unlocked recipe with some stock potential; soft check.
		var has_menu := false
		for recipe_id in business.menu.keys():
			if business.menu[recipe_id].unlocked:
				has_menu = true
				break
		if not has_menu:
			_emit_message("Unlock at least one menu item before opening.")
			return false
	location.is_open = open
	if open:
		business.setup_complete = true
		_emit_message("%s is now OPEN." % location.display_name)
	else:
		_emit_message("%s is now CLOSED." % location.display_name)
	state_changed.emit()
	return true


func set_menu_price(recipe_id: String, price: float) -> void:
	if not business.menu.has(recipe_id):
		return
	business.menu[recipe_id].price = snappedf(maxf(0.01, price), 0.01)
	state_changed.emit()


func purchase_recipe(recipe_id: String) -> bool:
	var recipe: RecipeDef = Catalog.get_recipe(recipe_id)
	if recipe == null:
		return false
	if business.menu.has(recipe_id) and business.menu[recipe_id].unlocked:
		_emit_message("Recipe already owned.")
		return false
	if business.cash + 0.001 < recipe.purchase_cost:
		_emit_message("Not enough cash to buy recipe.")
		return false
	business.cash = snappedf(business.cash - recipe.purchase_cost, 0.01)
	var item := MenuItemState.new()
	item.recipe_id = recipe.id
	item.price = recipe.default_price
	item.unlocked = true
	item.source = "purchased"
	business.menu[recipe.id] = item
	_emit_message("Purchased recipe: %s" % recipe.name)
	state_changed.emit()
	return true


func create_recipe(name: String, components: Array, cook_ticks: int, price: float) -> bool:
	if components.is_empty():
		_emit_message("A recipe needs ingredients.")
		return false
	var recipe_id := business.make_id("custom_recipe")
	# Runtime-only recipe registered into catalog map for this session.
	var def := RecipeDef.new()
	def.id = recipe_id
	def.name = name.strip_edges()
	if def.name.is_empty():
		def.name = "Custom Dish"
	def.description = "Player-created recipe"
	def.cook_ticks = max(1, cook_ticks)
	def.base_popularity = 40.0 # starts below average
	def.default_price = snappedf(maxf(0.01, price), 0.01)
	def.is_starter = false
	def.components = components.duplicate(true)
	Catalog.recipes[recipe_id] = def
	custom_recipe_defs.append({
		"id": def.id,
		"name": def.name,
		"description": def.description,
		"cook_ticks": def.cook_ticks,
		"base_popularity": def.base_popularity,
		"default_price": def.default_price,
		"is_starter": false,
		"purchase_cost": 0.0,
		"components": def.components.duplicate(true),
	})

	var item := MenuItemState.new()
	item.recipe_id = recipe_id
	item.price = def.default_price
	item.unlocked = true
	item.source = "created"
	item.observed_popularity = 40.0
	business.menu[recipe_id] = item
	_emit_message("Created new recipe: %s" % def.name)
	save_game()
	state_changed.emit()
	return true


func teach_recipe_from_cook(location_id: String, employee_id: String, recipe_id: String) -> bool:
	var location := business.get_location(location_id)
	if location == null:
		return false
	var cook: Employee = null
	for employee in location.staff:
		if employee.id == employee_id and employee.role == Employee.Role.COOK:
			cook = employee
			break
	if cook == null:
		_emit_message("Cook not found.")
		return false
	if recipe_id not in cook.teachable_recipes:
		_emit_message("That cook cannot teach this recipe.")
		return false
	if business.menu.has(recipe_id) and business.menu[recipe_id].unlocked:
		_emit_message("Recipe already known.")
		return false
	var recipe: RecipeDef = Catalog.get_recipe(recipe_id)
	if recipe == null:
		return false
	var item := MenuItemState.new()
	item.recipe_id = recipe.id
	item.price = recipe.default_price
	item.unlocked = true
	item.source = "cook_taught"
	business.menu[recipe.id] = item
	_emit_message("%s taught you %s." % [cook.display_name, recipe.name])
	state_changed.emit()
	return true



func menu_ingredients() -> Array:
	var ids: Dictionary = {}
	for recipe_id in business.menu.keys():
		var item: MenuItemState = business.menu[recipe_id]
		if not item.unlocked:
			continue
		var recipe: RecipeDef = Catalog.get_recipe(recipe_id)
		if recipe == null:
			continue
		for component in recipe.components:
			ids[String(component["ingredient_id"])] = true
	var result: Array = []
	for ingredient_id in ids.keys():
		var ingredient: IngredientDef = Catalog.get_ingredient(ingredient_id)
		if ingredient:
			result.append(ingredient)
	result.sort_custom(func(a, b): return a.name < b.name)
	return result


func order_vendors() -> Array:
	# Keep the order board to 2-3 places the player can actually use.
	var vendors := Catalog.available_suppliers(business.credit_score)
	if vendors.size() > 3:
		vendors = vendors.slice(0, 3)
	return vendors


func volume_tier_for_qty(qty: float) -> Dictionary:
	var q := int(round(qty))
	if q <= 20:
		return {"label": "1-20", "min_qty": 1, "max_qty": 20, "mult": 1.0}
	if q <= 50:
		return {"label": "21-50", "min_qty": 21, "max_qty": 50, "mult": 0.92}
	if q <= 100:
		return {"label": "51-100", "min_qty": 51, "max_qty": 100, "mult": 0.85}
	if q <= 200:
		return {"label": "101-200", "min_qty": 101, "max_qty": 200, "mult": 0.78}
	return {"label": "201+", "min_qty": 201, "max_qty": 9999, "mult": 0.72}


func volume_tiers() -> Array:
	return [
		{"label": "1-20", "min_qty": 1, "max_qty": 20, "mult": 1.0},
		{"label": "21-50", "min_qty": 21, "max_qty": 50, "mult": 0.92},
		{"label": "51-100", "min_qty": 51, "max_qty": 100, "mult": 0.85},
		{"label": "101-200", "min_qty": 101, "max_qty": 200, "mult": 0.78},
		{"label": "201+", "min_qty": 201, "max_qty": 9999, "mult": 0.72},
	]


func quote_ingredient_order(supplier_id: String, ingredient_id: String, qty: float) -> Dictionary:
	var supplier: SupplierDef = Catalog.get_supplier(supplier_id)
	var ingredient: IngredientDef = Catalog.get_ingredient(ingredient_id)
	if supplier == null or ingredient == null:
		return {}
	qty = clampf(qty, 1.0, 9999.0)
	var tier := volume_tier_for_qty(qty)
	var unit_cost := snappedf(ingredient.catalog_unit_cost * supplier.price_multiplier * float(tier["mult"]), 0.01)
	var total := snappedf(unit_cost * qty, 0.01)
	var tier_rows: Array = []
	for row in volume_tiers():
		var tier_unit := snappedf(ingredient.catalog_unit_cost * supplier.price_multiplier * float(row["mult"]), 0.01)
		tier_rows.append({
			"label": row["label"],
			"unit_cost": tier_unit,
			"active": row["label"] == tier["label"],
		})
	return {
		"supplier_id": supplier.id,
		"supplier_name": supplier.name,
		"ingredient_id": ingredient.id,
		"ingredient_name": ingredient.name,
		"unit": ingredient.unit,
		"qty": qty,
		"unit_cost": unit_cost,
		"total": total,
		"term_days": supplier.term_days,
		"tier_label": String(tier["label"]),
		"tier_rows": tier_rows,
		"arrives_in_days": clampi(int(round(float(supplier.term_days) / 5.0)), 1, 3),
	}



func pending_ordered_qty(location_id: String, ingredient_id: String) -> float:
	var total := 0.0
	for delivery in business.pending_deliveries:
		if delivery.location_id == location_id and delivery.ingredient_id == ingredient_id:
			total += float(delivery.qty)
	return total


func order_ingredients(location_id: String, supplier_id: String, ingredient_id: String, qty: float) -> bool:
	var location := business.get_location(location_id)
	var supplier: SupplierDef = Catalog.get_supplier(supplier_id)
	var ingredient: IngredientDef = Catalog.get_ingredient(ingredient_id)
	if location == null or supplier == null or ingredient == null:
		return false
	if not supplier.accepts_credit(business.credit_score):
		_emit_message("%s refused the order (credit too low)." % supplier.name)
		return false
	var quote := quote_ingredient_order(supplier_id, ingredient_id, qty)
	if quote.is_empty():
		return false
	var unit_cost := float(quote["unit_cost"])
	var total := float(quote["total"])
	qty = float(quote["qty"])

	var line := {
		"ingredient_id": ingredient.id,
		"ingredient_name": ingredient.name,
		"qty": qty,
		"unit_cost": unit_cost,
		"total": total,
		"tier_label": String(quote["tier_label"]),
	}
	var payable := _find_open_ingredient_payable(location.id, supplier.id)
	if payable == null:
		payable = Payable.new()
		payable.id = business.make_id("payable")
		payable.type = Payable.Type.INGREDIENTS
		payable.amount = total
		payable.created_day = business.current_day
		payable.due_day = business.current_day + int(quote["term_days"])
		payable.location_id = location.id
		payable.meta = {
			"supplier_id": supplier.id,
			"lines": [line],
		}
		payable.description = _ingredient_payable_description(supplier.name, payable.meta["lines"])
		business.payables.append(payable)
	else:
		var lines: Array = _ingredient_payable_lines(payable)
		lines.append(line)
		payable.meta["supplier_id"] = supplier.id
		payable.meta["lines"] = lines
		payable.amount = snappedf(payable.amount + total, 0.01)
		payable.description = _ingredient_payable_description(supplier.name, lines)

	var delivery := PendingDelivery.new()
	delivery.id = business.make_id("delivery")
	delivery.location_id = location.id
	delivery.supplier_id = supplier.id
	delivery.ingredient_id = ingredient.id
	delivery.qty = qty
	delivery.unit_cost = unit_cost
	delivery.arrives_day = business.current_day + int(quote["arrives_in_days"])
	business.pending_deliveries.append(delivery)

	_emit_message(
		"Ordered %s x%.0f from %s ($%.2f, arrives in %d days). Payable total: $%.2f."
		% [ingredient.name, qty, supplier.name, total, int(quote["arrives_in_days"]), payable.amount]
	)
	state_changed.emit()
	return true


func _find_open_ingredient_payable(location_id: String, supplier_id: String) -> Payable:
	for payable in business.payables:
		if payable.status == Payable.Status.PAID:
			continue
		if payable.type != Payable.Type.INGREDIENTS:
			continue
		if payable.location_id != location_id:
			continue
		if String(payable.meta.get("supplier_id", "")) != supplier_id:
			continue
		return payable
	return null


func _ingredient_payable_lines(payable: Payable) -> Array:
	var lines: Array = []
	if payable.meta.has("lines") and payable.meta["lines"] is Array:
		for entry in payable.meta["lines"]:
			if entry is Dictionary:
				lines.append((entry as Dictionary).duplicate(true))
		return lines
	# Legacy single-line payables created before vendor grouping.
	if payable.meta.has("ingredient_id"):
		lines.append({
			"ingredient_id": String(payable.meta.get("ingredient_id", "")),
			"ingredient_name": String(payable.meta.get("ingredient_name", "")),
			"qty": float(payable.meta.get("qty", 0.0)),
			"unit_cost": float(payable.meta.get("unit_cost", 0.0)),
			"total": float(payable.meta.get("total", payable.amount)),
			"tier_label": String(payable.meta.get("tier_label", "")),
		})
	return lines


func _ingredient_payable_description(supplier_name: String, lines: Array) -> String:
	var count := lines.size()
	if count <= 1:
		var name := supplier_name
		if count == 1 and lines[0] is Dictionary:
			var line_name := String((lines[0] as Dictionary).get("ingredient_name", ""))
			if not line_name.is_empty():
				return "%s order from %s" % [line_name, supplier_name]
		return "Ingredient order from %s" % supplier_name
	return "Ingredient order from %s (%d items)" % [supplier_name, count]


func hire_employee(location_id: String, role: Employee.Role, skill: int, weekly_wage: float, display_name: String = "", teachable: Array[String] = []) -> bool:
	var location := business.get_location(location_id)
	if location == null:
		return false
	if not _applicants_available():
		_emit_message("No applicants available (popularity/credit too low).")
		return false
	var facility: FacilityDef = Catalog.get_facility(location.facility_id)
	if role == Employee.Role.COOK and facility and location.cook_count_excluding_owner() >= facility.kitchen_capacity:
		_emit_message("Kitchen is at capacity.")
		return false

	var employee := Employee.new()
	employee.id = business.make_id("emp")
	employee.display_name = display_name if not display_name.is_empty() else _random_name(role)
	employee.role = role
	employee.skill = clampi(skill, 20, 100)
	employee.weekly_wage = snappedf(weekly_wage, 0.01)
	employee.location_id = location.id
	employee.hired_week = business.week_number()
	employee.teachable_recipes = teachable.duplicate()
	location.staff.append(employee)
	_emit_message("Hired %s (%s, skill %d, $%.2f/wk)." % [employee.display_name, employee.role_name(), employee.skill, employee.weekly_wage])
	state_changed.emit()
	return true


func generate_applicants(location_id: String) -> Array:
	var location := business.get_location(location_id)
	if location == null or not _applicants_available():
		return []
	var quality_bonus := int(round((location.popularity - 50.0) * 0.3 + (business.credit_score - 650) * 0.05))
	var count := clampi(1 + int(location.popularity / 25.0) + int((business.credit_score - 550) / 80.0), 0, 6)
	var applicants: Array = []
	for i in count:
		var role := Employee.Role.COOK if randf() < 0.5 else Employee.Role.WAITER
		var skill := clampi(35 + quality_bonus + randi_range(-10, 20), 25, 95)
		var wage := snappedf(300.0 + skill * 8.0 + randf_range(-40, 60), 1.0)
		var teachable: Array[String] = []
		if role == Employee.Role.COOK and randf() < 0.45:
			var pool := Catalog.purchasable_recipes()
			if not pool.is_empty():
				teachable.append(pool[randi() % pool.size()].id)
		applicants.append({
			"role": role,
			"skill": skill,
			"weekly_wage": wage,
			"display_name": _random_name(role),
			"teachable_recipes": teachable,
		})
	return applicants


func pay_payable(payable_id: String) -> bool:
	var payable: Payable = null
	for item in business.payables:
		if item.id == payable_id:
			payable = item
			break
	if payable == null or payable.status == Payable.Status.PAID:
		return false
	if business.cash + 0.001 < payable.amount:
		_emit_message("Not enough cash to pay this payable.")
		return false
	business.cash = snappedf(business.cash - payable.amount, 0.01)
	_record_payable_paid(payable.amount)
	payable.status = Payable.Status.PAID

	if payable.type == Payable.Type.LOAN:
		var loan_id := String(payable.meta.get("loan_id", ""))
		for loan in business.loans:
			if loan.id == loan_id:
				loan.balance = snappedf(maxf(0.0, loan.balance - payable.amount), 0.01)
				break
	if payable.type == Payable.Type.RENT:
		var location := business.get_location(payable.location_id)
		if location:
			location.rent_months_past_due = max(0, location.rent_months_past_due - 1)

	# Small credit recovery for on-time / catch-up payments.
	if payable.due_day >= business.current_day:
		business.credit_score = mini(850, business.credit_score + 1)
	_emit_message("Paid %s ($%.2f)." % [payable.description, payable.amount])
	state_changed.emit()
	return true


func advance_day() -> Dictionary:
	if not business.game_started:
		_emit_message("Start a new game first.")
		return {}
	last_day_report = DayResolver.advance_day(business, Catalog)
	var income_total := 0.0
	for loc_id in last_day_report.get("location_reports", {}).keys():
		var lr: Dictionary = last_day_report["location_reports"][loc_id]
		income_total += float(lr.get("revenue", 0.0))
	day_ledger["income"] = snappedf(income_total, 0.01)
	last_day_report["cashflow"] = {
		"starting_cash": float(day_ledger.get("starting_cash", 0.0)),
		"loans_funded": float(day_ledger.get("loans_funded", 0.0)),
		"income": float(day_ledger.get("income", 0.0)),
		"buildout_cost": float(day_ledger.get("buildout_cost", 0.0)),
		"payables_paid": float(day_ledger.get("payables_paid", 0.0)),
		"ending_cash": snappedf(business.cash, 0.01),
	}
	_update_recent_recipe_sales(last_day_report)
	last_day_report["stock_alerts"] = build_stock_alerts()
	day_advanced.emit(last_day_report)
	_reset_day_ledger(business.cash)
	save_game()
	state_changed.emit()
	return last_day_report



func _update_recent_recipe_sales(report: Dictionary) -> void:
	var sold_today: Dictionary = {}
	for loc_id in report.get("location_reports", {}).keys():
		var lr: Dictionary = report["location_reports"][loc_id]
		var by_recipe: Dictionary = lr.get("served_by_recipe", {})
		for recipe_id in by_recipe.keys():
			var key := String(recipe_id)
			sold_today[key] = int(sold_today.get(key, 0)) + int(by_recipe[recipe_id])
	for recipe_id in business.menu.keys():
		var item: MenuItemState = business.menu[recipe_id]
		if not item.unlocked:
			continue
		var count := int(sold_today.get(String(recipe_id), 0))
		item.recent_daily_sold.append(count)
		while item.recent_daily_sold.size() > 2:
			item.recent_daily_sold.remove_at(0)


func recipe_two_day_servings(recipe_id: String) -> int:
	if not business.menu.has(recipe_id):
		return 0
	var item: MenuItemState = business.menu[recipe_id]
	var total := 0
	for entry in item.recent_daily_sold:
		total += int(entry)
	# If we only have one day of history, project a second similar day.
	if item.recent_daily_sold.size() == 1:
		total *= 2
	return total


func build_stock_alerts() -> Dictionary:
	var low_items: Array = []
	var unavailable_items: Array = []
	for location in business.locations:
		for recipe_id in business.menu.keys():
			var item: MenuItemState = business.menu[recipe_id]
			if not item.unlocked:
				continue
			var recipe: RecipeDef = Catalog.get_recipe(recipe_id)
			if recipe == null:
				continue
			if not InventorySystem.can_make(location, recipe, 1):
				unavailable_items.append({
					"location_id": location.id,
					"location_name": location.display_name,
					"recipe_id": recipe.id,
					"recipe_name": recipe.name,
				})
				continue
			var servings := recipe_two_day_servings(recipe.id)
			if servings <= 0:
				continue
			var missing: Array = []
			for component in recipe.components:
				var ingredient_id := String(component.get("ingredient_id", ""))
				var need := float(component.get("qty", 0.0)) * float(servings)
				var on_hand: float = location.stock_qty(ingredient_id)
				if on_hand + 0.001 < need:
					var ingredient: IngredientDef = Catalog.get_ingredient(ingredient_id)
					missing.append({
						"ingredient_id": ingredient_id,
						"ingredient_name": ingredient.name if ingredient else ingredient_id,
						"unit": ingredient.unit if ingredient else "",
						"on_hand": snappedf(on_hand, 0.1),
						"need_for_2_days": snappedf(need, 0.1),
					})
			if not missing.is_empty():
				low_items.append({
					"location_id": location.id,
					"location_name": location.display_name,
					"recipe_id": recipe.id,
					"recipe_name": recipe.name,
					"servings_2_days": servings,
					"missing": missing,
				})
	return {
		"low": low_items,
		"unavailable": unavailable_items,
	}


func finance_summary() -> Dictionary:
	var open_payables_total := 0.0
	var payroll_due := 0.0
	var rent_due := 0.0
	var ingredient_due := 0.0
	var loan_due := 0.0
	for payable in business.open_payables():
		open_payables_total += payable.amount
		match payable.type:
			Payable.Type.PAYROLL:
				payroll_due += payable.amount
			Payable.Type.RENT:
				rent_due += payable.amount
			Payable.Type.INGREDIENTS:
				ingredient_due += payable.amount
			Payable.Type.LOAN:
				loan_due += payable.amount
	var loan_balance := 0.0
	var next_loan_payment := 0.0
	for loan in business.loans:
		loan_balance += loan.balance
		if loan.months_remaining > 0:
			next_loan_payment += loan.monthly_payment
	return {
		"cash": business.cash,
		"credit_score": business.credit_score,
		"open_payables_total": snappedf(open_payables_total, 0.01),
		"payroll_due": snappedf(payroll_due, 0.01),
		"rent_due": snappedf(rent_due, 0.01),
		"ingredient_due": snappedf(ingredient_due, 0.01),
		"loan_due": snappedf(loan_due, 0.01),
		"loan_balance": snappedf(loan_balance, 0.01),
		"next_loan_payment": snappedf(next_loan_payment, 0.01),
	}


func menu_economics(location_id: String = "") -> Array:
	var location := business.get_location(location_id) if location_id != "" else business.get_active_location()
	var rows: Array = []
	for recipe_id in business.menu.keys():
		var item: MenuItemState = business.menu[recipe_id]
		if not item.unlocked:
			continue
		var recipe: RecipeDef = Catalog.get_recipe(recipe_id)
		if recipe == null:
			continue
		var avg_cost := recipe.catalog_avg_cost(Catalog)
		if location:
			avg_cost = InventorySystem.recipe_avg_cost(location, recipe, Catalog)
		rows.append({
			"recipe_id": recipe_id,
			"name": recipe.name,
			"avg_cost": avg_cost,
			"price": item.price,
			"profit": snappedf(item.price - avg_cost, 0.01),
			"cook_ticks": recipe.cook_ticks,
			"source": item.source,
			"available": location != null and InventorySystem.can_make(location, recipe),
		})
	return rows


func _applicants_available() -> bool:
	if business.credit_score < 480:
		return false
	if business.late_payroll_weeks >= 3:
		return false
	var location := business.get_active_location()
	if location and location.popularity < 20.0:
		return false
	return true


func _random_name(role: Employee.Role) -> String:
	var firsts := ["Alex", "Sam", "Jordan", "Casey", "Riley", "Morgan", "Quinn", "Avery"]
	var lasts := ["Nguyen", "Patel", "Garcia", "Brooks", "Kim", "Reed", "Diaz", "Cole"]
	return "%s %s" % [firsts[randi() % firsts.size()], lasts[randi() % lasts.size()]]


func _emit_message(text: String) -> void:
	message_emitted.emit(text)
	print("[Game] ", text)
