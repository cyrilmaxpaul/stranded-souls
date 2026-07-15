class_name Fx
extends RefCounted
## Cheap placeholder visual effects: a blood burst on hits and a muzzle flash on
## gunfire. Built from small meshes that animate out and free themselves (no
## particle/material assets required).

static func blood(host: Node, world_pos: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	for i in 6:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.07
		s.height = 0.14
		m.mesh = s
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.7, 0.05, 0.05)
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.0, 0.0)
		m.material_override = mat
		host.add_child(m)
		m.global_position = world_pos
		var dir := Vector3(randf_range(-1, 1), randf_range(0.4, 1.4), randf_range(-1, 1)).normalized()
		var t := m.create_tween().set_parallel(true)
		t.tween_property(m, "global_position", world_pos + dir * 1.2, 0.45)
		t.tween_property(m, "scale", Vector3(0.01, 0.01, 0.01), 0.5)
		t.set_parallel(false)
		t.tween_callback(m.queue_free)


static func muzzle(host: Node, world_pos: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.2
	s.height = 0.4
	m.mesh = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.9, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.8, 0.2)
	m.material_override = mat
	host.add_child(m)
	m.global_position = world_pos
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3(0.05, 0.05, 0.05), 0.09)
	t.tween_callback(m.queue_free)
