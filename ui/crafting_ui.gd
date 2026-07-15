class_name CraftingUI
extends Control
## Full-screen crafting menu: lists unlocked recipes with their ingredient
## requirements and a Craft button that is enabled only when the ingredients are
## available (and, for station-only recipes, when opened at a workbench).

var _list: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	InventoryManager.inventory_changed.connect(_on_data_changed)
	QuestManager.recipe_unlocked.connect(_on_recipe_unlocked)
	hide()


func _on_data_changed() -> void:
	if visible:
		refresh()


func _on_recipe_unlocked(_recipe_id: String) -> void:
	if visible:
		refresh()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(600, 520)
	panel.position = Vector2(-300, -260)
	add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "CRAFTING"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "X"
	close.pressed.connect(func(): UIManager.close_screen("crafting"))
	header.add_child(close)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 460)
	vbox.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func refresh() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		child.queue_free()

	var recipes := CraftingSystem.get_unlocked_recipes()
	if recipes.is_empty():
		var lbl := Label.new()
		lbl.text = "No recipes discovered yet."
		_list.add_child(lbl)
		return

	for recipe in recipes:
		_list.add_child(_make_row(recipe))


func _make_row(recipe: Recipe) -> Control:
	var row := PanelContainer.new()
	var hbox := HBoxContainer.new()
	row.add_child(hbox)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info)

	var name_label := Label.new()
	name_label.text = "%s  [%s]" % [recipe.display_name, recipe.category_name()]
	info.add_child(name_label)

	var ing_label := Label.new()
	ing_label.text = "Needs: " + _ingredients_text(recipe)
	info.add_child(ing_label)

	if recipe.requires_station:
		var st := Label.new()
		st.text = "(requires workbench)"
		info.add_child(st)

	var craft_btn := Button.new()
	craft_btn.text = "Craft"
	var affordable := CraftingSystem.can_craft(recipe, UIManager.crafting_at_station)
	craft_btn.disabled = not affordable
	craft_btn.pressed.connect(func(): _craft(recipe))
	hbox.add_child(craft_btn)
	return row


func _ingredients_text(recipe: Recipe) -> String:
	var parts: Array[String] = []
	for id in recipe.ingredients:
		var data := InventoryManager.get_item_data(id)
		var have := InventoryManager.get_quantity(id)
		var need := int(recipe.ingredients[id])
		parts.append("%s %d/%d" % [(data.display_name if data else id), have, need])
	return ", ".join(parts)


func _craft(recipe: Recipe) -> void:
	if CraftingSystem.craft(recipe, UIManager.crafting_at_station):
		UIManager.notice("Crafted %s" % recipe.display_name)
		refresh()
	else:
		UIManager.notice("Missing ingredients")


func open() -> void:
	refresh()
	show()


func close() -> void:
	UIManager.crafting_at_station = false
	hide()
