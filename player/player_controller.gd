extends CharacterBody3D
## PlayerController — follow-behind third-person controller.
##
## Movement is relative to the CAMERA (screen-relative), and only the Visual node
## turns to face movement — the body never rotates, so the camera (a child of the
## body) is NOT dragged around. Camera yaw is controlled purely by drag input.
##
## Combat: bare fists always work; the best melee weapon in the inventory is used
## automatically. Attacking briefly auto-faces the nearest enemy so hits land, and
## produces visible feedback (enemy flash + floating damage numbers).

signal interacted(target: Node)

const HUNGER_TICK_SECONDS := 10.0
const HUNGER_PER_TICK := 1.0
const SPRINT_STAMINA_PER_SEC := 12.0
const JUMP_STAMINA := 5.0
const DODGE_STAMINA := 15.0
const DODGE_DURATION := 0.4
const DODGE_SPEED := 12.0
const ATTACK_WINDOW := 0.3
const AUTO_FACE_RANGE := 5.0
const AUTO_RUN_SPEED := 9.0

@onready var visual: Node3D = $Visual
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var interact_zone: Area3D = $InteractZone
@onready var attack_hitbox: Area3D = $Visual/AttackHitbox
@onready var hurtbox: Area3D = $Hurtbox
@onready var body_mesh: MeshInstance3D = $Visual/Body

var stats: PlayerStats
var external_move_input: Vector2 = Vector2.ZERO   # set by the touch joystick
var is_crouching: bool = false                    # read by enemies for stealth
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 20.0)
var _hunger_accum: float = 0.0
var _is_dodging: bool = false
var _invincible: bool = false
var _is_attacking: bool = false
var _current_lane: int = 0
var _nearby_interactables: Array[Node] = []
var _current_prompt_target: Node = null
var _weapon_pivot: Node3D
var _weapon_mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("player")
	stats = GameManager.get_active_stats()
	GameManager.register_player(self)
	GameManager.character_switched.connect(_on_character_switched)

	CameraManager.register_rig(camera_pivot, spring_arm, camera)
	CameraManager.switch_camera_mode(CameraManager.CameraMode.OPEN_WORLD, 0.0)

	interact_zone.body_entered.connect(_on_interactable_entered)
	interact_zone.body_exited.connect(_on_interactable_exited)
	interact_zone.area_entered.connect(_on_interactable_entered)
	interact_zone.area_exited.connect(_on_interactable_exited)

	if hurtbox and hurtbox.has_signal("damage_received"):
		hurtbox.damage_received.connect(_on_damage_received)

	if stats:
		stats.died.connect(_on_died)
	_apply_character_color()
	_build_weapon_mesh()
	InventoryManager.inventory_changed.connect(_update_weapon_visual)
	_update_weapon_visual()


## A placeholder "held weapon" box in the hand — shown when a melee weapon is
## equipped, tinted to the weapon's colour, and swung during an attack.
func _build_weapon_mesh() -> void:
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.4, 1.15, 0.0)
	_weapon_pivot.rotation.x = deg_to_rad(-25)
	visual.add_child(_weapon_pivot)
	_weapon_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.85)
	_weapon_mesh.mesh = bm
	_weapon_mesh.position = Vector3(0, 0, -0.45)
	_weapon_pivot.add_child(_weapon_mesh)


func _update_weapon_visual() -> void:
	if _weapon_mesh == null:
		return
	var w := InventoryManager.get_best_melee_weapon()
	if w == null:
		_weapon_mesh.visible = false
		return
	_weapon_mesh.visible = true
	var data := InventoryManager.get_item_data(w.id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = data.color if data else Color(0.6, 0.6, 0.6)
	_weapon_mesh.material_override = mat
	_weapon_mesh.scale = Vector3(1, 1, clampf(w.attack_range / 2.2, 0.8, 1.7))


func _on_character_switched(_id: String) -> void:
	if stats and stats.died.is_connected(_on_died):
		stats.died.disconnect(_on_died)
	stats = GameManager.get_active_stats()
	if stats:
		stats.died.connect(_on_died)
	_apply_character_color()


func _apply_character_color() -> void:
	if body_mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.5, 0.7) if GameManager.current_character_id == GameManager.CHARACTER_MAN \
		else Color(0.2, 0.6, 0.55)
	body_mesh.material_override = mat


# --- Input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.state != GameManager.GameState.PLAYING:
		return
	if event.is_action_pressed("jump"):
		_try_jump()
	elif event.is_action_pressed("dodge"):
		_try_dodge()
	elif event.is_action_pressed("attack_light"):
		_try_attack(false)
	elif event.is_action_pressed("attack_heavy"):
		_try_attack(true)
	elif event.is_action_pressed("throw"):
		_try_throw()
	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event.is_action_pressed("switch_character"):
		GameManager.switch_character(GameManager.other_character())
	elif event is InputEventMouseMotion and (Input.get_mouse_button_mask() & MOUSE_BUTTON_MASK_RIGHT):
		# Desktop: hold right mouse button and drag to rotate the camera.
		if CameraManager.control_profile.get("allow_rotate", false):
			CameraManager.add_yaw(-event.relative.x * 0.005)
			CameraManager.add_pitch(event.relative.y * 0.005)


func _physics_process(delta: float) -> void:
	if GameManager.state != GameManager.GameState.PLAYING or stats == null:
		_update_interact_prompt()
		return
	_process_hunger(delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var profile := CameraManager.control_profile
	if profile.get("auto_run", false):
		_move_auto_runner(delta)
	else:
		_move_free(delta)

	move_and_slide()
	_update_interact_prompt()


func _process_hunger(delta: float) -> void:
	_hunger_accum += delta
	if _hunger_accum >= HUNGER_TICK_SECONDS:
		_hunger_accum -= HUNGER_TICK_SECONDS
		stats.drain_hunger(HUNGER_PER_TICK)
	if not Input.is_action_pressed("sprint"):
		stats.restore_stamina(8.0 * delta)


func _get_move_vector() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	v += external_move_input
	return v.limit_length(1.0)


## World-space ground direction from screen-relative input, using the CAMERA's
## actual orientation so "up" is always away from the camera.
func _camera_relative_dir(input: Vector2) -> Vector3:
	var basis := camera.global_transform.basis
	var fwd := -basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var rgt := basis.x
	rgt.y = 0.0
	rgt = rgt.normalized()
	return (rgt * input.x + fwd * (-input.y))


func _move_free(delta: float) -> void:
	if _is_dodging:
		return
	var input := _get_move_vector()
	var dir := _camera_relative_dir(input)

	var sprinting := Input.is_action_pressed("sprint") and input.length() > 0.1
	if sprinting and not stats.use_stamina(SPRINT_STAMINA_PER_SEC * delta):
		sprinting = false
	var speed: float = stats.sprint_speed if sprinting else stats.move_speed
	is_crouching = Input.is_action_pressed("crouch")
	if is_crouching:
		speed *= 0.5

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if dir.length() > 0.1:
		_face_direction(dir, delta)


func _face_direction(dir: Vector3, delta: float) -> void:
	var target := atan2(dir.x, dir.z)
	visual.rotation.y = lerp_angle(visual.rotation.y, target, 14.0 * delta)


func _move_auto_runner(delta: float) -> void:
	if Input.is_action_just_pressed("move_left"):
		_current_lane = maxi(_current_lane - 1, -1)
	elif Input.is_action_just_pressed("move_right"):
		_current_lane = mini(_current_lane + 1, 1)
	var fwd := _camera_relative_dir(Vector2(0, -1))
	velocity.x = fwd.x * AUTO_RUN_SPEED
	velocity.z = fwd.z * AUTO_RUN_SPEED
	_face_direction(fwd, delta)


# --- Actions ---------------------------------------------------------------

func _try_jump() -> void:
	if is_on_floor() and stats.use_stamina(JUMP_STAMINA):
		velocity.y = stats.jump_force


func _try_dodge() -> void:
	if _is_dodging or not is_on_floor():
		return
	if not stats.use_stamina(DODGE_STAMINA):
		return
	_is_dodging = true
	_invincible = true
	var input := _get_move_vector()
	var dir := _camera_relative_dir(input) if input.length() > 0.1 else -visual.global_transform.basis.z
	velocity.x = dir.x * DODGE_SPEED
	velocity.z = dir.z * DODGE_SPEED
	AudioManager.play_sfx("res://audio/sfx/dodge.wav")
	await get_tree().create_timer(DODGE_DURATION).timeout
	_is_dodging = false
	_invincible = false


func current_melee_damage() -> float:
	var base := stats.attack_power
	var weapon := InventoryManager.get_best_melee_weapon()
	if weapon:
		return maxf(base, weapon.damage)
	return base


func _try_attack(heavy: bool) -> void:
	if _is_attacking or stats == null:
		return
	if heavy and not stats.use_stamina(10.0):
		return
	_is_attacking = true
	_auto_face_enemy()
	var damage := current_melee_damage() * (1.8 if heavy else 1.0)
	attack_hitbox.activate(damage)
	_swing_feedback()
	AudioManager.play_sfx("res://audio/sfx/melee_swing.wav")
	await get_tree().create_timer(ATTACK_WINDOW).timeout
	if is_instance_valid(attack_hitbox):
		attack_hitbox.deactivate()
	_is_attacking = false


## Turn to face the closest enemy within range so melee lands reliably.
func _auto_face_enemy() -> void:
	var closest := _nearest_enemy(AUTO_FACE_RANGE)
	if closest:
		var to := closest.global_position - global_position
		to.y = 0.0
		if to.length() > 0.1:
			visual.rotation.y = atan2(to.x, to.z)


func _nearest_enemy(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e):
			continue
		var d := global_position.distance_to((e as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _swing_feedback() -> void:
	# Body lunge sells the effort; the held weapon swings in an arc if equipped
	# (otherwise it's a bare-fist punch — lunge only).
	var t := create_tween()
	t.tween_property(body_mesh, "position:z", -0.35, 0.08)
	t.tween_property(body_mesh, "position:z", 0.0, 0.14)
	if _weapon_mesh and _weapon_mesh.visible and _weapon_pivot:
		_weapon_pivot.rotation.x = deg_to_rad(-80)
		var st := create_tween()
		st.tween_property(_weapon_pivot, "rotation:x", deg_to_rad(45), 0.09)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		st.tween_property(_weapon_pivot, "rotation:x", deg_to_rad(-25), 0.16)


func _try_throw() -> void:
	if not InventoryManager.has_item("stone"):
		UIManager.notice("No stones to throw")
		return
	InventoryManager.remove_item("stone", 1)
	_auto_face_enemy()
	var proj_scene: PackedScene = load("res://combat/projectile.tscn")
	var proj := proj_scene.instantiate()
	get_tree().current_scene.add_child(proj)
	var origin := global_position + Vector3(0, 1.2, 0) + (-visual.global_transform.basis.z)
	var stone_weapon: Weapon = InventoryManager.get_weapon_data("stone")
	proj.launch(origin, -visual.global_transform.basis.z, stone_weapon, self)
	AudioManager.play_sfx("res://audio/sfx/throw.wav")


func _try_interact() -> void:
	var target := _closest_interactable()
	if target and target.has_method("interact"):
		target.interact(self)
		interacted.emit(target)


func _closest_interactable() -> Node:
	var best: Node = null
	var best_dist := INF
	for node in _nearby_interactables:
		if not is_instance_valid(node):
			continue
		var d := global_position.distance_to((node as Node3D).global_position)
		if d < best_dist:
			best_dist = d
			best = node
	return best


func _update_interact_prompt() -> void:
	var target := _closest_interactable()
	if target == _current_prompt_target:
		return
	_current_prompt_target = target
	if target and target.has_method("interact_label"):
		UIManager.set_interact_prompt("[E] " + target.interact_label())
	elif target:
		UIManager.set_interact_prompt("[E] Interact")
	else:
		UIManager.set_interact_prompt("")


func _on_interactable_entered(node: Node) -> void:
	if node.is_in_group("interactable") and node not in _nearby_interactables:
		_nearby_interactables.append(node)


func _on_interactable_exited(node: Node) -> void:
	_nearby_interactables.erase(node)


# --- Damage / death --------------------------------------------------------

func _on_damage_received(amount: float, _source: Node) -> void:
	if _invincible or stats == null:
		return
	if Input.is_action_pressed("block") and stats.use_stamina(amount * 0.3):
		amount *= 0.3
	stats.take_damage(amount)
	CameraManager.punch_shake(0.12, 0.15)


func _on_died() -> void:
	velocity = Vector3.ZERO
	UIManager.notice("%s has fallen. Respawning at last checkpoint..." % (stats.display_name if stats else "Player"))
	await get_tree().create_timer(1.5).timeout
	_respawn()


func _respawn() -> void:
	if stats:
		stats.heal_full()
	global_position = GameManager.get_checkpoint_position()
	velocity = Vector3.ZERO
