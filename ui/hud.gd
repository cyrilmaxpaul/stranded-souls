class_name HUD
extends Control
## Heads-up display: health/hunger/stamina bars, current objective, quick slots,
## a minimap placeholder, and the active-character portrait. Built in code and
## driven entirely by signals from GameManager / the active PlayerStats /
## InventoryManager / QuestManager — no per-frame polling.

var _health_bar: ProgressBar
var _hunger_bar: ProgressBar
var _stamina_bar: ProgressBar
var _objective_label: Label
var _portrait_label: Label
var _credits_label: Label
var _interact_label: Label
var _quick_slot_buttons: Array[Button] = []
var _bound_stats: PlayerStats = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	GameManager.character_switched.connect(_on_character_switched)
	QuestManager.quest_changed.connect(func(_q): _refresh_objective())
	QuestManager.objective_added.connect(func(_o): _refresh_objective())
	QuestManager.objective_completed.connect(func(_o): _refresh_objective())
	InventoryManager.quick_slots_changed.connect(_refresh_quick_slots)
	InventoryManager.credits_changed.connect(_on_credits_changed)
	_bind_stats()
	_refresh_objective()
	_refresh_quick_slots()
	_on_credits_changed(InventoryManager.credits)


func _build() -> void:
	# --- Bottom-left survival bars ---
	var bars := VBoxContainer.new()
	bars.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bars.position = Vector2(24, -120)
	bars.custom_minimum_size = Vector2(260, 0)
	add_child(bars)
	_health_bar = _make_bar(bars, "Health", Color(0.85, 0.2, 0.2))
	_hunger_bar = _make_bar(bars, "Hunger", Color(0.95, 0.6, 0.15))
	_stamina_bar = _make_bar(bars, "Stamina", Color(0.9, 0.85, 0.2))

	# --- Top-center objective ---
	_objective_label = Label.new()
	_objective_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_objective_label.position = Vector2(-200, 16)
	_objective_label.custom_minimum_size = Vector2(400, 0)
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_objective_label)

	# --- Top-left character portrait ---
	_portrait_label = Label.new()
	_portrait_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_portrait_label.position = Vector2(24, 16)
	add_child(_portrait_label)

	_credits_label = Label.new()
	_credits_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_credits_label.position = Vector2(24, 40)
	add_child(_credits_label)

	# --- Top-right minimap (click to open the full map; also Map button / M key) ---
	var minimap := Button.new()
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-152, 16)
	minimap.custom_minimum_size = Vector2(128, 128)
	minimap.text = "MAP\n(tap)"
	minimap.focus_mode = Control.FOCUS_NONE
	minimap.pressed.connect(_on_minimap_pressed)
	add_child(minimap)

	# --- Interaction prompt (just above the quick slots) ---
	_interact_label = Label.new()
	_interact_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_label.position = Vector2(-200, -150)
	_interact_label.custom_minimum_size = Vector2(400, 0)
	_interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_interact_label)

	# --- Bottom-center quick slots (with a header so they're not mystery boxes) ---
	var quick_box := VBoxContainer.new()
	quick_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	quick_box.position = Vector2(-150, -96)
	add_child(quick_box)
	var quick_header := Label.new()
	quick_header.text = "Quick Use (tap to use)"
	quick_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quick_box.add_child(quick_header)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	quick_box.add_child(slots)
	for i in InventoryManager.QUICK_SLOT_COUNT:
		var b := Button.new()
		b.custom_minimum_size = Vector2(70, 56)
		b.text = "-"
		b.pressed.connect(func(): InventoryManager.use_quick_slot(i))
		slots.add_child(b)
		_quick_slot_buttons.append(b)


func _make_bar(parent: Node, label_text: String, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(70, 0)
	row.add_child(lbl)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(180, 18)
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.show_percentage = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	bar.add_theme_stylebox_override("fill", sb)
	row.add_child(bar)
	return bar


# --- Binding ---------------------------------------------------------------

func _bind_stats() -> void:
	var stats := GameManager.get_active_stats()
	if stats == null:
		return
	if _bound_stats == stats:
		return
	_disconnect_stats()
	_bound_stats = stats
	stats.health_changed.connect(_on_health_changed)
	stats.hunger_changed.connect(_on_hunger_changed)
	stats.stamina_changed.connect(_on_stamina_changed)
	# Initial values.
	_on_health_changed(stats.current_health, stats.max_health)
	_on_hunger_changed(stats.current_hunger, stats.max_hunger)
	_on_stamina_changed(stats.current_stamina, stats.max_stamina)
	_portrait_label.text = "◆ " + stats.display_name


func _disconnect_stats() -> void:
	if _bound_stats == null:
		return
	if _bound_stats.health_changed.is_connected(_on_health_changed):
		_bound_stats.health_changed.disconnect(_on_health_changed)
	if _bound_stats.hunger_changed.is_connected(_on_hunger_changed):
		_bound_stats.hunger_changed.disconnect(_on_hunger_changed)
	if _bound_stats.stamina_changed.is_connected(_on_stamina_changed):
		_bound_stats.stamina_changed.disconnect(_on_stamina_changed)


func _on_character_switched(_id: String) -> void:
	_bind_stats()


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_hunger_changed(current: float, maximum: float) -> void:
	_hunger_bar.max_value = maximum
	_hunger_bar.value = current


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current


func _refresh_objective() -> void:
	var text := QuestManager.current_objective_text()
	_objective_label.text = ("Objective: " + text) if text != "" else ""


func set_objective_text(text: String) -> void:
	_objective_label.text = text


func set_interact_prompt(text: String) -> void:
	if _interact_label:
		_interact_label.text = text


func _on_minimap_pressed() -> void:
	if GameManager.state == GameManager.GameState.PLAYING:
		UIManager.toggle_screen("map")


func _on_credits_changed(amount: int) -> void:
	_credits_label.text = "Credits: %d" % amount


func _refresh_quick_slots() -> void:
	for i in _quick_slot_buttons.size():
		var id := InventoryManager.quick_slots[i] if i < InventoryManager.quick_slots.size() else ""
		var data := InventoryManager.get_item_data(id) if id != "" else null
		var qty := InventoryManager.get_quantity(id) if id != "" else 0
		_quick_slot_buttons[i].text = ("%s\n%d" % [data.display_name.left(7), qty]) if data else "-"
