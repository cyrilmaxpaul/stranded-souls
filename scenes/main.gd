extends Node3D
## Root of the running game. The world level, player, and UI are instanced as
## children in main.tscn. Boot flow: UIRoot shows the main menu (MENU state); the
## player sits idle until "New Game"/"Continue" sets the PLAYING state. Level
## transitions (later phases) are handled via GameManager.level_changed here.

@onready var world_manager: Node3D = $WorldManager
@onready var player_manager: Node3D = $PlayerManager


func _ready() -> void:
	GameManager.level_changed.connect(_on_level_changed)


func _on_level_changed(level_id: String) -> void:
	# Placeholder hook: in later phases, free the current level and instance the
	# scene for `level_id` (island_01/02/final) under WorldManager, then respawn
	# the player at the new level's entry point.
	print("Level transition requested: ", level_id)
