class_name Hitbox
extends Area3D
## Deals damage to any Hurtbox it overlaps while active. The area keeps
## `monitoring` on permanently; the owner calls activate()/deactivate() to open
## the damage window. On activate we both listen for new overlaps AND scan
## current ones, so a target already inside the swing arc still gets hit. Each
## Hurtbox is hit at most once per activation.

@export var damage: float = 10.0
@export var damage_type: String = "normal"

var active: bool = false
var _already_hit: Array = []


func _ready() -> void:
	area_entered.connect(_on_area_entered)


## Open the damage window with a given damage value.
func activate(dmg: float = -1.0) -> void:
	if dmg >= 0.0:
		damage = dmg
	_already_hit.clear()
	active = true
	# Catch targets that are already overlapping when the swing starts.
	for area in get_overlapping_areas():
		_try_hit(area)


func deactivate() -> void:
	active = false


func _on_area_entered(area: Area3D) -> void:
	if active:
		_try_hit(area)


func _try_hit(area: Area3D) -> void:
	if area is Hurtbox and area not in _already_hit:
		_already_hit.append(area)
		(area as Hurtbox).receive_damage(damage, owner, damage_type)
