extends StaticBody3D
## Campfire — a checkpoint. Resting sets the respawn point, restores the survivor
## a little, and saves the game. Implements the interact(player) contract.

func _ready() -> void:
	add_to_group("interactable")
	WorldLabel.attach(self, "Campfire", 1.5)


func interact_label() -> String:
	return "Rest at Campfire (save)"


func interact(_player: Node) -> void:
	GameManager.set_checkpoint(global_position + Vector3(0, 1, 2))
	var stats := GameManager.get_active_stats()
	if stats:
		stats.restore_stamina(stats.max_stamina)
		stats.use_medicine(20.0)
		stats.consume_food(15.0)
	AudioManager.play_sfx("res://audio/sfx/craft.wav")
	if SaveManager.save_game(0):
		UIManager.notice("Rested. Checkpoint set & game saved.")
	else:
		UIManager.notice("Rested. Checkpoint set.")
