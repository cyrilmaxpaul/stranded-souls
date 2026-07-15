class_name DialogueUI
extends Control
## Subtitle overlay. Listens to DialogueManager and shows the current speaker +
## line at the bottom of the screen (below any cinematic bar).

var _panel: PanelContainer
var _speaker_label: Label
var _text_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	DialogueManager.line_shown.connect(_on_line_shown)
	DialogueManager.line_hidden.connect(_on_line_hidden)
	_panel.hide()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.custom_minimum_size = Vector2(700, 90)
	_panel.position = Vector2(-350, -160)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	_panel.add_child(vbox)
	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_speaker_label)
	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(680, 0)
	vbox.add_child(_text_label)


func _on_line_shown(speaker: String, text: String) -> void:
	_speaker_label.text = speaker
	_text_label.text = text
	_panel.show()


func _on_line_hidden() -> void:
	_panel.hide()
