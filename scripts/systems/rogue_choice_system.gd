extends Node
class_name RogueChoiceSystemClass

## RogueChoiceSystem autoload - generates and applies post-wave roguelike choices (3-pick-1)

signal choice_made(choice: Dictionary)
signal choices_presented(choices: Array)

var available_pool: Array = []
var chosen_history: Array = []  # Track what player has chosen
var excluded_ids: Array = []  # Choices that can only be picked once
var unlocked_techs: Dictionary = {}  # Tech registry: tech_id -> true
var per_wave_generation: Dictionary = {}  # Recurring per-wave resource bonuses: resource_type -> amount


func _ready() -> void:
	_load_choice_pool()


func _load_choice_pool() -> void:
	available_pool = ConfigSystem.get_roguelike_choices()


func generate_choices(count: int = 3) -> Array:
	var pool := get_available_pool()
	if pool.is_empty():
		return []

	var choices: Array = []
	var used_indices: Array = []

	# Try to get choices from different categories for variety
	var categories_used: Array = []
	var attempts: int = 0
	var max_attempts: int = count * 10

	while choices.size() < count and attempts < max_attempts:
		attempts += 1
		var index: int = RunSession.randi_index(pool.size())
		if index in used_indices:
			continue
		var choice: Dictionary = pool[index]

		# Prefer variety in categories
		var category: String = choice.get("category", "")
		if category in categories_used and attempts < count * 5:
			continue

		used_indices.append(index)
		categories_used.append(category)
		choices.append(choice)

	choices_presented.emit(choices)
	return choices


func apply_choice(choice: Dictionary) -> bool:
	var raw_effects = choice.get("effects", [])
	if not raw_effects is Array:
		push_warning("RogueChoiceSystem: Choice effects must be an array")
		return false
	var effects: Array = raw_effects
	var choice_id: String = choice.get("id", "")
	if not EffectSystem.apply_effects(effects):
		return false

	chosen_history.append(choice)

	# Remove one-time choices from pool
	if choice.get("one_time", false):
		excluded_ids.append(choice_id)

	choice_made.emit(choice)
	return true


func get_available_pool() -> Array:
	var pool: Array = []
	for choice in available_pool:
		if not choice.get("enabled", true):
			continue
		var choice_id: String = choice.get("id", "")
		if choice_id not in excluded_ids:
			var civilizations: Array = choice.get("civilizations", [])
			if not civilizations.is_empty() and RunSession.civilization_id not in civilizations:
				continue
			var min_wave: int = choice.get("min_wave", 0)
			if WaveSystem.current_wave < min_wave:
				continue
			var requirements_met := true
			for required_building in choice.get("requires_buildings", []):
				if required_building not in BuildingSystem.unlocked_buildings:
					requirements_met = false
					break
			if not requirements_met:
				continue
			var building_id := _get_unlocked_building_id(choice)
			if not building_id.is_empty() and building_id in BuildingSystem.unlocked_buildings:
				continue
			if not _is_contextually_useful(choice):
				continue
			pool.append(choice)
	return pool


func _is_contextually_useful(choice: Dictionary) -> bool:
	for effect in _get_effects(choice):
		if effect.get("op", "") == "heal_core":
			var core_nodes := get_tree().get_nodes_in_group("civilization_core")
			if not core_nodes.is_empty():
				return core_nodes[0].current_health < core_nodes[0].max_health
	return true


func get_chosen_history() -> Array:
	return chosen_history


func reset() -> void:
	chosen_history.clear()
	excluded_ids.clear()
	unlocked_techs.clear()
	per_wave_generation.clear()
	_load_choice_pool()


func unlock_tech(tech_id: String) -> void:
	if not tech_id.is_empty():
		unlocked_techs[tech_id] = true


## Returns true if the given tech has been unlocked via a roguelike choice
func is_tech_unlocked(tech_id: String) -> bool:
	return unlocked_techs.has(tech_id)


## Returns all currently unlocked tech IDs
func get_unlocked_techs() -> Array:
	return unlocked_techs.keys()


func add_per_wave_generation(resource_type: String, value: int) -> void:
	if resource_type.is_empty() or value == 0:
		return
	if not per_wave_generation.has(resource_type):
		per_wave_generation[resource_type] = 0
	per_wave_generation[resource_type] += value


## Called at the start of each wave to grant recurring resource generation bonuses
func apply_per_wave_generation() -> void:
	for resource_type in per_wave_generation.keys():
		var amount: int = per_wave_generation[resource_type]
		if amount > 0:
			ResourceSystem.add_resource(resource_type, amount)


func _get_effects(choice: Dictionary) -> Array:
	var raw_effects = choice.get("effects", [])
	return raw_effects if raw_effects is Array else []


func _get_unlocked_building_id(choice: Dictionary) -> String:
	for effect in _get_effects(choice):
		if effect is Dictionary and effect.get("op", "") == "unlock_building":
			return effect.get("building_id", "")
	return ""
