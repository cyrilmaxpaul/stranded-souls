class_name PlayerStats
extends Resource
## Per-character survival stats. Loaded from a .tres, duplicated at runtime by
## GameManager so gameplay never edits the on-disk resource. Emits signals so the
## HUD updates without polling.

signal health_changed(current: float, maximum: float)
signal hunger_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
signal died()

@export var display_name: String = "Survivor"
@export var max_health: float = 100.0
@export var current_health: float = 100.0
@export var max_hunger: float = 100.0
@export var current_hunger: float = 100.0
@export var max_stamina: float = 100.0
@export var current_stamina: float = 100.0
@export var attack_power: float = 10.0
@export var move_speed: float = 5.0
@export var sprint_speed: float = 8.0
@export var jump_force: float = 10.0
@export var can_solve_puzzles: bool = false
@export var stealth_bonus: float = 0.0  # reduces enemy detection radius

var is_dead: bool = false


func take_damage(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	current_health = clampf(current_health - amount, 0.0, max_health)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		die()


func consume_food(amount: float) -> void:
	current_hunger = clampf(current_hunger + amount, 0.0, max_hunger)
	hunger_changed.emit(current_hunger, max_hunger)
	# Small health restore when eating.
	current_health = clampf(current_health + amount * 0.2, 0.0, max_health)
	health_changed.emit(current_health, max_health)


func use_medicine(amount: float) -> void:
	current_health = clampf(current_health + amount, 0.0, max_health)
	health_changed.emit(current_health, max_health)


func drain_hunger(amount: float) -> void:
	current_hunger = clampf(current_hunger - amount, 0.0, max_hunger)
	hunger_changed.emit(current_hunger, max_hunger)
	# Starving damages health.
	if current_hunger <= 0.0:
		take_damage(amount * 0.5)


func use_stamina(amount: float) -> bool:
	if current_stamina < amount:
		return false
	current_stamina = clampf(current_stamina - amount, 0.0, max_stamina)
	stamina_changed.emit(current_stamina, max_stamina)
	return true


func restore_stamina(amount: float) -> void:
	current_stamina = clampf(current_stamina + amount, 0.0, max_stamina)
	stamina_changed.emit(current_stamina, max_stamina)


func heal_full() -> void:
	is_dead = false
	current_health = max_health
	current_hunger = max_hunger
	current_stamina = max_stamina
	health_changed.emit(current_health, max_health)
	hunger_changed.emit(current_hunger, max_hunger)
	stamina_changed.emit(current_stamina, max_stamina)


func die() -> void:
	if is_dead:
		return
	is_dead = true
	died.emit()


# --- Save / load -----------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"health": current_health,
		"hunger": current_hunger,
		"stamina": current_stamina,
		"max_health": max_health,
	}


func from_dict(data: Dictionary) -> void:
	current_health = data.get("health", current_health)
	current_hunger = data.get("hunger", current_hunger)
	current_stamina = data.get("stamina", current_stamina)
	max_health = data.get("max_health", max_health)
	is_dead = current_health <= 0.0
	health_changed.emit(current_health, max_health)
	hunger_changed.emit(current_hunger, max_hunger)
	stamina_changed.emit(current_stamina, max_stamina)
