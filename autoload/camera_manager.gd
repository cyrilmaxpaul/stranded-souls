extends Node
## CameraManager (autoload singleton)
## Deterministic follow-behind third-person camera. It drives a TOP-LEVEL Camera3D
## itself (ignoring the rig's parent transforms) so the camera is always placed
## BEHIND the current yaw direction and looks at the player — no dependence on
## SpringArm extension direction (which previously put the camera in front).
##
## The player derives movement from this camera's actual basis, so "up" is always
## away from the camera and stays in sync. Yaw changes only via drag input.

signal camera_mode_changed(mode: int, profile: Dictionary)

enum CameraMode { OPEN_WORLD, SUBWAY_SURFERS, FRONT_PERSPECTIVE, COMBAT, CUTSCENE }

# distance (m behind), pitch (deg above the player), fov, yaw_offset (deg; 180 = in
# front), shake, and the control profile.
const PRESETS := {
	CameraMode.OPEN_WORLD: {
		"distance": 5.0, "pitch": 24.0, "fov": 70.0, "yaw_offset": 0.0, "shake": 0.0,
		"profile": {"free_move": true, "lock_forward": false, "allow_rotate": true, "auto_run": false},
	},
	CameraMode.SUBWAY_SURFERS: {
		"distance": 4.0, "pitch": 14.0, "fov": 80.0, "yaw_offset": 0.0, "shake": 0.0,
		"profile": {"free_move": false, "lock_forward": true, "allow_rotate": false, "auto_run": true},
	},
	CameraMode.FRONT_PERSPECTIVE: {
		"distance": 3.5, "pitch": 10.0, "fov": 60.0, "yaw_offset": 180.0, "shake": 0.15,
		"profile": {"free_move": true, "lock_forward": true, "allow_rotate": false, "auto_run": false},
	},
	CameraMode.COMBAT: {
		"distance": 4.5, "pitch": 26.0, "fov": 66.0, "yaw_offset": 0.0, "shake": 0.0,
		"profile": {"free_move": true, "lock_forward": false, "allow_rotate": true, "auto_run": false},
	},
	CameraMode.CUTSCENE: {
		"distance": 5.0, "pitch": 18.0, "fov": 50.0, "yaw_offset": 0.0, "shake": 0.0,
		"profile": {"free_move": false, "lock_forward": true, "allow_rotate": false, "auto_run": false},
	},
}

var current_mode: int = CameraMode.OPEN_WORLD
var control_profile: Dictionary = PRESETS[CameraMode.OPEN_WORLD]["profile"]

var _pivot: Node3D
var _camera: Camera3D
var _transition_tween: Tween
var _shake_amount: float = 0.0
var _yaw: float = 0.0
var _cur_distance: float = 5.0
var _cur_pitch: float = 24.0
var _cur_fov: float = 70.0
var _cur_yaw_off: float = 0.0
var _pitch_min := 5.0
var _pitch_max := 70.0


func _ready() -> void:
	set_process(false)


func register_rig(pivot: Node3D, _arm: Node3D, camera: Camera3D) -> void:
	_pivot = pivot
	_camera = camera
	_camera.top_level = true  # we position it in world space ourselves
	var p: Dictionary = PRESETS[current_mode]
	_cur_distance = p["distance"]
	_cur_pitch = p["pitch"]
	_cur_fov = p["fov"]
	_cur_yaw_off = p["yaw_offset"]
	set_process(true)
	_update_camera()


func has_rig() -> bool:
	return is_instance_valid(_camera) and is_instance_valid(_pivot)


func _process(_delta: float) -> void:
	_update_camera()


func _update_camera() -> void:
	if not has_rig():
		return
	var target := _pivot.global_position
	var pitch_rad := deg_to_rad(_cur_pitch)
	var horiz := cos(pitch_rad) * _cur_distance
	var vert := sin(pitch_rad) * _cur_distance
	# Local offset is BEHIND the player (+Z) and raised; rotate by yaw (+ offset).
	var local := Vector3(0.0, vert, horiz)
	var offset := local.rotated(Vector3.UP, _yaw + deg_to_rad(_cur_yaw_off))
	var desired := target + offset

	# Pull the camera in if the world occludes the line to the player.
	var space := _camera.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(target, desired, 1)
	if is_instance_valid(GameManager.current_player) and GameManager.current_player is CollisionObject3D:
		query.exclude = [GameManager.current_player.get_rid()]
	var hit := space.intersect_ray(query)
	var cam_pos := desired
	if hit:
		cam_pos = target + (desired - target).normalized() * maxf(target.distance_to(hit.position) - 0.2, 0.6)

	_camera.global_position = cam_pos
	if cam_pos.distance_to(target) > 0.15:
		_camera.look_at(target, Vector3.UP)
	_camera.fov = _cur_fov

	if _shake_amount > 0.001:
		_camera.h_offset = randf_range(-_shake_amount, _shake_amount)
		_camera.v_offset = randf_range(-_shake_amount, _shake_amount)
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


# --- Public API ------------------------------------------------------------

func switch_camera_mode(new_mode: int, transition_time: float = 1.0) -> void:
	if not PRESETS.has(new_mode):
		return
	current_mode = new_mode
	var preset: Dictionary = PRESETS[new_mode]
	control_profile = preset["profile"]
	_shake_amount = preset["shake"]

	if _transition_tween and _transition_tween.is_valid():
		_transition_tween.kill()

	if transition_time <= 0.0 or not has_rig():
		_cur_distance = preset["distance"]
		_cur_pitch = preset["pitch"]
		_cur_fov = preset["fov"]
		_cur_yaw_off = preset["yaw_offset"]
	else:
		_transition_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
		_transition_tween.tween_property(self, "_cur_distance", preset["distance"], transition_time)
		_transition_tween.tween_property(self, "_cur_pitch", preset["pitch"], transition_time)
		_transition_tween.tween_property(self, "_cur_fov", preset["fov"], transition_time)
		_transition_tween.tween_property(self, "_cur_yaw_off", preset["yaw_offset"], transition_time)

	camera_mode_changed.emit(new_mode, control_profile)


func add_yaw(amount: float) -> void:
	_yaw = wrapf(_yaw + amount, -PI, PI)


func add_pitch(amount: float) -> void:
	_cur_pitch = clampf(_cur_pitch + rad_to_deg(amount), _pitch_min, _pitch_max)


func get_camera_basis_yaw() -> float:
	return _yaw


func punch_shake(amount: float = 0.25, duration: float = 0.2) -> void:
	if not has_rig():
		return
	_shake_amount = amount
	var t := create_tween()
	t.tween_property(self, "_shake_amount", PRESETS[current_mode]["shake"], duration)


func slowmo(scale: float = 0.3, real_seconds: float = 0.2) -> void:
	Engine.time_scale = scale
	var t := get_tree().create_timer(real_seconds * scale, true, false, true)
	await t.timeout
	Engine.time_scale = 1.0
