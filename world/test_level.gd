extends Node3D
## Placeholder playground for exercising the core systems. Seeds a starter
## inventory, unlocks the recipes (so crafting is testable immediately), and sets
## an objective. Real islands replace this with authored content in later phases.

func _ready() -> void:
	_seed_inventory()
	_unlock_recipes_for_testing()
	_setup_quest()


func _seed_inventory() -> void:
	var starter := {
		"stick": 4, "venom": 2, "gun_metal": 1, "mango": 2, "coconut": 2,
		"water": 3, "red_berry": 2, "hide": 1, "rope": 2, "metal_scrap": 1,
		"bottle": 1, "cloth": 1, "fuel": 1, "first_aid_kit": 1,
	}
	for id in starter:
		InventoryManager.add_item(id, starter[id])
	InventoryManager.assign_quick_slot(0, "mango")
	InventoryManager.assign_quick_slot(1, "first_aid_kit")


func _unlock_recipes_for_testing() -> void:
	# Prototype convenience: make every recipe visible in the crafting menu.
	for recipe in CraftingSystem.get_all_recipes():
		QuestManager.unlock_recipe(recipe.id)


func _setup_quest() -> void:
	QuestManager.set_main_quest("survive")
	QuestManager.add_objective("Explore, collect items, and defeat the snake")
