class_name Scenery
extends RefCounted
## Placeholder environment dressing used by the islands: a water plane plus
## scattered trees, rocks, bushes and grass. Trees and rocks are SOLID (collision
## on the world layer) so they act as obstacles that make roaming less trivial;
## bushes and grass are decoration only.

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


## Big translucent water plane surrounding the island.
static func add_water(parent: Node3D, size: float = 240.0, y: float = -0.2) -> void:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	m.mesh = pm
	m.position = Vector3(0, y, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.38, 0.55, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	mat.metallic = 0.2
	m.material_override = mat
	parent.add_child(m)


static func _tree(pos: Vector3) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.collision_mask = 0
	root.position = pos
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.32
	cyl.height = 2.6
	trunk.mesh = cyl
	trunk.position = Vector3(0, 1.3, 0)
	trunk.material_override = _mat(Color(0.4, 0.28, 0.15))
	root.add_child(trunk)
	var foliage := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.4
	sph.height = 2.8
	foliage.mesh = sph
	foliage.position = Vector3(0, 3.4, 0)
	foliage.material_override = _mat(Color(0.14, 0.44, 0.16))
	root.add_child(foliage)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.4
	cs.height = 2.6
	col.shape = cs
	col.position = Vector3(0, 1.3, 0)
	root.add_child(col)
	return root


static func _rock(pos: Vector3) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.collision_mask = 0
	root.position = pos
	var s := randf_range(0.8, 1.8)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(s, s * 0.8, s)
	mesh.mesh = bm
	mesh.position = Vector3(0, s * 0.4, 0)
	mesh.rotation.y = randf() * TAU
	mesh.material_override = _mat(Color(0.5, 0.5, 0.52))
	root.add_child(mesh)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(s, s * 0.8, s)
	col.shape = bs
	col.position = Vector3(0, s * 0.4, 0)
	root.add_child(col)
	return root


static func _bush(pos: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = randf_range(0.4, 0.7)
	sph.height = sph.radius * 1.6
	mesh.mesh = sph
	mesh.position = pos + Vector3(0, sph.radius * 0.6, 0)
	mesh.material_override = _mat(Color(0.2, 0.5, 0.2))
	return mesh


static func _grass(pos: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, randf_range(0.3, 0.6), 0.12)
	mesh.mesh = bm
	mesh.position = pos + Vector3(0, bm.size.y * 0.5, 0)
	mesh.material_override = _mat(Color(0.35, 0.6, 0.25))
	return mesh


## Scatter `count` items of `kind` ("tree"/"rock"/"bush"/"grass") within the XZ
## rectangle, skipping positions near any keep_clear point (so it never buries the
## boat, store, levers, spawn, etc.).
static func scatter(parent: Node3D, kind: String, count: int,
		min_xz: Vector2, max_xz: Vector2, keep_clear: Array, keep_radius: float) -> void:
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 8:
		attempts += 1
		var pos := Vector3(randf_range(min_xz.x, max_xz.x), 0.0, randf_range(min_xz.y, max_xz.y))
		var ok := true
		for c in keep_clear:
			if Vector2(pos.x, pos.z).distance_to(Vector2(c.x, c.z)) < keep_radius:
				ok = false
				break
		if not ok:
			continue
		placed += 1
		match kind:
			"tree": parent.add_child(_tree(pos))
			"rock": parent.add_child(_rock(pos))
			"bush": parent.add_child(_bush(pos))
			_: parent.add_child(_grass(pos))
