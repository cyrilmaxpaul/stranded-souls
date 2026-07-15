extends StaticBody3D
## A temple lever. Interacting toggles it on (once), turns green, and emits
## `activated`. The puzzle (island script) listens and opens the chamber when all
## levers are on. Implements the interact(player) contract.

signal activated(lever: Node)

@export var lever_id: int = 0

var _on: bool = false
@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	add_to_group("interactable")
	WorldLabel.attach(self, "Lever %d" % (lever_id + 1), 1.6)
	_set_color(Color(0.7, 0.2, 0.2))


func interact_label() -> String:
	return "Pull Lever" if not _on else "Lever (done)"


func interact(_player: Node) -> void:
	if _on:
		return
	# Only Mira (puzzle-solver) can work the ancient mechanisms.
	var stats := GameManager.get_active_stats()
	if stats and not stats.can_solve_puzzles:
		UIManager.notice("This mechanism is too intricate for Kael. Switch to Mira (T).")
		return
	_on = true
	_set_color(Color(0.2, 0.8, 0.3))
	AudioManager.play_sfx("res://audio/sfx/ui_click.wav")
	activated.emit(self)


func _set_color(c: Color) -> void:
	if _mesh:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		_mesh.material_override = m
