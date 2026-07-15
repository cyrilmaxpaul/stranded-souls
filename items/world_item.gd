extends Area3D
## A collectible sitting in the world. Placed in levels with an item_id/quantity.
## Tints its placeholder cube to the item's color and bobs/spins for visibility.
## Implements the `interact(player)` contract so the player's InteractZone can pick
## it up. Edible items get a subtle glow, poisonous ones a dark tint (per the doc).

@export var item_id: String = "stick"
@export var quantity: int = 1

@onready var mesh: MeshInstance3D = $Mesh

var _base_y: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	add_to_group("interactable")
	_base_y = position.y
	_apply_visual()
	WorldLabel.attach(self, _display_name(), 0.9)


func interact_label() -> String:
	return "Pick up " + _display_name()


func _apply_visual() -> void:
	if mesh == null:
		return
	var data: ItemData = InventoryManager.get_item_data(item_id)
	var mat := StandardMaterial3D.new()
	if data:
		mat.albedo_color = data.color
		if data.effect_type == ItemData.EffectType.POISON:
			mat.emission_enabled = true
			mat.emission = Color(0.1, 0.0, 0.0)  # dark aura: poisonous
		elif data.effect_type == ItemData.EffectType.FOOD:
			mat.emission_enabled = true
			mat.emission = data.color * 0.4        # glow: edible
	else:
		mat.albedo_color = Color(0.9, 0.9, 0.2)
	mesh.material_override = mat


func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 2.0) * 0.1
	mesh.rotate_y(delta * 1.5)


func interact(_player: Node) -> void:
	if InventoryManager.add_item(item_id, quantity):
		AudioManager.play_sfx("res://audio/sfx/pickup.wav")
		UIManager.notice("Picked up %d x %s" % [quantity, _display_name()])
		queue_free()
	else:
		UIManager.notice("Inventory full!")


func _display_name() -> String:
	var data := InventoryManager.get_item_data(item_id)
	return data.display_name if data else item_id
