extends Node
## UIManager (autoload singleton)
## Thin coordinator over the on-screen UI. The main UI root (a CanvasLayer in
## main.tscn) registers itself here; UIManager forwards high-level requests to it
## and re-broadcasts a few signals other systems care about. Keeping the concrete
## UI nodes behind this indirection means gameplay code never hard-references
## scene paths.

signal cinematic_bars_toggled(shown: bool)
signal screen_opened(screen: String)
signal screen_closed(screen: String)
signal notice_requested(text: String)

var _ui_root: Node = null
## True while the crafting screen was opened at a workbench (enables station-only
## recipes). Set by the workbench on interact, cleared when crafting closes.
var crafting_at_station: bool = false
## The store currently being browsed (set by a store NPC before opening the store
## screen). The StoreUI reads this when it opens.
var current_store: Resource = null


func register_ui_root(node: Node) -> void:
	_ui_root = node


func _call_root(method: String, args: Array = []) -> void:
	if is_instance_valid(_ui_root) and _ui_root.has_method(method):
		_ui_root.callv(method, args)


# --- Cinematic bars (cutscenes) -------------------------------------------

func show_cinematic_bars() -> void:
	_call_root("show_cinematic_bars")
	cinematic_bars_toggled.emit(true)


func hide_cinematic_bars() -> void:
	_call_root("hide_cinematic_bars")
	cinematic_bars_toggled.emit(false)


# --- Screens ---------------------------------------------------------------

func open_inventory() -> void:
	_call_root("open_screen", ["inventory"])
	screen_opened.emit("inventory")


func open_crafting() -> void:
	_call_root("open_screen", ["crafting"])
	screen_opened.emit("crafting")


func open_store(store: Resource) -> void:
	current_store = store
	_call_root("open_screen", ["store"])
	screen_opened.emit("store")


func open_pause_menu() -> void:
	_call_root("open_screen", ["pause"])
	screen_opened.emit("pause")


func close_screen(screen: String) -> void:
	_call_root("close_screen", [screen])
	screen_closed.emit(screen)


func toggle_screen(screen: String) -> void:
	_call_root("toggle_screen", [screen])


func set_objective_text(text: String) -> void:
	_call_root("set_objective_text", [text])


## Context-sensitive interaction prompt, e.g. "[E] Search Wrecked Ship" (or "" to
## clear). Set by the player as the nearest interactable changes.
func set_interact_prompt(text: String) -> void:
	_call_root("set_interact_prompt", [text])


## Transient on-screen message ("Inventory full", "Recipe unlocked", ...).
func notice(text: String) -> void:
	_call_root("show_notice", [text])
	notice_requested.emit(text)
