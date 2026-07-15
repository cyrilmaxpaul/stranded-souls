extends Node
## DialogueManager (autoload singleton)
## Queues subtitle lines and plays optional voice audio. The DialogueUI listens to
## these signals and renders the text; the cutscene system feeds lines through here.

signal dialogue_started()
signal line_shown(speaker: String, text: String)
signal line_hidden()
signal dialogue_finished()

var is_active: bool = false


## Show a single line for `duration` seconds (optionally with a voice clip).
func show_line(speaker: String, text: String, audio_path: String = "", duration: float = 3.0) -> void:
	is_active = true
	dialogue_started.emit()
	line_shown.emit(speaker, text)
	if not audio_path.is_empty():
		AudioManager.play_sfx(audio_path)
	await get_tree().create_timer(duration).timeout
	line_hidden.emit()
	is_active = false
	dialogue_finished.emit()


## Play an ordered list of {speaker, text, audio, duration} dictionaries.
func play_sequence(lines: Array) -> void:
	dialogue_started.emit()
	is_active = true
	for line in lines:
		line_shown.emit(line.get("speaker", ""), line.get("text", ""))
		var audio: String = line.get("audio", "")
		if not audio.is_empty():
			AudioManager.play_sfx(audio)
		await get_tree().create_timer(line.get("duration", 3.0)).timeout
		line_hidden.emit()
	is_active = false
	dialogue_finished.emit()
