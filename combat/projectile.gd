extends Area3D
## Projectile for ranged/thrown weapons (gun bullet, stone, poison dart, molotov).
## Configured by launch(); flies straight, damages the first Hurtbox it hits, then
## optionally applies a damage-over-time (poison/burn) and frees itself.

@export var speed: float = 25.0
@export var damage: float = 15.0
@export var dot_damage: float = 0.0
@export var dot_duration: float = 0.0
@export var lifetime: float = 4.0
@export var damage_type: String = "normal"

var _direction: Vector3 = Vector3.FORWARD
var _source: Node = null
var _alive: float = 0.0


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


## Fire from a position toward a direction, inheriting a weapon's stats.
func launch(from: Vector3, dir: Vector3, weapon: Weapon = null, source: Node = null) -> void:
	global_position = from
	_direction = dir.normalized()
	_source = source
	if weapon:
		damage = weapon.damage
		dot_damage = weapon.dot_damage
		dot_duration = weapon.dot_duration
		if not weapon.is_silent():
			AudioManager.play_sfx("res://audio/sfx/gunshot.wav", from)


func _physics_process(delta: float) -> void:
	global_position += _direction * speed * delta
	_alive += delta
	if _alive >= lifetime:
		queue_free()


func _on_area_entered(area: Area3D) -> void:
	if area is Hurtbox:
		var hb := area as Hurtbox
		hb.receive_damage(damage, _source, damage_type)
		if dot_damage > 0.0:
			DamageOverTime.apply(hb, dot_damage, dot_duration, _source)
		queue_free()


func _on_body_entered(_body: Node) -> void:
	# Hit world geometry — despawn.
	queue_free()
