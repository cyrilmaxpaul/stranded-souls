extends StaticBody3D
## Crafting station. Interacting opens the crafting screen with station-only
## recipes enabled. Implements the `interact(player)` contract; the player's
## InteractZone detects it via body_entered (it is a StaticBody, not an Area).

func _ready() -> void:
	add_to_group("interactable")
	WorldLabel.attach(self, "Workbench", 1.6)


func interact_label() -> String:
	return "Craft at Workbench"


func interact(_player: Node) -> void:
	UIManager.crafting_at_station = true
	UIManager.open_crafting()
	AudioManager.play_sfx("res://audio/sfx/ui_open.wav")
