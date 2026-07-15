extends CharacterBody3D
## EnemyAI — state-machine enemy per the design doc (IDLE / PATROL / CHASE /
## ATTACK / HURT / DEATH). Uses a NavigationAgent3D for pathfinding when a
## NavigationRegion3D is baked in the level, and falls back to steering straight
## at the player when no navmesh is present, so it works in the placeholder level.

signal died(enemy: Node)

enum State { IDLE, PATROL, CHASE, ATTACK, HURT, DEATH }

@export var enemy_name: String = "Snake"
@export var max_health: float = 30.0
@export var detection_radius: float = 10.0
@export var attack_range: float = 2.0
@export var move_speed: float = 3.5
@export var attack_damage: float = 10.0
@export var attack_cooldown: float = 1.5
## item_id -> quantity dropped on death.
@export var loot_table: Dictionary = {"snake_skin": 1}
@export var patrol_points: Array[Vector3] = []

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var hurtbox: Area3D = $Hurtbox
@onready var attack_hitbox: Area3D = $AttackHitbox
@onready var body_mesh: MeshInstance3D = $Body

var current_state: int = State.IDLE
var health: float
var target: Node3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 20.0)
var _attack_cd_remaining: float = 0.0
var _patrol_index: int = 0

# Shared across enemies so the combat camera only reverts when the LAST engaged
# enemy disengages.
static var _engaged_count: int = 0


var _material: StandardMaterial3D
var _base_color := Color(0.7, 0.25, 0.2)


func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	if hurtbox and hurtbox.has_signal("damage_received"):
		hurtbox.damage_received.connect(_on_damage_received)
	current_state = State.PATROL if patrol_points.size() > 0 else State.IDLE
	_tint(_base_color)
	WorldLabel.attach(self, enemy_name, 2.0)


func _tint(c: Color) -> void:
	if body_mesh:
		_material = StandardMaterial3D.new()
		_material.albedo_color = c
		body_mesh.material_override = _material


func _flash() -> void:
	if _material == null:
		return
	_material.albedo_color = Color(1, 1, 1)
	var t := create_tween()
	t.tween_property(_material, "albedo_color", _base_color, 0.25)


func _physics_process(delta: float) -> void:
	if current_state == State.DEATH:
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0
	_attack_cd_remaining = maxf(_attack_cd_remaining - delta, 0.0)

	match current_state:
		State.IDLE:
			velocity.x = 0.0
			velocity.z = 0.0
			_check_for_player()
		State.PATROL:
			_patrol(delta)
			_check_for_player()
		State.CHASE:
			_chase(delta)
		State.ATTACK:
			_attack_state(delta)
		State.HURT:
			velocity.x = 0.0
			velocity.z = 0.0

	move_and_slide()


func _get_player() -> Node3D:
	var players := get_tree().get_nodes_in_group("player")
	return players[0] if players.size() > 0 else null


func _distance_to_player() -> float:
	if target == null:
		return INF
	return global_position.distance_to(target.global_position)


func _check_for_player() -> void:
	var p := _get_player()
	if p == null:
		return
	# Crouching (with the character's stealth bonus) shrinks our detection radius.
	var eff := detection_radius
	if "is_crouching" in p and p.is_crouching:
		var st := GameManager.get_active_stats()
		var bonus := st.stealth_bonus if st else 0.0
		eff = maxf(2.0, detection_radius - bonus - 2.0)
	if global_position.distance_to(p.global_position) <= eff:
		target = p
		_enter_chase()


func _enter_chase() -> void:
	if current_state == State.CHASE:
		return
	_change_state(State.CHASE)
	_engaged_count += 1
	if _engaged_count == 1:
		CameraManager.switch_camera_mode(CameraManager.CameraMode.COMBAT, 0.6)
	AudioManager.play_sfx("res://audio/sfx/enemy_alert.wav")


func _leave_combat() -> void:
	_engaged_count = maxi(_engaged_count - 1, 0)
	if _engaged_count == 0:
		CameraManager.switch_camera_mode(CameraManager.CameraMode.OPEN_WORLD, 0.8)


func _patrol(delta: float) -> void:
	if patrol_points.is_empty():
		current_state = State.IDLE
		return
	var dest := patrol_points[_patrol_index]
	var to_dest := dest - global_position
	to_dest.y = 0
	if to_dest.length() < 0.5:
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
		return
	_steer(to_dest.normalized(), move_speed * 0.5, delta)


func _chase(delta: float) -> void:
	if target == null or _distance_to_player() > detection_radius * 1.6:
		target = null
		_leave_combat()
		_change_state(State.IDLE)
		return
	if _distance_to_player() <= attack_range:
		_change_state(State.ATTACK)
		return
	# Prefer navmesh path; fall back to a direct beeline when no navmesh is baked.
	nav_agent.target_position = target.global_position
	var next := nav_agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0
	if dir.length() < 0.3:
		dir = target.global_position - global_position
		dir.y = 0
	_steer(dir.normalized(), move_speed, delta)


func _steer(dir: Vector3, speed: float, delta: float) -> void:
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 8.0 * delta)


func _attack_state(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if target == null or _distance_to_player() > attack_range * 1.2:
		_change_state(State.CHASE)
		return
	# Face the player.
	var to_p := target.global_position - global_position
	to_p.y = 0
	if to_p.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), 10.0 * delta)
	if _attack_cd_remaining <= 0.0:
		_perform_attack()


func _perform_attack() -> void:
	_attack_cd_remaining = attack_cooldown
	attack_hitbox.activate(attack_damage)
	AudioManager.play_sfx("res://audio/sfx/enemy_attack.wav")
	await get_tree().create_timer(0.25).timeout
	if is_instance_valid(attack_hitbox):
		attack_hitbox.deactivate()


func _on_damage_received(amount: float, _source: Node) -> void:
	if current_state == State.DEATH:
		return
	health -= amount
	_flash()
	AudioManager.play_sfx("res://audio/sfx/enemy_hurt.wav")
	if health <= 0.0:
		_die()
	else:
		if target == null:
			target = _get_player()
			_enter_chase()
		_change_state(State.HURT)
		await get_tree().create_timer(0.4).timeout
		if current_state == State.HURT:
			_change_state(State.CHASE)


func _die() -> void:
	_change_state(State.DEATH)
	if target != null:
		_leave_combat()
	_drop_loot()
	AudioManager.play_sfx("res://audio/sfx/enemy_death.wav")
	died.emit(self)
	# Brief delay so any death SFX/anim can play before removal.
	await get_tree().create_timer(0.5).timeout
	queue_free()


func _drop_loot() -> void:
	if loot_table.is_empty():
		return
	var scene: PackedScene = load("res://items/world_item.tscn")
	var host := get_tree().current_scene
	if host == null:
		return
	var i := 0
	for item_id in loot_table:
		var it := scene.instantiate()
		it.item_id = item_id
		it.quantity = int(loot_table[item_id])
		# Scatter the drops around the body so they're visible and pickable.
		var ang := float(i) * 2.2
		it.position = global_position + Vector3(cos(ang) * 0.9, 0.7, sin(ang) * 0.9)
		host.add_child(it)
		i += 1
	UIManager.notice("%s dropped loot — grab it!" % enemy_name)


func _change_state(new_state: int) -> void:
	current_state = new_state
