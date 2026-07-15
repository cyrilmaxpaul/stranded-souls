class_name StoreUI
extends Control
## Trading screen. Left column = the player's sellable inventory (sell at each
## item's trade value); right column = the store's stock (buy with credits).
## Reads the active store from UIManager.current_store when opened.

var _title_label: Label
var _credits_label: Label
var _sell_list: VBoxContainer
var _buy_list: VBoxContainer
var _store: StoreData


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	InventoryManager.inventory_changed.connect(_on_changed)
	InventoryManager.credits_changed.connect(_on_credits)
	hide()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(720, 540)
	panel.position = Vector2(-360, -270)
	add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	_title_label = Label.new()
	_title_label.text = "STORE"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)
	_credits_label = Label.new()
	header.add_child(_credits_label)
	var close := Button.new()
	close.text = "X"
	close.pressed.connect(func(): UIManager.close_screen("store"))
	header.add_child(close)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(columns)

	columns.add_child(_make_column("SELL", true))
	columns.add_child(_make_column("BUY", false))


func _make_column(title: String, is_sell: bool) -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.custom_minimum_size = Vector2(340, 0)
	var lbl := Label.new()
	lbl.text = title
	col.add_child(lbl)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 440)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	if is_sell:
		_sell_list = list
	else:
		_buy_list = list
	return col


func refresh() -> void:
	if _sell_list == null or _buy_list == null:
		return
	_credits_label.text = "Credits: %d" % InventoryManager.credits
	_title_label.text = _store.store_name if _store else "STORE"
	_refresh_sell()
	_refresh_buy()


func _refresh_sell() -> void:
	for c in _sell_list.get_children():
		c.queue_free()
	if InventoryManager.items.is_empty():
		var e := Label.new()
		e.text = "(nothing to sell)"
		_sell_list.add_child(e)
		return
	for item_id in InventoryManager.items:
		var data := InventoryManager.get_item_data(item_id)
		var qty: int = InventoryManager.items[item_id]
		var value := data.trade_value if data else 1
		var row := HBoxContainer.new()
		var name_lbl := Label.new()
		name_lbl.text = "%s x%d" % [(data.display_name if data else item_id), qty]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)
		var btn := Button.new()
		btn.text = "Sell (%d)" % value
		var id: String = item_id
		btn.pressed.connect(func(): _sell(id))
		row.add_child(btn)
		_sell_list.add_child(row)


func _refresh_buy() -> void:
	for c in _buy_list.get_children():
		c.queue_free()
	if _store == null or _store.stock.is_empty():
		var e := Label.new()
		e.text = "(no stock)"
		_buy_list.add_child(e)
		return
	for item_id in _store.stock:
		var data := InventoryManager.get_item_data(item_id)
		var cost := int(_store.stock[item_id])
		var row := HBoxContainer.new()
		var name_lbl := Label.new()
		name_lbl.text = data.display_name if data else item_id
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)
		var btn := Button.new()
		btn.text = "Buy (%d)" % cost
		btn.disabled = InventoryManager.credits < cost
		var id: String = item_id
		var c := cost
		btn.pressed.connect(func(): _buy(id, c))
		row.add_child(btn)
		_buy_list.add_child(row)


func _sell(item_id: String) -> void:
	if InventoryManager.sell_item(item_id, 1):
		AudioManager.play_sfx("res://audio/sfx/ui_click.wav")


func _buy(item_id: String, cost: int) -> void:
	if InventoryManager.credits < cost:
		UIManager.notice("Not enough credits")
		return
	if not InventoryManager.can_carry(item_id, 1):
		UIManager.notice("Too heavy to carry")
		return
	if InventoryManager.spend_credits(cost):
		InventoryManager.add_item(item_id, 1)
		AudioManager.play_sfx("res://audio/sfx/ui_click.wav")


func _on_changed() -> void:
	if visible:
		refresh()


func _on_credits(_amount: int) -> void:
	if visible:
		refresh()


func open() -> void:
	_store = UIManager.current_store as StoreData
	refresh()
	show()


func close() -> void:
	hide()
