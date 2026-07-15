extends Node
## GameManager (autoload singleton)
## Owns high-level game state: play/pause, the active character, per-character
## stats, and level transitions. Other systems talk to it via signals so the
## island content (added in later phases) stays decoupled from the core.

signal game_state_changed(new_state: int)
signal character_switched(character_id: String)
signal level_changed(level_id: String)

enum GameState { BOOT, PLAYING, PAUSED, CUTSCENE, MENU }

const CHARACTER_MAN := "man"
const CHARACTER_MIRA := "mira"

# Stats resources shipped with the project; duplicated at runtime so gameplay
# never mutates the on-disk .tres.
const KAEL_STATS_PATH := "res://player/data/kael_stats.tres"
const MIRA_STATS_PATH := "res://player/data/mira_stats.tres"

var state: int = GameState.BOOT
var current_character_id: String = CHARACTER_MAN
var current_level_id: String = "test_level"

# character_id -> PlayerStats
var character_stats: Dictionary = {}

# The live PlayerController currently in the scene (registered on _ready).
var current_player: Node = null

# Last checkpoint the player respawns at (set by campfires; defaults to spawn).
var checkpoint_position: Vector3 = Vector3(0, 1, 8)
var checkpoint_level: String = "island_01"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep running while tree is paused
	_load_default_stats()
	_ensure_input_actions()
	# Autosave hookups must wait until the other autoloads exist.
	call_deferred("_connect_autosave")


## Register extra input actions at runtime so we don't have to hand-edit the
## verbose input map in project.godot. Safe to call once; skips existing actions.
func _ensure_input_actions() -> void:
	_add_key_action("throw", KEY_G)
	_add_key_action("toggle_map", KEY_M)
	_add_key_action("aim", KEY_F)


func _add_key_action(action: String, keycode: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _connect_autosave() -> void:
	if not QuestManager.objective_completed.is_connected(_on_autosave_event):
		QuestManager.objective_completed.connect(_on_autosave_event)


func _on_autosave_event(_id: String) -> void:
	autosave()


func autosave() -> void:
	if state != GameState.PLAYING:
		return
	if SaveManager.save_game(0):
		UIManager.notice("Auto-saved")


func set_checkpoint(pos: Vector3) -> void:
	checkpoint_position = pos
	checkpoint_level = current_level_id


func get_checkpoint_position() -> Vector3:
	return checkpoint_position


func _load_default_stats() -> void:
	# duplicate(true) => deep copy, so runtime damage doesn't edit the resource file
	var kael: PlayerStats = load(KAEL_STATS_PATH)
	var mira: PlayerStats = load(MIRA_STATS_PATH)
	if kael:
		character_stats[CHARACTER_MAN] = kael.duplicate(true)
	if mira:
		character_stats[CHARACTER_MIRA] = mira.duplicate(true)


func get_active_stats() -> PlayerStats:
	return character_stats.get(current_character_id, null)


func get_stats_for(character_id: String) -> PlayerStats:
	return character_stats.get(character_id, null)


func register_player(player: Node) -> void:
	current_player = player


func set_state(new_state: int) -> void:
	if state == new_state:
		return
	state = new_state
	# Pause the tree for PAUSED/MENU; CUTSCENE keeps running (so scripted timers,
	# tweens and dialogue advance) while player control is gated off by the state.
	get_tree().paused = (new_state == GameState.PAUSED or new_state == GameState.MENU)
	game_state_changed.emit(new_state)


func start_game() -> void:
	set_state(GameState.PLAYING)


func pause_gameplay() -> void:
	if state == GameState.PLAYING:
		set_state(GameState.PAUSED)


func resume_gameplay() -> void:
	if state == GameState.PAUSED:
		set_state(GameState.PLAYING)


func toggle_pause() -> void:
	if state == GameState.PLAYING:
		pause_gameplay()
	elif state == GameState.PAUSED:
		resume_gameplay()


func begin_cutscene() -> void:
	UIManager.set_interact_prompt("")  # don't let a world prompt linger over a cutscene
	set_state(GameState.CUTSCENE)


func end_cutscene() -> void:
	set_state(GameState.PLAYING)
	autosave()


## Switch the active character. In this prototype both characters share the same
## body scene; only the stats differ. Later phases spawn distinct meshes/abilities.
func switch_character(character_id: String) -> void:
	if character_id == current_character_id:
		return
	if not character_stats.has(character_id):
		push_warning("GameManager: unknown character '%s'" % character_id)
		return
	current_character_id = character_id
	character_switched.emit(character_id)


func other_character() -> String:
	return CHARACTER_MIRA if current_character_id == CHARACTER_MAN else CHARACTER_MAN


func change_level(level_id: String) -> void:
	current_level_id = level_id
	level_changed.emit(level_id)
