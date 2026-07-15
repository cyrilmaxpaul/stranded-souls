extends Node
## CameraManager (autoload singleton)
## Owns the active camera rig and switches between the 5 modes from the design doc
## with smooth (tweened) transitions of position/pitch/distance/FOV.
##
## Expected rig (see player.tscn):
##   CameraPivot (Node3D)      <- player-controlled yaw lives here
##     SpringArm3D             <- collision raycast; we drive pitch/yaw-offset/length
##       Camera3D              <- we drive FOV; shake via h/v offset
##
## The player registers its rig on _ready() and reads `control_profile` each frame
## to know which inputs are allowed in the current mode.

signal camera_mode_changed(mode: int, profile: Dictionary)

enum CameraMode { OPEN_WORLD, SUBWAY_SURFERS, FRONT_PERSPECTIVE, COMBAT, CUTSCENE }

# Per-mode presets: height (pivot Y), pitch (arm X°), yaw_offset (arm Y°),
# distance (spring length), fov, shake, and the control profile flags.
const PRESETS := {
	CameraMode.OPEN_WORLD: {
		"height": 2.0, "pitch": -15.0, "yaw_offset": 0.0, "distance": 4.0,
		"fov": 70.0, "shake": 0.0,
		"profile": {"free_move": true, "lock_forward": false, "allow_rotate": true, "auto_run": false},
	},
	CameraMode.SUBWAY_SURFERS: {
		"height": 1.2, "pitch": -8.0, "yaw_offset": 0.0, "distance": 2.5,
		"fov": 80.0, "shake": 0.0,
		"profile": {"free_move": false, "lock_forward": true, "allow_rotate": false, "auto_run": true},
	},
	CameraMode.FRONT_PERSPECTIVE: {
		"height": 1.4, "pitch": -5.0, "yaw_offset": 180.0, "distance": 3.0,
		"fov": 60.0, "shake": 0.15,
		"profile": {"free_move": true, "lock_forward": true, "allow_rotate": false, "auto_run": false},
	},
	CameraMode.COMBAT: {
		"height": 2.0, "pitch": -20.0, "yaw_offset": 0.0, "distance": 3.0,
		"fov": 65.0, "shake": 0.0,
		"profile": {"free_move": true, "lock_forward": false, "allow_rotate": true, "auto_run": false},
	},
	CameraMode.CUTSCENE: {
		"height": 2.0, "pitch": -15.0, "yaw_offset": 0.0, "distance": 4.0,
		"fov": 50.0, "shake": 0.0,
		"profile": {"free_move": false, "lock_forward": true, "allow_rotate": false, "auto_run": false},
	},
}

var current_mode: int = CameraMode.OPEN_WORLD
var control_profile: Dictionary = PRESETS[CameraMode.OPEN_WORLD]["profile"]

var _pivot: Node3D
var _arm: SpringArm3D
var _camera: Camera3D
var _transition_tween: Tween
var _shake_amount: float = 0.0
var _yaw: float = 0.0            # player-controlled yaw (radians)
var _pitch_limit := deg_to_rad(60.0)


func _ready() -> void:
	set_process(false)  # enabled once a rig is registered


func register_rig(pivot: Node3D, arm: SpringArm3D, camera: Camera3D) -> void:
	_pivot = pivot
	_arm = arm
	_camera = camera
	# SpringArm collides with the world layer so the camera never clips through walls.
	_arm.collision_mask = 1  # layer 1 = "world"
	_apply_preset_instant(current_mode)
	set_process(true)


func has_rig() -> bool:
	return is_instance_valid(_camera)


func _process(_delta: float) -> void:
	if not has_rig():
		return
	# Apply player yaw to the pivot (open-world/combat only; ignored otherwise).
	if control_profile.get("allow_rotate", false):
		_pivot.rotation.y = _yaw
	# Always aim the camera at the pivot (player). This keeps the shot framed no
	# matter which way the SpringArm extends, so every mode "just works" and only
	# the position (height/pitch/distance/yaw-offset) differs between modes.
	var target := _pivot.global_position
	var cam_pos := _camera.global_position
	if cam_pos.distance_to(target) > 0.1:
		_camera.look_at(target, Vector3.UP)
	# Camera shake (front-perspective tension, crit hits, etc.).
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

	if not has_rig():
		camera_mode_changed.emit(new_mode, control_profile)
		return

	if _transition_tween and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	_transition_tween.tween_property(_pivot, "position:y", preset["height"], transition_time)
	_transition_tween.tween_property(_arm, "rotation:x", deg_to_rad(preset["pitch"]), transition_time)
	_transition_tween.tween_property(_arm, "rotation:y", deg_to_rad(preset["yaw_offset"]), transition_time)
	_transition_tween.tween_property(_arm, "spring_length", preset["distance"], transition_time)
	_transition_tween.tween_property(_camera, "fov", preset["fov"], transition_time)

	camera_mode_changed.emit(new_mode, control_profile)


func _apply_preset_instant(mode: int) -> void:
	if not has_rig():
		return
	var preset: Dictionary = PRESETS[mode]
	_pivot.position.y = preset["height"]
	_arm.rotation.x = deg_to_rad(preset["pitch"])
	_arm.rotation.y = deg_to_rad(preset["yaw_offset"])
	_arm.spring_length = preset["distance"]
	_camera.fov = preset["fov"]


## Player calls these to rotate the open-world camera (right thumb / mouse).
func add_yaw(amount: float) -> void:
	_yaw = wrapf(_yaw + amount, -PI, PI)


func add_pitch(amount: float) -> void:
	if not has_rig():
		return
	_arm.rotation.x = clampf(_arm.rotation.x - amount, -_pitch_limit, _pitch_limit)


func get_camera_basis_yaw() -> float:
	return _yaw


## One-shot punch of shake (e.g. on a critical hit), auto-decays.
func punch_shake(amount: float = 0.25, duration: float = 0.2) -> void:
	if not has_rig():
		return
	_shake_amount = amount
	var t := create_tween()
	t.tween_property(self, "_shake_amount", PRESETS[current_mode]["shake"], duration)


## Brief slow-motion for critical hits (doc: time scale 0.3 for 0.2s).
func slowmo(scale: float = 0.3, real_seconds: float = 0.2) -> void:
	Engine.time_scale = scale
	var t := get_tree().create_timer(real_seconds * scale, true, false, true)
	await t.timeout
	Engine.time_scale = 1.0
