extends CanvasLayer
## UIRoot — the single CanvasLayer that hosts every UI element and implements the
## interface UIManager forwards to (open_screen/close_screen/toggle_screen/
## show_cinematic_bars/set_objective_text/show_notice). Builds each screen in code
## and manages modal state (opening a modal pauses gameplay; closing the last one
## resumes). Registers itself with UIManager on _ready.

const MODAL_SCREENS := ["inventory", "crafting", "pause", "store", "map"]

## A Control directly under a CanvasLayer does NOT stretch to the viewport, so we
## host everything under this one, which we size to the viewport (and keep synced
## on resize). All child screens then lay out correctly against a real rect.
var _layer_root: Control
var _hud: HUD
var _touch: TouchControls
var _dialogue: DialogueUI
var _bars: CutsceneBars
var _notice_label: Label

var _screens: Dictionary = {}          # name -> Control
var _open_modals: Array[String] = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIManager.register_ui_root(self)

	# Viewport-sized host for all UI (see _layer_root docs above).
	_layer_root = Control.new()
	_layer_root.name = "LayerRoot"
	_layer_root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_layer_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer_root.size = get_viewport().get_visible_rect().size
	add_child(_layer_root)
	get_viewport().size_changed.connect(_on_viewport_resized)

	_hud = HUD.new()
	_layer_root.add_child(_hud)
	_touch = TouchControls.new()
	_layer_root.add_child(_touch)
	_dialogue = DialogueUI.new()
	_layer_root.add_child(_dialogue)
	_bars = CutsceneBars.new()
	_layer_root.add_child(_bars)

	_screens["inventory"] = _add_screen(InventoryUI.new())
	_screens["crafting"] = _add_screen(CraftingUI.new())
	_screens["store"] = _add_screen(StoreUI.new())
	_screens["map"] = _add_screen(MapUI.new())
	_screens["pause"] = _add_screen(PauseMenu.new())
	_screens["main_menu"] = _add_screen(MainMenu.new())

	_notice_label = Label.new()
	_notice_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_notice_label.position = Vector2(-200, 90)
	_notice_label.custom_minimum_size = Vector2(400, 0)
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.modulate.a = 0.0
	var nl_ctrl := Control.new()
	nl_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nl_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nl_ctrl.add_child(_notice_label)
	_layer_root.add_child(nl_ctrl)

	GameManager.game_state_changed.connect(_on_game_state_changed)

	# Boot into the main menu.
	_show_main_menu()


func _on_viewport_resized() -> void:
	if is_instance_valid(_layer_root):
		_layer_root.size = get_viewport().get_visible_rect().size


func _add_screen(node: Control) -> Control:
	_layer_root.add_child(node)
	node.hide()
	return node


func _show_main_menu() -> void:
	(_screens["main_menu"] as Object).call("open")
	_set_gameplay_ui_visible(false)


func _on_game_state_changed(new_state: int) -> void:
	match new_state:
		GameManager.GameState.PLAYING:
			_set_gameplay_ui_visible(true)
		GameManager.GameState.MENU:
			_set_gameplay_ui_visible(false)
		GameManager.GameState.CUTSCENE:
			_touch.visible = false


func _set_gameplay_ui_visible(v: bool) -> void:
	_hud.visible = v
	_touch.visible = v and _open_modals.is_empty()


# --- Input (screen toggles) ------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and GameManager.state != GameManager.GameState.MENU:
		toggle_screen("pause")
	elif event.is_action_pressed("toggle_inventory") and GameManager.state == GameManager.GameState.PLAYING:
		toggle_screen("inventory")
	elif event.is_action_pressed("toggle_crafting") and GameManager.state == GameManager.GameState.PLAYING:
		UIManager.crafting_at_station = false
		toggle_screen("crafting")
	elif event.is_action_pressed("toggle_map") and GameManager.state == GameManager.GameState.PLAYING:
		toggle_screen("map")


# --- UIManager interface ---------------------------------------------------

func open_screen(screen: String) -> void:
	if not _screens.has(screen):
		return
	var node: Control = _screens[screen]
	if node.has_method("open"):
		node.call("open")
	else:
		node.show()
	if screen in MODAL_SCREENS and screen not in _open_modals:
		_open_modals.append(screen)
		GameManager.pause_gameplay()
		_touch.visible = false


func close_screen(screen: String) -> void:
	if not _screens.has(screen):
		return
	var node: Control = _screens[screen]
	if node.has_method("close"):
		node.call("close")
	else:
		node.hide()
	_open_modals.erase(screen)
	if _open_modals.is_empty() and GameManager.state == GameManager.GameState.PAUSED:
		GameManager.resume_gameplay()
		_touch.visible = true


func toggle_screen(screen: String) -> void:
	if not _screens.has(screen):
		return
	if _screens[screen].visible:
		close_screen(screen)
	else:
		open_screen(screen)


func show_cinematic_bars() -> void:
	_bars.show_bars()


func hide_cinematic_bars() -> void:
	_bars.hide_bars()


func set_objective_text(text: String) -> void:
	if _hud:
		_hud.set_objective_text(text)


func set_interact_prompt(text: String) -> void:
	if _hud:
		_hud.set_interact_prompt(text)


func show_notice(text: String) -> void:
	_notice_label.text = text
	_notice_label.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(1.5)
	t.tween_property(_notice_label, "modulate:a", 0.0, 0.8)
