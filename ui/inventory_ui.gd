class_name InventoryUI
extends Control
## Full-screen inventory: a scrollable list of held items (name, qty, category,
## weight), a total-weight readout, and per-item Use / assign-to-quick-slot
## actions. Rebuilds from InventoryManager on every change.

var _list: VBoxContainer
var _weight_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	InventoryManager.inventory_changed.connect(refresh)
	hide()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(560, 520)
	panel.position = Vector2(-280, -260)
	add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "INVENTORY"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_weight_label = Label.new()
	header.add_child(_weight_label)
	var close := Button.new()
	close.text = "X"
	close.pressed.connect(func(): UIManager.close_screen("inventory"))
	header.add_child(close)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 440)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func refresh() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		child.queue_free()

	if InventoryManager.items.is_empty():
		var empty := Label.new()
		empty.text = "(empty)"
		_list.add_child(empty)
	else:
		for item_id in InventoryManager.items:
			_list.add_child(_make_row(item_id, InventoryManager.items[item_id]))

	_weight_label.text = "Weight: %.1f / %.0f" % [InventoryManager.total_weight(), InventoryManager.max_weight]


func _make_row(item_id: String, qty: int) -> Control:
	var data := InventoryManager.get_item_data(item_id)
	var row := HBoxContainer.new()

	var name_label := Label.new()
	name_label.text = "%s  x%d" % [(data.display_name if data else item_id), qty]
	name_label.custom_minimum_size = Vector2(220, 0)
	row.add_child(name_label)

	var cat_label := Label.new()
	cat_label.text = data.category_name() if data else "?"
	cat_label.custom_minimum_size = Vector2(90, 0)
	row.add_child(cat_label)

	if data and data.is_consumable():
		var use_btn := Button.new()
		use_btn.text = "Use"
		use_btn.pressed.connect(func(): _use_item(item_id))
		row.add_child(use_btn)

	# Assign to a quick slot (cycles slot 0..3 by pressing).
	var q_btn := Button.new()
	q_btn.text = "→Quick"
	q_btn.pressed.connect(func(): _assign_quick(item_id))
	row.add_child(q_btn)
	return row


func _use_item(item_id: String) -> void:
	var data := InventoryManager.get_item_data(item_id)
	if data == null or not data.is_consumable():
		return
	# Route through the quick-slot consumable logic by temporarily assigning.
	var stats := GameManager.get_active_stats()
	if stats == null:
		return
	match data.effect_type:
		ItemData.EffectType.FOOD: stats.consume_food(data.effect_amount)
		ItemData.EffectType.MEDICINE: stats.use_medicine(data.effect_amount)
		ItemData.EffectType.STAMINA: stats.restore_stamina(data.effect_amount)
		ItemData.EffectType.POISON: stats.take_damage(data.effect_amount)
	InventoryManager.remove_item(item_id, 1)
	AudioManager.play_sfx("res://audio/sfx/eat.wav")


func _assign_quick(item_id: String) -> void:
	# Put it in the first empty quick slot (or slot 0 if all full).
	for i in InventoryManager.QUICK_SLOT_COUNT:
		if InventoryManager.quick_slots[i] == "":
			InventoryManager.assign_quick_slot(i, item_id)
			return
	InventoryManager.assign_quick_slot(0, item_id)


func open() -> void:
	refresh()
	show()


func close() -> void:
	hide()
