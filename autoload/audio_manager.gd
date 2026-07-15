extends Node
## AudioManager (autoload singleton)
## Music crossfade + a pooled SFX player set. Wired end-to-end, but this prototype
## ships NO audio assets, so playback is a no-op guarded by resource-existence
## checks (log-only). Drop .ogg/.wav files under res://audio/ and the calls below
## start producing sound with no code changes.
##
## Note: true 3D positional SFX uses AudioStreamPlayer3D nodes placed in the world;
## this pool is global/non-positional for the prototype. `position` is accepted for
## API-compatibility with the design doc and ignored here.

const SFX_POOL_SIZE := 8

var music_volume: float = 0.8
var sfx_volume: float = 1.0

var _music_player: AudioStreamPlayer
var _ambient_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _current_music_path: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = _make_player("MusicPlayer")
	_ambient_player = _make_player("AmbientPlayer")
	for i in SFX_POOL_SIZE:
		_sfx_pool.append(_make_player("Sfx%d" % i))
	_apply_volumes()


func _make_player(node_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	add_child(p)
	return p


# --- Volume ----------------------------------------------------------------

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()


func _apply_volumes() -> void:
	var mdb := linear_to_db(maxf(music_volume, 0.0001))
	if _music_player:
		_music_player.volume_db = mdb
	if _ambient_player:
		_ambient_player.volume_db = mdb


# --- Playback --------------------------------------------------------------

func play_music(track_path: String, fade_duration: float = 2.0) -> void:
	if track_path == _current_music_path:
		return
	_current_music_path = track_path
	var stream := _try_load(track_path)
	if stream == null:
		return  # no asset yet — silent
	# Simple crossfade: fade current out, swap, fade in.
	var tween := create_tween()
	tween.tween_property(_music_player, "volume_db", -40.0, fade_duration * 0.5)
	tween.tween_callback(_swap_music_stream.bind(stream))
	tween.tween_property(_music_player, "volume_db",
		linear_to_db(maxf(music_volume, 0.0001)), fade_duration * 0.5)


func _swap_music_stream(stream: AudioStream) -> void:
	_music_player.stream = stream
	_music_player.play()


func play_sfx(sound_path: String, _position: Vector3 = Vector3.ZERO, volume_offset_db: float = 0.0) -> void:
	var stream := _try_load(sound_path)
	if stream == null:
		return
	var player := _get_available_sfx_player()
	player.stream = stream
	player.volume_db = linear_to_db(maxf(sfx_volume, 0.0001)) + volume_offset_db
	player.play()


func play_footstep(terrain: String) -> void:
	# randi() gives a variant even though we vary nothing yet.
	var variant := (randi() % 3) + 1
	play_sfx("res://audio/footsteps/%s_%d.wav" % [terrain, variant], Vector3.ZERO, -10.0)


func _get_available_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_pool:
		if not p.playing:
			return p
	return _sfx_pool[0]  # all busy: reuse the oldest


func _try_load(path: String) -> AudioStream:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream
