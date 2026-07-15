class_name CutsceneBars
extends Control
## Cinematic letterbox bars. show_bars()/hide_bars() animate two black bars in/out
## from the top and bottom. Driven by UIManager.show_cinematic_bars() during
## cutscenes. Uses anchor OFFSETS (not size/position) so it plays nicely with the
## anchor layout — no "size overridden after _ready" warnings.

const BAR_HEIGHT := 90.0

var _top: ColorRect
var _bottom: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Top bar: full-width, height driven by offset_bottom (starts at 0 = hidden).
	_top = ColorRect.new()
	_top.color = Color.BLACK
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top.offset_bottom = 0.0
	add_child(_top)

	# Bottom bar: anchored to the bottom edge, grows upward via offset_top.
	_bottom = ColorRect.new()
	_bottom.color = Color.BLACK
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.offset_top = 0.0
	add_child(_bottom)


func show_bars(duration: float = 0.4) -> void:
	var t := create_tween().set_parallel(true)
	t.tween_property(_top, "offset_bottom", BAR_HEIGHT, duration)
	t.tween_property(_bottom, "offset_top", -BAR_HEIGHT, duration)


func hide_bars(duration: float = 0.4) -> void:
	var t := create_tween().set_parallel(true)
	t.tween_property(_top, "offset_bottom", 0.0, duration)
	t.tween_property(_bottom, "offset_top", 0.0, duration)
