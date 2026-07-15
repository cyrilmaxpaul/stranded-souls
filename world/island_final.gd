extends Node3D
## Island 3 — "Twin Peaks" (reunion + boss). Kael and Mira reunite (cutscene),
## then fight through terrorist grunts to a boss arena. The Terrorist Leader has
## 500 HP and 3 escalating phases; switch freely between characters (T / Swap).
## Defeating the boss yields the Yacht Key and triggers the ending.

const Enemy := preload("res://combat/enemy.tscn")
const WorldItem := preload("res://items/world_item.tscn")
const Campfire := preload("res://world/campfire.tscn")

const BOSS_MAX := 500.0
const GRUNT_LOOT := {"ammo": 2, "gun_parts": 1}
const BOSS_LOOT := {"yacht_key": 1}

var _content: Node3D
var _boss: Node = null
var _boss_phase: int = 1
var _boss_engaged: bool = false
var _ended: bool = false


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
	call_deferred("_play_reunion")


func get_spawn_point() -> Vector3:
	return Vector3(0, 1, 14)


# --- Environment & terrain -------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.4, 0.5)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 20, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_terrain() -> void:
	_solid(Vector3(0, -0.5, -8), Vector3(60, 1, 80), Color(0.33, 0.4, 0.32))   # main ground
	_solid(Vector3(0, -0.5, 12), Vector3(28, 1, 16), Color(0.75, 0.7, 0.5))    # arrival beach
	_solid(Vector3(0, -0.5, -34), Vector3(34, 1, 22), Color(0.45, 0.4, 0.4))   # boss arena floor
	# Two "peaks" for flavour.
	_solid(Vector3(-22, 4, -20), Vector3(10, 10, 10), Color(0.4, 0.42, 0.45))
	_solid(Vector3(22, 5, -24), Vector3(10, 12, 10), Color(0.4, 0.42, 0.45))
	# Arena side walls.
	_solid(Vector3(-16, 1.5, -34), Vector3(1, 4, 22), Color(0.35, 0.32, 0.32))
	_solid(Vector3(16, 1.5, -34), Vector3(1, 4, 22), Color(0.35, 0.32, 0.32))


func _solid(center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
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
	cf.position = Vector3(-6, 0, 12)
	_content.add_child(cf)

	# Grunts guarding the approach to the arena.
	_spawn_grunt(Vector3(-6, 0, 0))
	_spawn_grunt(Vector3(7, 0, -4))
	_spawn_grunt(Vector3(0, 0, -12))

	_spawn_item("mango", 2, Vector3(-10, 0.5, 6))
	_spawn_item("bandages", 1, Vector3(10, 0.5, 4))
	_spawn_item("stone", 3, Vector3(-4, 0.5, -6))

	# Boss (dormant until the player enters the arena).
	_boss = Enemy.instantiate()
	_boss.enemy_name = "Terrorist Leader"
	_boss.max_health = BOSS_MAX
	_boss.attack_damage = 25.0
	_boss.move_speed = 3.5
	_boss.attack_cooldown = 1.6
	_boss.detection_radius = 1.0  # dormant
	_boss.loot_table = BOSS_LOOT
	_boss.position = Vector3(0, 0, -40)
	_boss.scale = Vector3(1.7, 1.7, 1.7)
	_content.add_child(_boss)
	_boss.died.connect(_on_boss_defeated)

	# Arena entrance trigger.
	var arena := Area3D.new()
	arena.collision_layer = 0
	arena.collision_mask = 2  # player body
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 6, 4)
	shape.shape = box
	arena.add_child(shape)
	arena.position = Vector3(0, 2, -22)
	arena.body_entered.connect(_on_arena_entered)
	_content.add_child(arena)


func _spawn_grunt(pos: Vector3) -> void:
	var e := Enemy.instantiate()
	e.enemy_name = "Terrorist Grunt"
	e.max_health = 100.0
	e.attack_damage = 20.0
	e.move_speed = 3.5
	e.detection_radius = 11.0
	e.loot_table = GRUNT_LOOT
	e.position = pos
	_content.add_child(e)


func _spawn_item(id: String, qty: int, pos: Vector3) -> void:
	var it := WorldItem.instantiate()
	it.item_id = id
	it.quantity = qty
	it.position = pos
	_content.add_child(it)


func _decorate() -> void:
	Scenery.add_water(self, 280.0)
	var keep := [
		Vector3(0, 0, 14), Vector3(-6, 0, 12), Vector3(0, 0, -40),
		Vector3(-6, 0, 0), Vector3(7, 0, -4), Vector3(0, 0, -12),
	]
	var lo := Vector2(-28, -30)
	var hi := Vector2(28, 18)
	Scenery.scatter(_content, "tree", 24, lo, hi, keep, 4.0)
	Scenery.scatter(_content, "rock", 14, lo, hi, keep, 3.5)
	Scenery.scatter(_content, "bush", 30, lo, hi, keep, 2.5)
	Scenery.scatter(_content, "grass", 40, lo, hi, keep, 1.5)


# --- Boss phases -----------------------------------------------------------

func _process(_delta: float) -> void:
	if _boss_engaged and is_instance_valid(_boss):
		_check_boss_phases()


func _check_boss_phases() -> void:
	var frac: float = _boss.health / BOSS_MAX
	if _boss_phase == 1 and frac <= 0.66:
		_advance_phase(2)
	elif _boss_phase == 2 and frac <= 0.33:
		_advance_phase(3)


func _advance_phase(p: int) -> void:
	_boss_phase = p
	_boss.attack_cooldown = maxf(0.6, _boss.attack_cooldown - 0.4)
	_boss.move_speed += 1.2
	_boss.attack_damage += 8.0
	CameraManager.punch_shake(0.3, 0.4)
	var hint := "Try switching characters (T) to keep the pressure on!"
	UIManager.notice("The Terrorist Leader enters phase %d! %s" % [p, hint])


# --- Cutscenes & flow ------------------------------------------------------

func _play_reunion() -> void:
	GameManager.begin_cutscene()
	UIManager.show_cinematic_bars()
	CameraManager.switch_camera_mode(CameraManager.CameraMode.CUTSCENE, 0.5)
	await DialogueManager.play_sequence([
		{"speaker": "Mira", "text": "Kael?! Is that really you?", "duration": 3.0},
		{"speaker": "Kael", "text": "Mira! I thought I'd lost you...", "duration": 3.0},
		{"speaker": "", "text": "Reunited at last — but this island belongs to someone else.", "duration": 3.0},
	])
	UIManager.hide_cinematic_bars()
	CameraManager.switch_camera_mode(CameraManager.CameraMode.OPEN_WORLD, 0.8)
	GameManager.end_cutscene()
	UIManager.notice("You can now switch freely between Kael and Mira (T / Swap).")


func _on_arena_entered(body: Node) -> void:
	if _boss_engaged or not body.is_in_group("player"):
		return
	_boss_engaged = true
	_boss_intro()


func _boss_intro() -> void:
	GameManager.begin_cutscene()
	UIManager.show_cinematic_bars()
	CameraManager.switch_camera_mode(CameraManager.CameraMode.CUTSCENE, 0.4)
	await DialogueManager.play_sequence([
		{"speaker": "Terrorist Leader", "text": "No one leaves this island alive!", "duration": 3.0},
	])
	UIManager.hide_cinematic_bars()
	CameraManager.switch_camera_mode(CameraManager.CameraMode.COMBAT, 0.6)
	GameManager.end_cutscene()
	if is_instance_valid(_boss):
		_boss.detection_radius = 45.0  # engage
	QuestManager.complete_objective("Fight through the compound to the boss arena")
	QuestManager.add_objective("Defeat the Terrorist Leader")


func _on_boss_defeated(_enemy: Node) -> void:
	if _ended:
		return
	_ended = true
	QuestManager.complete_objective("Defeat the Terrorist Leader")
	call_deferred("_play_ending")


func _play_ending() -> void:
	GameManager.begin_cutscene()
	UIManager.show_cinematic_bars()
	CameraManager.switch_camera_mode(CameraManager.CameraMode.CUTSCENE, 0.6)
	await DialogueManager.play_sequence([
		{"speaker": "", "text": "The Yacht Key is yours. The way home is open.", "duration": 3.0},
		{"speaker": "Kael", "text": "Let's go home.", "duration": 2.5},
		{"speaker": "", "text": "You sail into the sunset together.  —  Demo Complete —", "duration": 4.0},
	])
	UIManager.hide_cinematic_bars()
	GameManager.end_cutscene()
	SaveManager.save_game(0)
	UIManager.toggle_screen("main_menu")


# --- Quest -----------------------------------------------------------------

func _setup_quest() -> void:
	QuestManager.set_main_quest("reunite_and_escape")
	QuestManager.add_objective("Fight through the compound to the boss arena")
	for rid in ["poison_dart", "stamina_shot", "health_tonic", "wooden_club", "stone_axe", "spear"]:
		QuestManager.unlock_recipe(rid)


func _on_objective_added(objective_id: String) -> void:
	UIManager.notice("New task: " + objective_id)
