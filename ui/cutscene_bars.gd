class_name CutsceneBars
extends Control
## Cinematic letterbox bars. show()/hide() animate two black bars in/out from the
## top and bottom. Driven by UIManager.show_cinematic_bars() during cutscenes.

const BAR_HEIGHT := 90.0

var _top: ColorRect
var _bottom: ColorRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top = ColorRect.new()
	_top.color = Color.BLACK
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top.custom_minimum_size = Vector2(0, BAR_HEIGHT)
	_top.size = Vector2(get_viewport_rect().size.x, 0)
	add_child(_top)

	_bottom = ColorRect.new()
	_bottom.color = Color.BLACK
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.position.y = get_viewport_rect().size.y
	_bottom.size = Vector2(get_viewport_rect().size.x, 0)
	add_child(_bottom)


func show_bars(duration: float = 0.4) -> void:
	var vh := get_viewport_rect().size.y
	var t := create_tween().set_parallel(true)
	t.tween_property(_top, "size:y", BAR_HEIGHT, duration)
	t.tween_property(_bottom, "position:y", vh - BAR_HEIGHT, duration)
	t.tween_property(_bottom, "size:y", BAR_HEIGHT, duration)


func hide_bars(duration: float = 0.4) -> void:
	var vh := get_viewport_rect().size.y
	var t := create_tween().set_parallel(true)
	t.tween_property(_top, "size:y", 0.0, duration)
	t.tween_property(_bottom, "position:y", vh, duration)
	t.tween_property(_bottom, "size:y", 0.0, duration)
