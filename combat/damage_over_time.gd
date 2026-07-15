class_name DamageOverTime
extends Node
## Attach to a target to apply periodic damage (poison, burn). Ticks once per
## second for `duration` seconds, routing each tick through the target's Hurtbox
## so normal damage handling (blocking, i-frames) still applies. Self-frees when done.

var _hurtbox: Hurtbox
var _dps: float
var _remaining: float
var _source: Node
var _accum: float = 0.0


static func apply(target_hurtbox: Hurtbox, dps: float, duration: float, source: Node = null) -> void:
	if target_hurtbox == null or dps <= 0.0 or duration <= 0.0:
		return
	var dot := DamageOverTime.new()
	dot._hurtbox = target_hurtbox
	dot._dps = dps
	dot._remaining = duration
	dot._source = source
	target_hurtbox.add_child(dot)


func _process(delta: float) -> void:
	if not is_instance_valid(_hurtbox):
		queue_free()
		return
	_accum += delta
	_remaining -= delta
	if _accum >= 1.0:
		_accum -= 1.0
		_hurtbox.receive_damage(_dps, _source, "dot")
	if _remaining <= 0.0:
		queue_free()
