extends Node
## SaveManager (autoload singleton)
## Encrypted JSON save/load.
##
## SECURITY (see SECURITY.md):
##   The encryption password is DERIVED AT RUNTIME and never hardcoded in source.
##   Primary source is a hash of OS.get_unique_id(); when that is unavailable we
##   fall back to a random 32-byte secret generated once and stored under user://
##   (on-device app data, outside the repo). Save files are therefore written as
##   opaque encrypted binary — not human-readable/editable plaintext.

signal game_saved(slot: int)
signal game_loaded(slot: int)
signal save_failed(slot: int, reason: String)

const SAVE_VERSION := "1.0"
const SAVE_DIR := "user://"
const SAVE_PREFIX := "save_slot_"
const SAVE_EXT := ".dat"
const INSTALL_SECRET_PATH := "user://install_secret.bin"

# Cached derived password (never persisted in plaintext anywhere in the repo).
var _password: String = ""


func _ready() -> void:
	_password = _derive_password()


# --- Key derivation --------------------------------------------------------

func _derive_password() -> String:
	var seed_bytes := OS.get_unique_id()  # unique per device where supported
	if seed_bytes.is_empty():
		seed_bytes = _get_or_create_install_secret()
	# Hash to a fixed-length, non-reversible password. Salt keeps it app-specific.
	var salted := "stranded_souls::" + seed_bytes
	return salted.sha256_text()


## Fallback for platforms where OS.get_unique_id() returns "".
## Generates cryptographically-strong random bytes once and stores them on-device.
func _get_or_create_install_secret() -> String:
	if FileAccess.file_exists(INSTALL_SECRET_PATH):
		var rf := FileAccess.open(INSTALL_SECRET_PATH, FileAccess.READ)
		if rf:
			var existing := rf.get_as_text()
			rf.close()
			if not existing.is_empty():
				return existing
	var crypto := Crypto.new()
	var random_bytes := crypto.generate_random_bytes(32)
	var secret := random_bytes.hex_encode()
	var wf := FileAccess.open(INSTALL_SECRET_PATH, FileAccess.WRITE)
	if wf:
		wf.store_string(secret)
		wf.close()
	return secret


# --- Paths / queries -------------------------------------------------------

func _slot_path(slot: int) -> String:
	return SAVE_DIR + SAVE_PREFIX + str(slot) + SAVE_EXT


func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


# --- Save ------------------------------------------------------------------

func save_game(slot: int = 0) -> bool:
	var data := _collect_save_data()
	var json := JSON.stringify(data, "\t")
	var f := FileAccess.open_encrypted_with_pass(_slot_path(slot), FileAccess.WRITE, _password)
	if f == null:
		var reason := "open_encrypted failed (err %d)" % FileAccess.get_open_error()
		push_error("SaveManager: " + reason)
		save_failed.emit(slot, reason)
		return false
	f.store_string(json)
	f.close()
	game_saved.emit(slot)
	return true


func _collect_save_data() -> Dictionary:
	var stats := {}
	for id in GameManager.character_stats:
		var s: PlayerStats = GameManager.character_stats[id]
		stats[id] = s.to_dict() if s else {}

	var player_pos := {"x": 0.0, "y": 0.0, "z": 0.0}
	if is_instance_valid(GameManager.current_player) and GameManager.current_player is Node3D:
		var p: Vector3 = GameManager.current_player.global_position
		player_pos = {"x": p.x, "y": p.y, "z": p.z}

	return {
		"version": SAVE_VERSION,
		"timestamp": Time.get_datetime_string_from_system(true),
		"current_level": GameManager.current_level_id,
		"current_character": GameManager.current_character_id,
		"player_position": player_pos,
		"character_stats": stats,
		"inventory": InventoryManager.to_save_array(),
		"credits": InventoryManager.credits,
		"quests": QuestManager.to_dict(),
		"discovered_items": InventoryManager.discovered_items.keys(),
		"unlocked_recipes": QuestManager.unlocked_recipes,
		"cutscenes_watched": QuestManager.cutscenes_watched,
		"settings": _collect_settings(),
	}


func _collect_settings() -> Dictionary:
	return {
		"music_volume": AudioManager.music_volume,
		"sfx_volume": AudioManager.sfx_volume,
	}


# --- Load ------------------------------------------------------------------

func load_game(slot: int = 0) -> bool:
	if not has_save(slot):
		save_failed.emit(slot, "no save in slot")
		return false
	var f := FileAccess.open_encrypted_with_pass(_slot_path(slot), FileAccess.READ, _password)
	if f == null:
		var reason := "decrypt failed (wrong key / corrupt file, err %d)" % FileAccess.get_open_error()
		push_error("SaveManager: " + reason)
		save_failed.emit(slot, reason)
		return false
	var text := f.get_as_text()
	f.close()

	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		save_failed.emit(slot, "malformed save data")
		return false

	_apply_save_data(parsed)
	game_loaded.emit(slot)
	return true


func _apply_save_data(data: Dictionary) -> void:
	GameManager.current_level_id = data.get("current_level", GameManager.current_level_id)
	GameManager.current_character_id = data.get("current_character", GameManager.current_character_id)

	var stats: Dictionary = data.get("character_stats", {})
	for id in stats:
		var s: PlayerStats = GameManager.character_stats.get(id, null)
		if s:
			s.from_dict(stats[id])

	InventoryManager.load_from_save_array(data.get("inventory", []))
	InventoryManager.credits = int(data.get("credits", 0))
	InventoryManager.credits_changed.emit(InventoryManager.credits)
	for item_id in data.get("discovered_items", []):
		InventoryManager.discovered_items[item_id] = true

	QuestManager.from_dict(data.get("quests", {}))
	QuestManager.unlocked_recipes = data.get("unlocked_recipes", [])
	QuestManager.cutscenes_watched = data.get("cutscenes_watched", [])

	var settings: Dictionary = data.get("settings", {})
	if settings.has("music_volume"):
		AudioManager.set_music_volume(settings["music_volume"])
	if settings.has("sfx_volume"):
		AudioManager.set_sfx_volume(settings["sfx_volume"])

	# Reposition the live player if present.
	if is_instance_valid(GameManager.current_player) and GameManager.current_player is Node3D:
		var pp: Dictionary = data.get("player_position", {})
		if pp.has("x"):
			GameManager.current_player.global_position = Vector3(pp.x, pp.y, pp.z)
