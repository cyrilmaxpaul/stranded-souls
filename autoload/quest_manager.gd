extends Node
## QuestManager (autoload singleton)
## Tracks the main quest, active objectives, completed steps, and progression
## flags (unlocked recipes, watched cutscenes, unlocked islands). Islands added in
## later phases drive it by calling set_objective/complete_objective and listening
## to the signals.

signal objective_added(objective_id: String)
signal objective_completed(objective_id: String)
signal quest_changed(main_quest: String)
signal recipe_unlocked(recipe_id: String)
signal cutscene_recorded(cutscene_id: String)

var main_quest: String = ""
var active_objectives: Array = []
var completed_objectives: Array = []
var unlocked_recipes: Array = []
var cutscenes_watched: Array = []
var islands_unlocked: Array = ["island_01"]


func set_main_quest(quest_id: String) -> void:
	main_quest = quest_id
	quest_changed.emit(quest_id)


func add_objective(objective_id: String) -> void:
	if objective_id in active_objectives or objective_id in completed_objectives:
		return
	active_objectives.append(objective_id)
	objective_added.emit(objective_id)


func complete_objective(objective_id: String) -> void:
	if objective_id in active_objectives:
		active_objectives.erase(objective_id)
	if objective_id not in completed_objectives:
		completed_objectives.append(objective_id)
	objective_completed.emit(objective_id)


func is_objective_complete(objective_id: String) -> bool:
	return objective_id in completed_objectives


func current_objective_text() -> String:
	return active_objectives[0] if active_objectives.size() > 0 else ""


# --- Progression flags -----------------------------------------------------

func unlock_recipe(recipe_id: String) -> void:
	if recipe_id not in unlocked_recipes:
		unlocked_recipes.append(recipe_id)
		recipe_unlocked.emit(recipe_id)


func is_recipe_unlocked(recipe_id: String) -> bool:
	return recipe_id in unlocked_recipes


func mark_cutscene_watched(cutscene_id: String) -> void:
	if cutscene_id not in cutscenes_watched:
		cutscenes_watched.append(cutscene_id)
		cutscene_recorded.emit(cutscene_id)


func has_watched_cutscene(cutscene_id: String) -> bool:
	return cutscene_id in cutscenes_watched


func unlock_island(island_id: String) -> void:
	if island_id not in islands_unlocked:
		islands_unlocked.append(island_id)


# --- Save / load -----------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"main_quest": main_quest,
		"active_objectives": active_objectives.duplicate(),
		"completed": completed_objectives.duplicate(),
		"islands_unlocked": islands_unlocked.duplicate(),
	}


func from_dict(data: Dictionary) -> void:
	main_quest = data.get("main_quest", "")
	active_objectives = data.get("active_objectives", [])
	completed_objectives = data.get("completed", [])
	islands_unlocked = data.get("islands_unlocked", ["island_01"])
	quest_changed.emit(main_quest)
