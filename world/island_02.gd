extends Node3D
## Island 2 — "Mira's Haven". Introduces Mira's pillars: STEALTH (crouch past
## sleeping wild boars) and a PUZZLE (pull all 3 temple levers — only Mira can).
## Solving opens the chamber and grants the reward; the raft then escapes to the
## reunion island. Built in code, like Island 1.

const WorldItem := preload("res://items/world_item.tscn")
const Enemy := preload("res://combat/enemy.tscn")
const Lever := preload("res://world/lever.tscn")
const Raft := preload("res://world/raft.tscn")
const Campfire := preload("res://world/campfire.tscn")

const BOAR_LOOT := {"hide": 1, "fish": 1}
const REWARD_POS := Vector3(0, 0.6, -24)

var _content: Node3D
var _levers_on: int = 0
var _puzzle_done: bool = false
var _door: Node3D


func _ready() -> void:
	_build_environment()
	_build_terrain()
	_content = Node3D.new()
	_content.name = "Content"
	add_child(_content)
	_populate()
	_decorate()
	_setup_quest()
	QuestManager.objective_added.connect(_on_objective_added)
	InventoryManager.item_added.connect(_on_item_added)
	# Arriving here, the player takes over as Mira.
	GameManager.switch_character(GameManager.CHARACTER_MIRA)
	UIManager.notice("You are now Mira. Crouch (C) to sneak; only you can solve puzzles.")


func get_spawn_point() -> Vector3:
	return Vector3(0, 1, 10)


# --- Environment & terrain -------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.55, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_terrain() -> void:
	_make_ground(Vector3(0, -0.5, 0), Vector3(70, 1, 80), Color(0.32, 0.42, 0.30))   # forest floor
	_make_ground(Vector3(0, -0.5, 8), Vector3(30, 1, 16), Color(0.8, 0.75, 0.55))    # beach (spawn)
	_make_ground(Vector3(0, -0.5, -22), Vector3(24, 1, 20), Color(0.55, 0.53, 0.5))  # temple platform
	# Chamber door — a wall blocking the inner temple until the puzzle is solved.
	_door = _make_solid(Vector3(0, 1, -15), Vector3(10, 3, 1), Color(0.4, 0.38, 0.36))


func _make_ground(center: Vector3, size: Vector3, color: Color) -> void:
	_make_solid(center, size, color)


func _make_solid(center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	add_child(body)
	return body


# --- Content ---------------------------------------------------------------

func _populate() -> void:
	var cf := Campfire.instantiate()
	cf.position = Vector3(-6, 0, 10)
	_content.add_child(cf)

	# Sleeping wild boars guarding the path to the temple (sneak past crouched).
	_spawn_boar(Vector3(-7, 0, -2))
	_spawn_boar(Vector3(7, 0, -4))

	# Three levers in front of the chamber door.
	for i in 3:
		var lever := Lever.instantiate()
		lever.lever_id = i
		lever.position = Vector3(-6 + i * 6, 0, -11)
		lever.activated.connect(_on_lever_activated)
		_content.add_child(lever)

	# A few useful pickups scattered around.
	_spawn_item("stick", 2, Vector3(-10, 0.5, 4))
	_spawn_item("stone", 2, Vector3(10, 0.5, 4))
	_spawn_item("venom", 1, Vector3(-12, 0.5, -6))
	_spawn_item("coconut", 1, Vector3(12, 0.5, -8))

	# The escape raft on the beach (needs the temple reward first).
	var raft := Raft.instantiate()
	raft.position = Vector3(12, 0, 12)
	_content.add_child(raft)


func _decorate() -> void:
	Scenery.add_water(self, 260.0)
	var keep := [
		Vector3(0, 0, 10), Vector3(-6, 0, 10), Vector3(12, 0, 12),
		Vector3(-6, 0, -11), Vector3(0, 0, -11), Vector3(6, 0, -11),
		Vector3(0, 0, -15), Vector3(0, 0, -24), Vector3(-7, 0, -2), Vector3(7, 0, -4),
	]
	var lo := Vector2(-33, -38)
	var hi := Vector2(33, 20)
	Scenery.scatter(_content, "tree", 30, lo, hi, keep, 4.0)
	Scenery.scatter(_content, "rock", 16, lo, hi, keep, 3.5)
	Scenery.scatter(_content, "bush", 36, lo, hi, keep, 2.5)
	Scenery.scatter(_content, "grass", 48, lo, hi, keep, 1.5)


func _spawn_boar(pos: Vector3) -> void:
	var e := Enemy.instantiate()
	e.enemy_name = "Wild Boar"
	e.max_health = 60.0
	e.attack_damage = 20.0
	e.move_speed = 4.0
	e.detection_radius = 7.0
	e.loot_table = BOAR_LOOT
	e.position = pos
	_content.add_child(e)


func _spawn_item(id: String, qty: int, pos: Vector3) -> void:
	var it := WorldItem.instantiate()
	it.item_id = id
	it.quantity = qty
	it.position = pos
	_content.add_child(it)


# --- Puzzle ----------------------------------------------------------------

func _on_lever_activated(_lever: Node) -> void:
	_levers_on += 1
	UIManager.notice("Lever activated (%d/3)" % _levers_on)
	if _levers_on >= 3 and not _puzzle_done:
		_solve_puzzle()


func _solve_puzzle() -> void:
	_puzzle_done = true
	QuestManager.complete_objective("Solve the temple: pull all 3 levers (switch to Mira with T)")
	if is_instance_valid(_door):
		_door.queue_free()  # open the chamber
	InventoryManager.add_credits(30)
	_spawn_item("ancient_map_piece", 1, REWARD_POS)
	_spawn_item("gun_metal", 1, REWARD_POS + Vector3(1.5, 0, 0))
	UIManager.notice("The chamber opens! Claim the reward inside.")


# --- Quest flow ------------------------------------------------------------

func _setup_quest() -> void:
	QuestManager.set_main_quest("escape_mira_island")
	QuestManager.add_objective("Sneak past the wild boars (hold C to crouch)")
	QuestManager.add_objective("Solve the temple: pull all 3 levers (switch to Mira with T)")
	QuestManager.add_objective("Collect the temple reward")
	QuestManager.add_objective("Find the raft and escape to the reunion island")
	for rid in ["poison_dart", "stamina_shot", "health_tonic", "wooden_club", "stone_axe", "spear", "gun", "ammo"]:
		QuestManager.unlock_recipe(rid)


func _on_objective_added(objective_id: String) -> void:
	UIManager.notice("New task: " + objective_id)


func _on_item_added(item_id: String, _qty: int) -> void:
	if item_id == "ancient_map_piece":
		QuestManager.complete_objective("Collect the temple reward")
