class_name DamageNumber
extends RefCounted
## Spawns a floating 3D damage number that rises and fades, then frees itself.
## Purely visual combat feedback (we have no hit animations/audio yet).

static func spawn(host: Node, world_pos: Vector3, amount: float, color: Color = Color(1, 0.9, 0.3)) -> void:
	if host == null or not is_instance_valid(host):
		return
	var lbl := Label3D.new()
	lbl.text = str(int(round(amount)))
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = color
	lbl.outline_size = 10
	lbl.font_size = 48
	lbl.pixel_size = 0.012
	lbl.no_depth_test = true
	host.add_child(lbl)
	lbl.global_position = world_pos
	var t := lbl.create_tween().set_parallel(true)
	t.tween_property(lbl, "global_position:y", world_pos.y + 1.3, 0.8)
	t.tween_property(lbl, "modulate:a", 0.0, 0.8)
	t.set_parallel(false)
	t.tween_callback(lbl.queue_free)
