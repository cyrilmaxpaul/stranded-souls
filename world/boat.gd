extends StaticBody3D
## The wrecked boat on the beach — the island's start and end point.
## First interaction: SEARCH — grants starter supplies and advances the tutorial.
## Later interactions: REPAIR — consumes the three boat parts, then triggers the
## departure cutscene and completes the island.

signal searched()
signal repaired()

const REQUIRED_PARTS := {"hull_patch": 1, "sail_cloth": 1, "oars": 1}
const SEARCH_LOOT := {"canned_food": 2, "first_aid_kit": 1, "rope": 1, "flashlight": 1}

@export var opening_cutscene_path: NodePath

var _searched: bool = false
var _repaired: bool = false


func _ready() -> void:
	add_to_group("interactable")
	WorldLabel.attach(self, "Wrecked Ship", 2.4)


func interact_label() -> String:
	if not _searched:
		return "Search Wrecked Ship"
	elif not _repaired:
		return "Repair Boat"
	return "Depart"


func interact(_player: Node) -> void:
	if not _searched:
		_search()
	elif not _repaired:
		_try_repair()


func _search() -> void:
	_searched = true
	for id in SEARCH_LOOT:
		InventoryManager.add_item(id, SEARCH_LOOT[id])
	InventoryManager.add_credits(20)  # some loose change to start trading
	AudioManager.play_sfx("res://audio/sfx/pickup.wav")
	UIManager.notice("Searched the wreck: found supplies & some credits.")
	QuestManager.complete_objective("Search the wrecked boat")
	QuestManager.add_objective("Gather sticks/stones and craft a weapon (press K)")
	QuestManager.add_objective("Defeat a snake in the jungle")
	QuestManager.add_objective("Trade at the village store for boat parts")
	searched.emit()


func _try_repair() -> void:
	if not InventoryManager.has_items(REQUIRED_PARTS):
		UIManager.notice("Need Hull Patch, Sail Cloth and Oars to repair.")
		return
	InventoryManager.consume(REQUIRED_PARTS)
	_repaired = true
	AudioManager.play_sfx("res://audio/sfx/craft.wav")
	QuestManager.complete_objective("Trade at the village store for boat parts")
	QuestManager.complete_objective("Return to the Wrecked Ship and repair it (press E)")
	repaired.emit()
	_depart()


func _depart() -> void:
	UIManager.notice("The boat is seaworthy! Setting sail...")
	QuestManager.unlock_island("island_02")
	# Placeholder departure: later this plays the leaving cutscene and loads
	# Island 2. For now, mark the island complete and request the transition.
	GameManager.change_level("island_02")
