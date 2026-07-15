extends StaticBody3D
## Trading-post NPC. Interacting opens the store screen with this NPC's stock.
## Implements the `interact(player)` contract (detected via body_entered as a
## StaticBody on the interactable layer).

@export var store_data: StoreData


func _ready() -> void:
	add_to_group("interactable")


func interact(_player: Node) -> void:
	if store_data == null:
		UIManager.notice("The store is closed.")
		return
	AudioManager.play_sfx("res://audio/sfx/ui_open.wav")
	UIManager.open_store(store_data)
