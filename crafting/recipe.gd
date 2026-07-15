class_name Recipe
extends Resource
## A crafting recipe: a set of ingredient items -> a result item. Instances live
## as .tres under crafting/data/recipes/.

enum Category { WEAPONS, MEDICINE, TOOLS, EXPLOSIVES }

@export var id: String = ""
@export var display_name: String = ""
@export var category: Category = Category.TOOLS
## item_id -> quantity required.
@export var ingredients: Dictionary = {}
@export var result_item_id: String = ""
@export var result_quantity: int = 1
@export var craft_time: float = 2.0
## If true, the player must be at a workbench (station) to craft; mobile crafting
## from the inventory is blocked.
@export var requires_station: bool = false


func category_name() -> String:
	return Category.keys()[category].capitalize()
