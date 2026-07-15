extends Area3D
## Trigger volume that switches the camera mode while the player is inside, and
## reverts to open-world on exit. Drop these into levels to author the
## Subway-Surfers / pipe-peek / cutscene sections from the design doc.

@export_enum("OpenWorld", "SubwaySurfers", "FrontPerspective", "Combat", "Cutscene")
var camera_mode: int = 1
@export var transition_time: float = 0.8


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		CameraManager.switch_camera_mode(camera_mode, transition_time)


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		CameraManager.switch_camera_mode(CameraManager.CameraMode.OPEN_WORLD, transition_time)
