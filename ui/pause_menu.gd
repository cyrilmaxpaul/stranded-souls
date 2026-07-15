class_name PauseMenu
extends Control
## Pause overlay: Resume, Save, Load, Settings (volume sliders), Quit to Menu.

var _settings_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	hide()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vbox.custom_minimum_size = Vector2(280, 0)
	vbox.position = Vector2(-140, -180)
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_add_button(vbox, "Resume", func(): UIManager.close_screen("pause"))
	_add_button(vbox, "Save", func(): _save())
	_add_button(vbox, "Load", func(): _load())
	_add_button(vbox, "Quit to Menu", func(): _quit_to_menu())

	# --- Settings: volume sliders ---
	_settings_box = VBoxContainer.new()
	vbox.add_child(_settings_box)
	_add_slider(_settings_box, "Music", AudioManager.music_volume,
		func(v): AudioManager.set_music_volume(v))
	_add_slider(_settings_box, "SFX", AudioManager.sfx_volume,
		func(v): AudioManager.set_sfx_volume(v))


func _add_button(parent: Node, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	parent.add_child(b)


func _add_slider(parent: Node, label_text: String, value: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(70, 0)
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(160, 0)
	slider.value_changed.connect(cb)
	row.add_child(slider)
	parent.add_child(row)


func _save() -> void:
	if SaveManager.save_game(0):
		UIManager.notice("Game saved")
	else:
		UIManager.notice("Save failed")


func _load() -> void:
	if SaveManager.load_game(0):
		UIManager.notice("Game loaded")
		UIManager.close_screen("pause")
	else:
		UIManager.notice("No save found")


func _quit_to_menu() -> void:
	UIManager.close_screen("pause")
	UIManager.toggle_screen("main_menu")


func open() -> void:
	show()


func close() -> void:
	hide()
