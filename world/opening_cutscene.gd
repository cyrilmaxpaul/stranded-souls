extends Node
## Opening cutscene for Island 1: Kael waking in the wreck. Environmental
## storytelling with a few narration/character lines. Runs once (guarded by
## QuestManager). Reuses UIManager cinematic bars, CameraManager CUTSCENE mode,
## and DialogueManager. The tree is NOT paused during CUTSCENE, so the dialogue
## timers advance.

func play() -> void:
	if QuestManager.has_watched_cutscene("opening"):
		return
	QuestManager.mark_cutscene_watched("opening")

	GameManager.begin_cutscene()
	UIManager.show_cinematic_bars()
	CameraManager.switch_camera_mode(CameraManager.CameraMode.CUTSCENE, 0.5)
	AudioManager.play_music("res://audio/music/cutscene.ogg")

	await DialogueManager.play_sequence([
		{"speaker": "", "text": "The storm has passed. Only splinters of the boat remain on the sand.", "duration": 3.5},
		{"speaker": "Kael", "text": "...Mira? Mira?! Where... where am I?", "duration": 3.5},
		{"speaker": "", "text": "Search the wreck. Survive. Find a way off this island.", "duration": 3.0},
	])

	UIManager.hide_cinematic_bars()
	CameraManager.switch_camera_mode(CameraManager.CameraMode.OPEN_WORLD, 0.8)
	AudioManager.play_music("res://audio/music/beach.ogg")
	GameManager.end_cutscene()
