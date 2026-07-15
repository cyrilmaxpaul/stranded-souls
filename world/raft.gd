extends StaticBody3D
## Escape raft on Mira's island. Interacting (once the temple reward is collected)
## leaves for the reunion island. Implements the interact(player) contract.

@export var required_item: String = "ancient_map_piece"

func _ready() -> void:
	add_to_group("interactable")
	WorldLabel.attach(self, "Raft", 1.6)


func interact_label() -> String:
	return "Escape on the Raft"


func interact(_player: Node) -> void:
	if not InventoryManager.has_item(required_item):
		UIManager.notice("Find the temple reward before leaving.")
		return
	QuestManager.complete_objective("Find the raft and escape to the reunion island")
	QuestManager.unlock_island("island_final")
	AudioManager.play_sfx("res://audio/sfx/craft.wav")
	UIManager.notice("Mira sets off toward the reunion island...")
	GameManager.change_level("island_final")
