class_name Hurtbox
extends Area3D
## Receives damage. A Hitbox overlapping this area calls receive_damage(); we
## re-emit it as a signal the owning character listens to, and spawn a floating
## damage number for feedback.

signal damage_received(amount: float, source: Node)


func receive_damage(amount: float, source: Node = null, _damage_type: String = "normal") -> void:
	_spawn_number(amount)
	Fx.blood(get_tree().current_scene, global_position + Vector3(0, 1.2, 0))
	damage_received.emit(amount, source)


func _spawn_number(amount: float) -> void:
	var host := get_tree().current_scene
	if host == null:
		return
	# Red for the player taking damage, yellow for enemies.
	var is_player := owner != null and owner.is_in_group("player")
	var color := Color(1, 0.35, 0.3) if is_player else Color(1, 0.9, 0.3)
	DamageNumber.spawn(host, global_position + Vector3(0, 1.6, 0), amount, color)
