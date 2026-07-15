class_name WorldLabel
extends RefCounted
## Attaches a billboarded 3D name tag above a world object (Wrecked Ship, Snake,
## Mango, ...). Returns the Label3D so callers can update/toggle it.

static func attach(parent: Node3D, text: String, height: float = 2.3) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.outline_size = 8
	lbl.font_size = 40
	lbl.pixel_size = 0.008
	lbl.position = Vector3(0, height, 0)
	lbl.modulate = Color(1, 1, 1, 0.9)
	parent.add_child(lbl)
	return lbl
