class_name MapUI
extends Control
## Simple top-down schematic map. Plots the player, enemies, and interactables
## (pickups, boat, store, campfires) as colored dots, centered on the player.
## Redraws while visible so it tracks movement.

const SCALE := 3.2   # pixels per world metre

var _canvas: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	hide()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(640, 600)
	panel.position = Vector2(-320, -300)
	add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "MAP   (white=you  red=enemy  yellow=items/POIs)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "X"
	close.pressed.connect(func(): UIManager.close_screen("map"))
	header.add_child(close)

	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(600, 540)
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.draw.connect(_on_canvas_draw)
	vbox.add_child(_canvas)


func _process(_delta: float) -> void:
	if visible and _canvas:
		_canvas.queue_redraw()


func _on_canvas_draw() -> void:
	var size := _canvas.size
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.18, 0.14))

	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var center: Vector3 = (players[0] as Node3D).global_position
	var origin := size * 0.5

	_draw_group("interactable", center, origin, Color(0.95, 0.85, 0.2), 4.0)
	_draw_group("enemy", center, origin, Color(0.9, 0.25, 0.2), 5.0)
	# Player last, on top.
	_canvas.draw_circle(origin, 6.0, Color.WHITE)


func _draw_group(group: String, center: Vector3, origin: Vector2, color: Color, radius: float) -> void:
	for n in get_tree().get_nodes_in_group(group):
		if not (n is Node3D):
			continue
		var rel: Vector3 = (n as Node3D).global_position - center
		var pos := origin + Vector2(rel.x, rel.z) * SCALE
		if pos.x >= 0 and pos.y >= 0 and pos.x <= _canvas.size.x and pos.y <= _canvas.size.y:
			_canvas.draw_circle(pos, radius, color)


func open() -> void:
	show()


func close() -> void:
	hide()
