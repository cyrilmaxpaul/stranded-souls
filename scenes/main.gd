extends Node3D
## Root of the running game. The world level, player, and UI are instanced as
## children in main.tscn. Boot flow: UIRoot shows the main menu (MENU state); the
## player sits idle until "New Game"/"Continue" sets the PLAYING state.
##
## Level transitions: GameManager.change_level(id) -> level_changed -> we free the
## current level, instance the new one under WorldManager, and respawn the player
## at its entry point. The player + UI persist across levels.

const LEVELS := {
	"island_01": preload("res://world/island_01.tscn"),
	"island_02": preload("res://world/island_02.tscn"),
	"island_final": preload("res://world/island_final.tscn"),
}

@onready var world_manager: Node3D = $WorldManager
@onready var player_manager: Node3D = $PlayerManager


func _ready() -> void:
	GameManager.level_changed.connect(_on_level_changed)


func _on_level_changed(level_id: String) -> void:
	var scene: PackedScene = LEVELS.get(level_id, null)
	if scene == null:
		# Reunion / final island isn't built yet — end the current demo cleanly.
		SaveManager.save_game(0)
		UIManager.notice("Demo complete! The reunion island & boss fight are coming next.")
		await get_tree().create_timer(3.5).timeout
		UIManager.toggle_screen("main_menu")
		return

	# Swap the level (deferred free is safe even if triggered mid-interaction).
	for child in world_manager.get_children():
		child.queue_free()
	var level := scene.instantiate()
	world_manager.add_child(level)
	GameManager.current_level_id = level_id

	# Respawn the persistent player at the new level's entry point.
	var player := GameManager.current_player
	if is_instance_valid(player) and player is Node3D and level.has_method("get_spawn_point"):
		var spawn: Vector3 = level.get_spawn_point()
		player.global_position = spawn
		player.velocity = Vector3.ZERO
		GameManager.set_checkpoint(spawn)
		if player.has_method("clear_interactions"):
			player.clear_interactions()
