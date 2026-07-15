extends CharacterBody3D
## PlayerController
## One body scene shared by both characters; behaviour is parameterised by the
## active PlayerStats (from GameManager). Handles movement (relative to the camera),
## sprint/jump/crouch/dodge, melee & ranged attacks, interaction, and hunger drain.
## Reads CameraManager.control_profile so movement adapts per camera mode
## (open-world free move vs. Subway-Surfers lane running, etc.).

signal interacted(target: Node)

const HUNGER_TICK_SECONDS := 10.0
const HUNGER_PER_TICK := 1.0
const SPRINT_STAMINA_PER_SEC := 12.0
const JUMP_STAMINA := 5.0
const DODGE_STAMINA := 15.0
const DODGE_DURATION := 0.4
const DODGE_SPEED := 12.0
const ATTACK_WINDOW := 0.25
const LANE_WIDTH := 2.5      # Subway-Surfers lane offset
const AUTO_RUN_SPEED := 9.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var interact_zone: Area3D = $InteractZone
@onready var attack_hitbox: Area3D = $AttackHitbox
@onready var hurtbox: Area3D = $Hurtbox
@onready var body_mesh: MeshInstance3D = $Body

var stats: PlayerStats
var external_move_input: Vector2 = Vector2.ZERO   # set by the touch joystick
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 20.0)
var _hunger_accum: float = 0.0
var _is_dodging: bool = false
var _invincible: bool = false
var _is_attacking: bool = false
var _current_lane: int = 0  # -1,0,1 for Subway-Surfers mode
var _nearby_interactables: Array[Node] = []


func _ready() -> void:
	add_to_group("player")
	stats = GameManager.get_active_stats()
	GameManager.register_player(self)
	GameManager.character_switched.connect(_on_character_switched)

	# Hand the camera rig to CameraManager and start in open-world mode.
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


func _on_character_switched(_id: String) -> void:
	# Same body, swap the driving stats (prototype). Later phases swap meshes too.
	if stats and stats.died.is_connected(_on_died):
		stats.died.disconnect(_on_died)
	stats = GameManager.get_active_stats()
	if stats:
		stats.died.connect(_on_died)
	_apply_character_color()


func _apply_character_color() -> void:
	# Kael = blue-grey, Mira = teal — quick placeholder identity.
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
	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event.is_action_pressed("switch_character"):
		GameManager.switch_character(GameManager.other_character())
	# Open-world camera look via mouse motion (right-thumb on mobile handled by UI).
	elif event is InputEventMouseMotion and CameraManager.control_profile.get("allow_rotate", false):
		if Input.get_mouse_button_mask() & MOUSE_BUTTON_MASK_MIDDLE:
			CameraManager.add_yaw(-event.relative.x * 0.005)
			CameraManager.add_pitch(event.relative.y * 0.005)


func _physics_process(delta: float) -> void:
	if GameManager.state != GameManager.GameState.PLAYING or stats == null:
		return
	_process_hunger(delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	var profile := CameraManager.control_profile
	if profile.get("auto_run", false):
		_move_auto_runner(delta)
	else:
		_move_free(delta, profile)

	move_and_slide()


func _process_hunger(delta: float) -> void:
	_hunger_accum += delta
	if _hunger_accum >= HUNGER_TICK_SECONDS:
		_hunger_accum -= HUNGER_TICK_SECONDS
		stats.drain_hunger(HUNGER_PER_TICK)
	# Passive stamina regen when not sprinting.
	if not Input.is_action_pressed("sprint"):
		stats.restore_stamina(8.0 * delta)


func _get_move_vector() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	v += external_move_input
	return v.limit_length(1.0)


func _move_free(delta: float, profile: Dictionary) -> void:
	if _is_dodging:
		return
	var input := _get_move_vector()
	var cam_yaw := CameraManager.get_camera_basis_yaw()
	# Movement relative to camera facing.
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, cam_yaw)

	var sprinting := Input.is_action_pressed("sprint") and input.length() > 0.1
	if sprinting and not stats.use_stamina(SPRINT_STAMINA_PER_SEC * delta):
		sprinting = false
	var speed: float = stats.sprint_speed if sprinting else stats.move_speed
	if Input.is_action_pressed("crouch"):
		speed *= 0.5

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if dir.length() > 0.1:
		# Face movement direction (smoothly).
		var target_yaw := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 12.0 * delta)


func _move_auto_runner(delta: float) -> void:
	# Subway-Surfers: auto-forward, discrete lane switching left/right.
	if Input.is_action_just_pressed("move_left"):
		_current_lane = maxi(_current_lane - 1, -1)
	elif Input.is_action_just_pressed("move_right"):
		_current_lane = mini(_current_lane + 1, 1)
	var forward := -transform.basis.z
	velocity.x = forward.x * AUTO_RUN_SPEED
	velocity.z = forward.z * AUTO_RUN_SPEED
	# Ease toward the target lane (perpendicular to forward).
	var right := transform.basis.x
	var target_x := _current_lane * LANE_WIDTH
	var lane_offset := right.dot(global_position)  # approximate
	velocity += right * (target_x - lane_offset) * 4.0 * delta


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
	var dir := -transform.basis.z
	var input := _get_move_vector()
	if input.length() > 0.1:
		dir = Vector3(input.x, 0, input.y).rotated(Vector3.UP, CameraManager.get_camera_basis_yaw())
	velocity.x = dir.x * DODGE_SPEED
	velocity.z = dir.z * DODGE_SPEED
	AudioManager.play_sfx("res://audio/sfx/dodge.wav")
	await get_tree().create_timer(DODGE_DURATION).timeout
	_is_dodging = false
	_invincible = false


func _try_attack(heavy: bool) -> void:
	if _is_attacking or stats == null:
		return
	var cost := 10.0 if heavy else 0.0
	if heavy and not stats.use_stamina(cost):
		return
	_is_attacking = true
	var damage := stats.attack_power * (2.0 if heavy else 1.0)
	attack_hitbox.activate(damage)
	AudioManager.play_sfx("res://audio/sfx/melee_swing.wav")
	await get_tree().create_timer(ATTACK_WINDOW).timeout
	if is_instance_valid(attack_hitbox):
		attack_hitbox.deactivate()
	_is_attacking = false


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
		amount *= 0.3  # block reduces damage (doc: ~70% reduction)
	stats.take_damage(amount)
	CameraManager.punch_shake(0.12, 0.15)


func _on_died() -> void:
	# Prototype: freeze and let the pause/menu flow handle it.
	velocity = Vector3.ZERO
	UIManager.notice("%s has died." % (stats.display_name if stats else "Player"))
