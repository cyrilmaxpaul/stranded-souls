class_name CraftingSystem
extends RefCounted
## Static helper over the recipe database. Loads all recipe .tres once, checks
## ingredient availability against InventoryManager, and performs crafting
## (consume ingredients -> add result). Recipes gate on QuestManager unlocks.

const RECIPE_DIR := "res://crafting/data/recipes/"

static var _recipes: Dictionary = {}       # id -> Recipe
static var _loaded: bool = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var dir := DirAccess.open(RECIPE_DIR)
	if dir == null:
		push_warning("CraftingSystem: recipe dir not found: " + RECIPE_DIR)
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var r: Recipe = load(RECIPE_DIR + file_name)
			if r and not r.id.is_empty():
				_recipes[r.id] = r
		file_name = dir.get_next()
	dir.list_dir_end()


static func get_all_recipes() -> Array:
	_ensure_loaded()
	return _recipes.values()


static func get_recipe(recipe_id: String) -> Recipe:
	_ensure_loaded()
	return _recipes.get(recipe_id, null)


## Recipes the player has discovered/unlocked (QuestManager). Recipes not present
## in the unlock list are hidden from the crafting UI.
static func get_unlocked_recipes() -> Array:
	_ensure_loaded()
	var out: Array = []
	for r in _recipes.values():
		if QuestManager.is_recipe_unlocked(r.id):
			out.append(r)
	return out


static func can_craft(recipe: Recipe, at_station: bool = false) -> bool:
	if recipe == null:
		return false
	if recipe.requires_station and not at_station:
		return false
	return InventoryManager.has_items(recipe.ingredients)


## Consume ingredients and grant the result. Returns false if unaffordable.
static func craft(recipe: Recipe, at_station: bool = false) -> bool:
	if not can_craft(recipe, at_station):
		return false
	if not InventoryManager.consume(recipe.ingredients):
		return false
	InventoryManager.add_item(recipe.result_item_id, recipe.result_quantity)
	QuestManager.unlock_recipe(recipe.id)  # discovering it keeps it available
	AudioManager.play_sfx("res://audio/sfx/craft.wav")
	return true
