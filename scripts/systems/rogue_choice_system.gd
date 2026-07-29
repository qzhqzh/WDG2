extends Node
class_name RogueChoiceSystemClass

## RogueChoiceSystem autoload - generates and applies post-wave roguelike choices (3-pick-1)

signal choice_made(choice: Dictionary)
signal choices_presented(choices: Array)

enum ChoiceType {
	BUILDING_UNLOCK,
	RESOURCE_BONUS,
	STAT_UPGRADE,
	TECH_UNLOCK,
	SPECIAL_ABILITY
}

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


func apply_choice(choice: Dictionary) -> void:
	var choice_type: String = choice.get("type", "")
	var effects: Dictionary = choice.get("effects", {})
	var choice_id: String = choice.get("id", "")

	match choice_type:
		"BUILDING_UNLOCK":
			_apply_building_unlock(effects)
		"RESOURCE_BONUS":
			_apply_resource_bonus(effects)
		"STAT_UPGRADE":
			_apply_stat_upgrade(effects)
		"TECH_UNLOCK":
			_apply_tech_unlock(effects)
		"SPECIAL_ABILITY":
			_apply_special_ability(effects)

	chosen_history.append(choice)

	# Remove one-time choices from pool
	if choice.get("one_time", false):
		excluded_ids.append(choice_id)

	choice_made.emit(choice)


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
			var building_id: String = choice.get("effects", {}).get("building_id", "")
			if not building_id.is_empty() and building_id in BuildingSystem.unlocked_buildings:
				continue
			if not _is_contextually_useful(choice):
				continue
			pool.append(choice)
	return pool


func _is_contextually_useful(choice: Dictionary) -> bool:
	var effects: Dictionary = choice.get("effects", {})
	if effects.get("ability_type", "") == "heal_core":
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


func _apply_building_unlock(effects: Dictionary) -> void:
	var building_id: String = effects.get("building_id", "")
	if not building_id.is_empty():
		BuildingSystem.unlock_building(building_id)


func _apply_resource_bonus(effects: Dictionary) -> void:
	for resource_type in effects.keys():
		var amount: int = effects[resource_type]
		ResourceSystem.add_resource(resource_type, amount)


func _apply_stat_upgrade(effects: Dictionary) -> void:
	var target: String = effects.get("target", "")
	var stat: String = effects.get("stat", "")
	var value = effects.get("value", 0)

	match target:
		"buildings":
			_upgrade_all_buildings(stat, value)
		"core":
			_upgrade_core(stat, value)
		"resources":
			_upgrade_resource_generation(stat, value)


func _apply_tech_unlock(effects: Dictionary) -> void:
	# Tech unlocks enable new mechanics that other systems can query
	var tech_id: String = effects.get("tech_id", "")
	if not tech_id.is_empty():
		unlocked_techs[tech_id] = true


## Returns true if the given tech has been unlocked via a roguelike choice
func is_tech_unlocked(tech_id: String) -> bool:
	return unlocked_techs.has(tech_id)


## Returns all currently unlocked tech IDs
func get_unlocked_techs() -> Array:
	return unlocked_techs.keys()


func _apply_special_ability(effects: Dictionary) -> void:
	# Special abilities are unique powerful effects
	var ability_type: String = effects.get("ability_type", "")
	match ability_type:
		"heal_core":
			var amount: int = effects.get("amount", 50)
			var core_nodes := get_tree().get_nodes_in_group("civilization_core")
			if not core_nodes.is_empty():
				core_nodes[0].heal(amount)
		"damage_all_enemies":
			var damage: int = effects.get("amount", 25)
			for enemy in EnemySystem.active_enemies.duplicate():
				if enemy != null and is_instance_valid(enemy):
					CombatSystem.apply_damage(enemy, damage)


func _upgrade_all_buildings(stat: String, value) -> void:
	BuildingSystem.add_stat_bonus(stat, value)


func _upgrade_core(stat: String, value) -> void:
	var core_nodes := get_tree().get_nodes_in_group("civilization_core")
	if core_nodes.is_empty():
		return
	var core: Node2D = core_nodes[0]
	match stat:
		"max_health":
			core.max_health += value
			core.current_health += value


func _upgrade_resource_generation(stat: String, value) -> void:
	# Register a recurring per-wave resource bonus
	if not per_wave_generation.has(stat):
		per_wave_generation[stat] = 0
	per_wave_generation[stat] += value


## Called at the start of each wave to grant recurring resource generation bonuses
func apply_per_wave_generation() -> void:
	for resource_type in per_wave_generation.keys():
		var amount: int = per_wave_generation[resource_type]
		if amount > 0:
			ResourceSystem.add_resource(resource_type, amount)
