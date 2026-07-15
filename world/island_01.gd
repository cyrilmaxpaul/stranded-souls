extends Node3D
## Island 1 — "Wreck Shore" (Kael's starting island).
## Builds the environment and content in code (reliable, no fragile hand-authored
## scene) by placing primitive terrain zones and instancing the reusable gameplay
## scenes: pickups, snakes/fishermen, the store NPC, the workbench, and the boat.
## Also owns the island's quest flow and triggers the opening cutscene on first
## entry into PLAYING.
##
## Zone layout (X = east/west, Z = north/south, player looks toward -Z):
##   Beach   around origin        (wrecked boat, spawn)
##   Jungle  to the north (-Z)     (fruit, snakes, sticks/stones)
##   Rocky   north-west            (cave with supplies)
##   Village north-east            (store, workbench, fishermen)

const WorldItem := preload("res://items/world_item.tscn")
const Enemy := preload("res://combat/enemy.tscn")
const StoreNPC := preload("res://trading/store_npc.tscn")
const Boat := preload("res://world/boat.tscn")
const Workbench := preload("res://world/workbench.tscn")
const Campfire := preload("res://world/campfire.tscn")
const OpeningCutscene := preload("res://world/opening_cutscene.gd")

const SNAKE_LOOT := {"snake_skin": 1, "venom": 1, "fish": 1}
const FISHERMAN_LOOT := {"fish": 1, "rope": 1, "knife": 1, "gun_parts": 1}

const BOAT_PARTS := {"hull_patch": 1, "sail_cloth": 1, "oars": 1}

var _content: Node3D
var _opening_started: bool = false
var _parts_ready: bool = false


func get_spawn_point() -> Vector3:
	return Vector3(0, 1, 8)


func _ready() -> void:
	_build_environment()
	_build_terrain()
	_content = Node3D.new()
	_content.name = "Content"
	add_child(_content)
	_populate()
	_decorate()
	_setup_quest()
	GameManager.game_state_changed.connect(_on_game_state_changed)
	GameManager.set_checkpoint(Vector3(0, 1, 8))
	QuestManager.objective_added.connect(_on_objective_added)
	InventoryManager.item_added.connect(_on_item_added)


# --- Environment & terrain -------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.53, 0.72, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -40, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_terrain() -> void:
	# center (with y so the top surface sits at y=0), size, colour.
	# Zones deliberately OVERLAP so there are no seams/gaps to fall through.
	_make_ground(Vector3(0, -0.5, 4), Vector3(34, 1, 24), Color(0.85, 0.78, 0.55))    # beach (sand): z -8..16
	_make_ground(Vector3(0, -0.5, -26), Vector3(46, 1, 44), Color(0.30, 0.50, 0.28))  # jungle: z -48..-4 (overlaps beach)
	_make_ground(Vector3(-28, -0.5, -30), Vector3(24, 1, 26), Color(0.5, 0.5, 0.52))  # rocky (overlaps jungle)
	_make_ground(Vector3(26, -0.5, -6), Vector3(30, 1, 30), Color(0.62, 0.52, 0.38))  # village (overlaps beach)
	# A dark "cave" block in the rocky area (supplies tucked behind it).
	_make_prop(Vector3(-30, 1.5, -34), Vector3(6, 3, 6), Color(0.12, 0.12, 0.14))


func _make_ground(center: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.add_child(_box_mesh(size, color))
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	add_child(body)


func _make_prop(center: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.add_child(_box_mesh(size, color))
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	add_child(body)


func _box_mesh(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	return mesh


# --- Content ---------------------------------------------------------------

func _populate() -> void:
	# The wrecked boat (start/end point) on the beach.
	var boat := Boat.instantiate()
	boat.position = Vector3(0, 0, 0)
	_content.add_child(boat)

	# Beach scraps.
	_spawn_item("stick", 2, Vector3(-6, 0.5, 6))
	_spawn_item("stone", 2, Vector3(6, 0.5, 8))
	_spawn_item("water", 1, Vector3(-9, 0.5, 2))

	# Jungle: edible + poisonous fruit, materials.
	_spawn_item("mango", 2, Vector3(-4, 0.5, -22))
	_spawn_item("coconut", 1, Vector3(5, 0.5, -26))
	_spawn_item("red_berry", 3, Vector3(-10, 0.5, -30))   # poisonous (dark aura)
	_spawn_item("mango", 1, Vector3(12, 0.5, -34))
	_spawn_item("stick", 3, Vector3(0, 0.5, -18))
	_spawn_item("stone", 2, Vector3(-14, 0.5, -24))

	# Rocky cave supplies.
	_spawn_item("gun_metal", 1, Vector3(-30, 0.5, -30))
	_spawn_item("rope", 1, Vector3(-26, 0.5, -32))
	_spawn_item("metal_scrap", 1, Vector3(-33, 0.5, -30))

	# Two snakes in the jungle (combat tutorial). One completes the survive step.
	_spawn_enemy("Snake", 30.0, 10.0, 4.5, SNAKE_LOOT, 9.0, Vector3(-2, 0, -20), _on_snake_died)
	_spawn_enemy("Snake", 30.0, 10.0, 4.5, SNAKE_LOOT, 9.0, Vector3(8, 0, -30), _on_snake_died)

	# Village: store, workbench, and two hostile fishermen.
	var store := StoreNPC.instantiate()
	store.position = Vector3(30, 0, -6)
	_content.add_child(store)

	var bench := Workbench.instantiate()
	bench.position = Vector3(26, 0, -2)
	_content.add_child(bench)

	# Elevated collectibles on top of structures (jump up to grab them).
	_spawn_item("first_aid_kit", 1, Vector3(0, 1.9, 0))    # on the wrecked ship
	_spawn_item("bandages", 1, Vector3(30, 1.6, -6))       # on the store counter
	_spawn_item("gun_metal", 1, Vector3(26, 1.5, -2))      # on the workbench

	_spawn_enemy("Fisherman", 80.0, 15.0, 3.0, FISHERMAN_LOOT, 10.0, Vector3(24, 0, -12), Callable())
	_spawn_enemy("Fisherman", 80.0, 15.0, 3.0, FISHERMAN_LOOT, 10.0, Vector3(32, 0, -14), Callable())

	# Campfire checkpoints: one on the beach near the boat, one near the village.
	var cf1 := Campfire.instantiate()
	cf1.position = Vector3(-4, 0, 6)
	_content.add_child(cf1)
	var cf2 := Campfire.instantiate()
	cf2.position = Vector3(20, 0, 2)
	_content.add_child(cf2)


func _decorate() -> void:
	Scenery.add_water(self, 260.0)
	var keep := [
		Vector3(0, 0, 8), Vector3(0, 0, 0), Vector3(30, 0, -6), Vector3(26, 0, -2),
		Vector3(-4, 0, 6), Vector3(20, 0, 2),
	]
	var lo := Vector2(-34, -46)
	var hi := Vector2(40, 15)
	Scenery.scatter(_content, "tree", 28, lo, hi, keep, 4.0)
	Scenery.scatter(_content, "rock", 16, lo, hi, keep, 3.5)
	Scenery.scatter(_content, "bush", 34, lo, hi, keep, 2.5)
	Scenery.scatter(_content, "grass", 46, lo, hi, keep, 1.5)


func _spawn_item(id: String, qty: int, pos: Vector3) -> void:
	var it := WorldItem.instantiate()
	it.item_id = id
	it.quantity = qty
	it.position = pos
	_content.add_child(it)


func _spawn_enemy(enemy_name: String, hp: float, dmg: float, spd: float,
		loot: Dictionary, detection: float, pos: Vector3, on_death: Callable) -> void:
	var e := Enemy.instantiate()
	e.enemy_name = enemy_name
	e.max_health = hp
	e.attack_damage = dmg
	e.move_speed = spd
	e.loot_table = loot
	e.detection_radius = detection
	e.position = pos
	_content.add_child(e)
	if on_death.is_valid():
		e.died.connect(on_death)


# --- Quest flow ------------------------------------------------------------

func _setup_quest() -> void:
	QuestManager.set_main_quest("repair_boat")
	QuestManager.add_objective("Search the wrecked boat")
	# Make the starter recipes visible so crafting is usable this island.
	for rid in ["wooden_club", "stone_axe", "spear", "poison_dart", "health_tonic", "stamina_shot", "gun", "ammo"]:
		QuestManager.unlock_recipe(rid)


func _on_snake_died(_enemy: Node) -> void:
	QuestManager.complete_objective("Defeat a snake in the jungle")


func _on_objective_added(objective_id: String) -> void:
	UIManager.notice("New task: " + objective_id)


func _on_item_added(item_id: String, _qty: int) -> void:
	# Completing the "craft a weapon" step when the player obtains any weapon.
	var data := InventoryManager.get_item_data(item_id)
	if data and data.category == ItemData.Category.WEAPON:
		QuestManager.complete_objective("Gather sticks/stones and craft a weapon (press K)")
	_check_boat_parts()


## Once all three boat parts are in the pack, advance the objective so the player
## knows to return to the wrecked ship and repair it.
func _check_boat_parts() -> void:
	if _parts_ready:
		return
	if InventoryManager.has_items(BOAT_PARTS):
		_parts_ready = true
		QuestManager.complete_objective("Trade at the village store for boat parts")
		QuestManager.add_objective("Return to the Wrecked Ship and repair it (press E)")


func _on_game_state_changed(new_state: int) -> void:
	# Fire the opening cutscene the first time gameplay actually starts.
	if new_state == GameManager.GameState.PLAYING and not _opening_started:
		_opening_started = true
		var cutscene := OpeningCutscene.new()
		add_child(cutscene)
		cutscene.play()
