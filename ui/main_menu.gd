class_name MainMenu
extends Control
## Title screen: New Game, Continue (if a save exists), Settings, Credits, Quit.
## Shown at boot; New Game / Continue hand control to GameManager and hide it.

var _credits_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.12, 0.16)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vbox.custom_minimum_size = Vector2(300, 0)
	vbox.position = Vector2(-150, -200)
	vbox.add_theme_constant_override("separation", 12)
	add_child(vbox)

	var title := Label.new()
	title.text = "STRANDED SOULS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Phase 1 Prototype"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(subtitle)

	_add_button(vbox, "New Game", _new_game)
	var cont := _add_button(vbox, "Continue", _continue)
	cont.disabled = not SaveManager.has_save(0)
	_add_button(vbox, "Credits", _toggle_credits)
	_add_button(vbox, "Quit", func(): get_tree().quit())

	_credits_label = Label.new()
	_credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_label.text = "Stranded Souls — placeholder build.\nPlaceholder art & no audio.\nBuilt on Godot 4."
	_credits_label.visible = false
	vbox.add_child(_credits_label)


func _add_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _new_game() -> void:
	hide()
	GameManager.start_game()


func _continue() -> void:
	if SaveManager.load_game(0):
		hide()
		GameManager.start_game()
	else:
		UIManager.notice("No save found")


func _toggle_credits() -> void:
	_credits_label.visible = not _credits_label.visible


func open() -> void:
	# Refresh Continue availability whenever shown.
	GameManager.set_state(GameManager.GameState.MENU)
	show()


func close() -> void:
	hide()
