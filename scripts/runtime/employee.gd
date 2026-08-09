class_name Employee
extends RefCounted

enum Role { COOK, WAITER }

const OWNER_AVG_SKILL := 50
const OWNER_WEEKLY_WAGE := 0.0

var id: String = ""
var display_name: String = ""
var role: Role = Role.COOK
var skill: int = OWNER_AVG_SKILL
var weekly_wage: float = 0.0
var location_id: String = ""
var hired_week: int = 0
var is_owner: bool = false
## Recipe ids this cook can teach.
var teachable_recipes: Array[String] = []


func role_name() -> String:
	return "Cook" if role == Role.COOK else "Waiter"


func daily_cook_ticks() -> int:
	if role != Role.COOK:
		return 0
	# Relative correlation: skill 50 ~= 100 ticks/day.
	return int(round(skill * 2.0))


func daily_waiter_capacity() -> int:
	if role != Role.WAITER:
		return 0
	# Relative correlation: skill 50 ~= 25 covers/day contribution.
	return int(round(skill * 0.5))


func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"role": int(role),
		"skill": skill,
		"weekly_wage": weekly_wage,
		"location_id": location_id,
		"hired_week": hired_week,
		"is_owner": is_owner,
		"teachable_recipes": teachable_recipes.duplicate(),
	}


static func from_dict(data: Dictionary) -> Employee:
	var employee := Employee.new()
	employee.id = String(data.get("id", ""))
	employee.display_name = String(data.get("display_name", ""))
	employee.role = int(data.get("role", Role.COOK)) as Role
	employee.skill = int(data.get("skill", OWNER_AVG_SKILL))
	employee.weekly_wage = float(data.get("weekly_wage", 0.0))
	employee.location_id = String(data.get("location_id", ""))
	employee.hired_week = int(data.get("hired_week", 0))
	employee.is_owner = bool(data.get("is_owner", false))
	employee.teachable_recipes.clear()
	for recipe_id in data.get("teachable_recipes", []):
		employee.teachable_recipes.append(String(recipe_id))
	return employee


static func make_owner_cook(location_id: String) -> Employee:
	var employee := Employee.new()
	employee.id = "owner_cook_%s" % location_id
	employee.display_name = "Owner (Cook)"
	employee.role = Role.COOK
	employee.skill = OWNER_AVG_SKILL
	employee.weekly_wage = OWNER_WEEKLY_WAGE
	employee.location_id = location_id
	employee.is_owner = true
	return employee


static func make_owner_waiter(location_id: String) -> Employee:
	var employee := Employee.new()
	employee.id = "owner_waiter_%s" % location_id
	employee.display_name = "Owner (Waiter)"
	employee.role = Role.WAITER
	employee.skill = OWNER_AVG_SKILL
	employee.weekly_wage = OWNER_WEEKLY_WAGE
	employee.location_id = location_id
	employee.is_owner = true
	return employee
