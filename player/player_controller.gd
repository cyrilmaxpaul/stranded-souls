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
var _aiming: bool = false
var _aim_marker: MeshInstance3D
var _gun_aiming: bool = false
var _aim_line: MeshInstance3D
var _aim_dot: MeshInstance3D

const THROW_SPEED := 15.0
const THROW_UP := 6.5
const THROW_GRAVITY := 20.0
const BULLET_SPEED := 55.0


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
	_build_aim_marker()
	_build_gun_aim()
	InventoryManager.inventory_changed.connect(_update_weapon_visual)
	_update_weapon_visual()


## Straight aim line + reticle shown while aiming a gun (F).
func _build_gun_aim() -> void:
	_aim_line = MeshInstance3D.new()
	_aim_line.top_level = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 1.0)
	_aim_line.mesh = bm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(1.0, 0.3, 0.2)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.2, 0.1)
	_aim_line.material_override = lmat
	_aim_line.visible = false
	add_child(_aim_line)

	_aim_dot = MeshInstance3D.new()
	_aim_dot.top_level = true
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	_aim_dot.mesh = sm
	_aim_dot.material_override = lmat
	_aim_dot.visible = false
	add_child(_aim_dot)


## A flat ring that previews where a thrown stone will land while aiming.
func _build_aim_marker() -> void:
	_aim_marker = MeshInstance3D.new()
	_aim_marker.top_level = true
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.55
	cyl.height = 0.06
	_aim_marker.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.9, 0.2, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1, 0.8, 0.1)
	_aim_marker.material_override = mat
	_aim_marker.visible = false
	add_child(_aim_marker)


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
	var w := InventoryManager.get_active_weapon()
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
	if _weapon_mesh:
		_update_weapon_visual()
	UIManager.notice("Now playing as %s" % (stats.display_name if stats else "?"))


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
		_start_aim()
	elif event.is_action_released("throw"):
		_release_throw()
	elif event.is_action_pressed("aim"):
		_start_gun_aim()
	elif event.is_action_released("aim"):
		_stop_gun_aim()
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
	is_crouching = Input.is_action_pressed("crouch")
	_apply_crouch_visual(delta)
	if _aiming:
		_update_aim()
	if _gun_aiming:
		_update_gun_aim()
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
	if is_crouching:
		speed *= 0.5

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if dir.length() > 0.1:
		_face_direction(dir, delta)


func _face_direction(dir: Vector3, delta: float) -> void:
	var target := atan2(dir.x, dir.z)
	visual.rotation.y = lerp_angle(visual.rotation.y, target, 14.0 * delta)


## Visible crouch: squash the visual and lower the camera target.
func _apply_crouch_visual(delta: float) -> void:
	var target_scale := 0.6 if is_crouching else 1.0
	visual.scale.y = lerpf(visual.scale.y, target_scale, 12.0 * delta)
	var target_h := 1.35 if is_crouching else 2.0
	camera_pivot.position.y = lerpf(camera_pivot.position.y, target_h, 10.0 * delta)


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
	var weapon := InventoryManager.get_active_weapon()
	if weapon and not weapon.is_ranged():
		return maxf(base, weapon.damage)
	return base


func _try_attack(heavy: bool) -> void:
	if _is_attacking or stats == null:
		return
	# With a gun equipped, the attack button fires instead of swinging.
	var active := InventoryManager.get_active_weapon()
	if active and active.is_ranged():
		_fire_gun(active)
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


## Hold Throw to aim (shows the landing marker); release to throw the stone.
func _start_aim() -> void:
	if not InventoryManager.has_item("stone"):
		UIManager.notice("No stones to throw")
		return
	_aiming = true
	_aim_marker.visible = true


func _release_throw() -> void:
	if not _aiming:
		return
	_aiming = false
	_aim_marker.visible = false
	if not InventoryManager.has_item("stone"):
		return
	InventoryManager.remove_item("stone", 1)
	var vecs := _throw_vectors()
	var proj_scene: PackedScene = load("res://combat/projectile.tscn")
	var proj := proj_scene.instantiate()
	get_tree().current_scene.add_child(proj)
	var stone_weapon: Weapon = InventoryManager.get_weapon_data("stone")
	proj.launch_arc(vecs[0], vecs[1], stone_weapon, self)
	AudioManager.play_sfx("res://audio/sfx/throw.wav")


## [origin, initial_velocity] for a thrown stone, aimed along the camera facing.
func _throw_vectors() -> Array:
	var b := camera.global_transform.basis
	var fwd := -b.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var origin := global_position + Vector3(0, 1.3, 0) + fwd * 0.6
	var v0 := fwd * THROW_SPEED + Vector3.UP * THROW_UP
	return [origin, v0]


func _predict_landing(origin: Vector3, v0: Vector3) -> Vector3:
	# Solve origin.y + v0.y*t - 0.5*g*t^2 = 0 for the positive root (ground y=0).
	var a := -0.5 * THROW_GRAVITY
	var disc := v0.y * v0.y - 4.0 * a * origin.y
	if disc < 0.0:
		return origin
	var t1 := (-v0.y + sqrt(disc)) / (2.0 * a)
	var t2 := (-v0.y - sqrt(disc)) / (2.0 * a)
	var t := maxf(t1, t2)
	if t <= 0.0:
		return origin
	return Vector3(origin.x + v0.x * t, 0.06, origin.z + v0.z * t)


func _update_aim() -> void:
	var vecs := _throw_vectors()
	_aim_marker.global_position = _predict_landing(vecs[0], vecs[1])


# --- Gun ------------------------------------------------------------------

## Muzzle origin + full 3D aim direction (camera facing, so you can aim up/down).
func _gun_ray() -> Array:
	var b := camera.global_transform.basis
	var dir := (-b.z).normalized()
	var origin := global_position + Vector3(0, 1.3, 0) + dir * 0.6
	return [origin, dir]


func _start_gun_aim() -> void:
	var w := InventoryManager.get_active_weapon()
	if w == null or not w.is_ranged():
		UIManager.notice("Equip a gun (Quick Use) to aim")
		return
	_gun_aiming = true
	_aim_line.visible = true
	_aim_dot.visible = true


func _stop_gun_aim() -> void:
	_gun_aiming = false
	_aim_line.visible = false
	_aim_dot.visible = false


func _update_gun_aim() -> void:
	var r := _gun_ray()
	var origin: Vector3 = r[0]
	var dir: Vector3 = r[1]
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 40.0, 1 | 16)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	var end: Vector3 = hit.position if hit else origin + dir * 40.0
	var dist := origin.distance_to(end)
	_aim_line.global_position = origin + dir * dist * 0.5
	if dist > 0.2:
		_aim_line.look_at(end, Vector3.UP)
	_aim_line.scale = Vector3(1, 1, dist)
	_aim_dot.global_position = end


func _fire_gun(weapon: Weapon) -> void:
	if weapon.uses_ammo and not InventoryManager.has_item(weapon.ammo_item_id):
		UIManager.notice("Out of ammo — craft Ammo from Gun Parts")
		return
	if weapon.uses_ammo:
		InventoryManager.remove_item(weapon.ammo_item_id, 1)
	var r := _gun_ray()
	var origin: Vector3 = r[0]
	var dir: Vector3 = r[1]
	var proj_scene: PackedScene = load("res://combat/projectile.tscn")
	var proj := proj_scene.instantiate()
	proj.speed = BULLET_SPEED
	get_tree().current_scene.add_child(proj)
	proj.launch(origin, dir, weapon, self)
	Fx.muzzle(get_tree().current_scene, origin)
	CameraManager.punch_shake(0.08, 0.1)
	AudioManager.play_sfx("res://audio/sfx/gunshot.wav")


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


## Called on level transitions so a prompt from the old level (e.g. "Escape on the
## Raft") doesn't linger.
func clear_interactions() -> void:
	_nearby_interactables.clear()
	_current_prompt_target = null
	UIManager.set_interact_prompt("")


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
