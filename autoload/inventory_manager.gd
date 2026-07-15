extends Node
## InventoryManager (autoload singleton)
## The shared inventory both characters draw from (per the design: they find each
## other's items). Holds quantities keyed by item id, enforces a weight limit,
## tracks 4 quick slots, and records which items the player has ever discovered.

signal item_added(item_id: String, quantity: int)
signal item_removed(item_id: String, quantity: int)
signal inventory_changed()
signal quick_slots_changed()
signal weight_limit_reached()
signal credits_changed(amount: int)

const ITEM_DATA_DIR := "res://items/data/"
const WEAPON_DATA_DIR := "res://combat/data/weapons/"
const QUICK_SLOT_COUNT := 4

var max_weight: float = 60.0
## Universal trade currency (earned by selling, spent at stores).
var credits: int = 0
## Manually-equipped weapon id ("" = auto-pick best melee). Set by quick-using a
## weapon. Read via get_active_weapon().
var equipped_weapon_id: String = ""

# item_id -> quantity
var items: Dictionary = {}
# item_id -> ItemData resource
var item_db: Dictionary = {}
# weapon_id -> Weapon resource
var weapon_db: Dictionary = {}
# item_id -> true (ever seen)
var discovered_items: Dictionary = {}
# fixed-size array of item ids (or "" for empty)
var quick_slots: Array[String] = ["", "", "", ""]


func _ready() -> void:
	_load_item_database()
	_load_weapon_database()


func _load_weapon_database() -> void:
	var dir := DirAccess.open(WEAPON_DATA_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var w: Weapon = load(WEAPON_DATA_DIR + file_name)
			if w and not w.id.is_empty():
				weapon_db[w.id] = w
		file_name = dir.get_next()
	dir.list_dir_end()


func get_weapon_data(weapon_id: String) -> Weapon:
	return weapon_db.get(weapon_id, null)


## Highest-damage melee weapon the player currently holds (null if none — the
## controller falls back to bare fists). Used for auto-equip.
func get_best_melee_weapon() -> Weapon:
	var best: Weapon = null
	for id in items:
		var w: Weapon = weapon_db.get(id, null)
		if w == null or w.weapon_type != Weapon.WeaponType.MELEE:
			continue
		if best == null or w.damage > best.damage:
			best = w
	return best


## The weapon the player is actually wielding: the manually-equipped one if still
## held, otherwise the best melee weapon (or null = fists).
func get_active_weapon() -> Weapon:
	if equipped_weapon_id != "" and has_item(equipped_weapon_id) and weapon_db.has(equipped_weapon_id):
		return weapon_db[equipped_weapon_id]
	return get_best_melee_weapon()


func equip_weapon(weapon_id: String) -> bool:
	if not weapon_db.has(weapon_id) or not has_item(weapon_id):
		return false
	equipped_weapon_id = weapon_id
	inventory_changed.emit()
	return true


func _load_item_database() -> void:
	var dir := DirAccess.open(ITEM_DATA_DIR)
	if dir == null:
		push_warning("InventoryManager: item data dir not found: " + ITEM_DATA_DIR)
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var res: ItemData = load(ITEM_DATA_DIR + file_name)
			if res and not res.id.is_empty():
				item_db[res.id] = res
		file_name = dir.get_next()
	dir.list_dir_end()


func get_item_data(item_id: String) -> ItemData:
	return item_db.get(item_id, null)


# --- Weight ----------------------------------------------------------------

func total_weight() -> float:
	var w := 0.0
	for id in items:
		var data := get_item_data(id)
		if data:
			w += data.weight * items[id]
	return w


func can_carry(item_id: String, quantity: int) -> bool:
	var data := get_item_data(item_id)
	if data == null:
		return true
	return total_weight() + data.weight * quantity <= max_weight


# --- Add / remove ----------------------------------------------------------

func add_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0:
		return false
	if not can_carry(item_id, quantity):
		weight_limit_reached.emit()
		return false
	items[item_id] = get_quantity(item_id) + quantity
	discovered_items[item_id] = true
	item_added.emit(item_id, quantity)
	inventory_changed.emit()
	return true


func remove_item(item_id: String, quantity: int = 1) -> bool:
	if get_quantity(item_id) < quantity:
		return false
	items[item_id] -= quantity
	if items[item_id] <= 0:
		items.erase(item_id)
	item_removed.emit(item_id, quantity)
	inventory_changed.emit()
	return true


func get_quantity(item_id: String) -> int:
	return items.get(item_id, 0)


func has_item(item_id: String, quantity: int = 1) -> bool:
	return get_quantity(item_id) >= quantity


## Check a whole ingredient set, e.g. {"stick": 1, "venom": 1}.
func has_items(requirements: Dictionary) -> bool:
	for id in requirements:
		if get_quantity(id) < int(requirements[id]):
			return false
	return true


## Consume a whole ingredient set atomically (checks first).
func consume(requirements: Dictionary) -> bool:
	if not has_items(requirements):
		return false
	for id in requirements:
		remove_item(id, int(requirements[id]))
	return true


# --- Currency --------------------------------------------------------------

func add_credits(amount: int) -> void:
	if amount <= 0:
		return
	credits += amount
	credits_changed.emit(credits)


func spend_credits(amount: int) -> bool:
	if amount <= 0 or credits < amount:
		return false
	credits -= amount
	credits_changed.emit(credits)
	return true


## Sell an item at its trade value, crediting the player.
func sell_item(item_id: String, quantity: int = 1) -> bool:
	if not has_item(item_id, quantity):
		return false
	var data := get_item_data(item_id)
	var value := (data.trade_value if data else 1) * quantity
	if not remove_item(item_id, quantity):
		return false
	add_credits(value)
	return true


# --- Quick slots -----------------------------------------------------------

func assign_quick_slot(index: int, item_id: String) -> void:
	if index < 0 or index >= QUICK_SLOT_COUNT:
		return
	quick_slots[index] = item_id
	quick_slots_changed.emit()


## Use the item in a quick slot (delegates its effect to the active player).
func use_quick_slot(index: int) -> void:
	if index < 0 or index >= QUICK_SLOT_COUNT:
		return
	var item_id := quick_slots[index]
	if item_id.is_empty() or not has_item(item_id):
		return
	# A weapon in a quick slot equips/selects it instead of consuming it.
	if weapon_db.has(item_id):
		if equip_weapon(item_id):
			var wdata := get_item_data(item_id)
			UIManager.notice("Equipped %s" % (wdata.display_name if wdata else item_id))
		return
	var data := get_item_data(item_id)
	if data and data.is_consumable():
		if _apply_consumable(data):
			remove_item(item_id, 1)


func _apply_consumable(data: ItemData) -> bool:
	var stats := GameManager.get_active_stats()
	if stats == null:
		return false
	match data.effect_type:
		ItemData.EffectType.FOOD:
			stats.consume_food(data.effect_amount)
		ItemData.EffectType.MEDICINE:
			stats.use_medicine(data.effect_amount)
		ItemData.EffectType.STAMINA:
			stats.restore_stamina(data.effect_amount)
		ItemData.EffectType.POISON:
			stats.take_damage(data.effect_amount)  # e.g. eating a poisonous berry
		_:
			return false
	return true


# --- Save / load -----------------------------------------------------------

func to_save_array() -> Array:
	var out: Array = []
	for id in items:
		out.append({"item_id": id, "quantity": items[id]})
	return out


func load_from_save_array(arr: Array) -> void:
	items.clear()
	for entry in arr:
		if typeof(entry) == TYPE_DICTIONARY and entry.has("item_id"):
			items[entry["item_id"]] = int(entry.get("quantity", 1))
			discovered_items[entry["item_id"]] = true
	inventory_changed.emit()
