class_name MenuItemState
extends RefCounted

var recipe_id: String = ""
var price: float = 0.0
var unlocked: bool = true
var source: String = "starter" # starter | purchased | created | cook_taught
var times_sold: int = 0
## Last up to 2 days of servings for this dish.
var recent_daily_sold: Array = []
var observed_popularity: float = -1.0


func effective_popularity(base_popularity: float) -> float:
	if observed_popularity < 0.0:
		return base_popularity
	return observed_popularity


func to_dict() -> Dictionary:
	return {
		"recipe_id": recipe_id,
		"price": price,
		"unlocked": unlocked,
		"source": source,
		"times_sold": times_sold,
		"recent_daily_sold": recent_daily_sold.duplicate(),
		"observed_popularity": observed_popularity,
	}


static func from_dict(data: Dictionary) -> MenuItemState:
	var item := MenuItemState.new()
	item.recipe_id = String(data.get("recipe_id", ""))
	item.price = float(data.get("price", 0.0))
	item.unlocked = bool(data.get("unlocked", true))
	item.source = String(data.get("source", "starter"))
	item.times_sold = int(data.get("times_sold", 0))
	item.recent_daily_sold = []
	for entry in data.get("recent_daily_sold", []):
		item.recent_daily_sold.append(int(entry))
	item.observed_popularity = float(data.get("observed_popularity", -1.0))
	return item
