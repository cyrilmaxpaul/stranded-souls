class_name ItemData
extends Resource
## Definition of a collectible/usable item. Instances live as .tres files under
## items/data/ and are loaded into InventoryManager's item database at startup.

enum Category { FOOD, MATERIAL, WEAPON, MEDICINE, QUEST }
enum EffectType { NONE, FOOD, MEDICINE, STAMINA, POISON }

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.MATERIAL
@export var weight: float = 1.0
@export var trade_value: int = 1
@export var stackable: bool = true

@export_group("Use Effect")
@export var effect_type: EffectType = EffectType.NONE
@export var effect_amount: float = 0.0

@export_group("Placeholder Visual")
@export var color: Color = Color.WHITE  # tint for the placeholder pickup cube


func is_consumable() -> bool:
	return effect_type != EffectType.NONE


func category_name() -> String:
	return Category.keys()[category].capitalize()
