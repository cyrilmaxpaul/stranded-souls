class_name TouchControls
extends Control
## Mobile touch layer: a left-side virtual joystick that feeds the player's
## external_move_input, and right-side action buttons. Buttons inject
## InputEventAction events so they drive the exact same action handlers as the
## keyboard/mouse bindings (works on desktop too, since touch is emulated).

const JOY_RADIUS := 90.0

var _joy_base: Control
var _joy_knob: Control
var _joy_active_touch: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _cam_drag: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_camera_drag()   # added first so the joystick/buttons sit on top
	_build_joystick()
	_build_action_buttons()


## A drag surface over the upper part of the screen: dragging here rotates the
## camera (works on desktop too since touch is emulated from the mouse). It stops
## short of the bottom band so it never blocks the joystick / buttons / HUD slots.
func _build_camera_drag() -> void:
	_cam_drag = Control.new()
	_cam_drag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cam_drag.offset_bottom = -280
	_cam_drag.mouse_filter = Control.MOUSE_FILTER_STOP
	_cam_drag.gui_input.connect(_on_cam_drag)
	add_child(_cam_drag)


func _on_cam_drag(event: InputEvent) -> void:
	if not CameraManager.control_profile.get("allow_rotate", false):
		return
	if event is InputEventScreenDrag:
		CameraManager.add_yaw(-event.relative.x * 0.005)
		CameraManager.add_pitch(event.relative.y * 0.004)


func _build_joystick() -> void:
	_joy_base = Panel.new()
	_joy_base.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.position = Vector2(40, -220)
	_joy_base.custom_minimum_size = Vector2(180, 180)
	_joy_base.size = Vector2(180, 180)
	_joy_base.mouse_filter = Control.MOUSE_FILTER_STOP
	_joy_base.gui_input.connect(_on_joy_input)
	add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.custom_minimum_size = Vector2(70, 70)
	_joy_knob.size = Vector2(70, 70)
	_joy_knob.position = Vector2(55, 55)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_child(_joy_knob)


func _build_action_buttons() -> void:
	# action name -> label; laid out bottom-right.
	var actions := [
		["attack_light", "Atk"],
		["attack_heavy", "Hvy"],
		["jump", "Jmp"],
		["dodge", "Dodge"],
		["interact", "Use"],
		["throw", "Throw"],
		["aim", "Aim"],
		["block", "Block"],
		["toggle_inventory", "Inv"],
		["toggle_crafting", "Craft"],
		["toggle_map", "Map"],
		["switch_character", "Swap"],
	]
	var grid := GridContainer.new()
	grid.columns = 4  # 4 wide keeps all 11 buttons on screen (was 3 -> Map/Swap fell off the bottom)
	grid.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	grid.position = Vector2(-336, -200)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for a in actions:
		var b := Button.new()
		b.text = a[1]
		b.custom_minimum_size = Vector2(76, 52)
		b.focus_mode = Control.FOCUS_NONE
		var action_name: String = a[0]
		b.button_down.connect(func(): _inject(action_name, true))
		b.button_up.connect(func(): _inject(action_name, false))
		grid.add_child(b)


func _inject(action_name: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	Input.parse_input_event(ev)


# --- Joystick --------------------------------------------------------------

func _on_joy_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _joy_active_touch == -1:
			_joy_active_touch = event.index
			_joy_center = _joy_base.global_position + _joy_base.size * 0.5
			_update_joy(event.position + _joy_base.global_position)
		elif not event.pressed and event.index == _joy_active_touch:
			_reset_joy()
	elif event is InputEventScreenDrag and event.index == _joy_active_touch:
		_update_joy(event.position + _joy_base.global_position)
	elif event is InputEventMouseButton:  # desktop testing
		if event.pressed:
			_joy_active_touch = 0
			_joy_center = _joy_base.global_position + _joy_base.size * 0.5
			_update_joy(event.global_position)
		else:
			_reset_joy()
	elif event is InputEventMouseMotion and _joy_active_touch == 0:
		_update_joy(event.global_position)


func _update_joy(touch_global: Vector2) -> void:
	var offset := (touch_global - _joy_center).limit_length(JOY_RADIUS)
	_joy_knob.position = _joy_base.size * 0.5 - _joy_knob.size * 0.5 + offset
	var vec := offset / JOY_RADIUS
	_set_player_move(Vector2(vec.x, vec.y))


func _reset_joy() -> void:
	_joy_active_touch = -1
	_joy_knob.position = _joy_base.size * 0.5 - _joy_knob.size * 0.5
	_set_player_move(Vector2.ZERO)


func _set_player_move(v: Vector2) -> void:
	var player := GameManager.current_player
	if is_instance_valid(player) and "external_move_input" in player:
		player.external_move_input = v
