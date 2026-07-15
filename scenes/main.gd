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
	# In later phases this frees the current level and instances the scene for
	# `level_id` under WorldManager, then respawns the player at its entry point.
	# Island 2 isn't built yet, so completing Island 1 ends this slice cleanly:
	# autosave, congratulate, and return to the main menu.
	if level_id == "island_02":
		SaveManager.save_game(0)
		UIManager.notice("Island 1 complete! Island 2 is coming in a future update.")
		await get_tree().create_timer(2.5).timeout
		UIManager.toggle_screen("main_menu")
	else:
		print("Level transition requested: ", level_id)
