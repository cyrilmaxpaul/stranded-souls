class_name Hurtbox
extends Area3D
## Receives damage. A Hitbox overlapping this area calls receive_damage(); we
## re-emit it as a signal the owning character listens to. Keeps damage routing
## decoupled from body scripts.

signal damage_received(amount: float, source: Node)


func receive_damage(amount: float, source: Node = null, _damage_type: String = "normal") -> void:
	damage_received.emit(amount, source)
