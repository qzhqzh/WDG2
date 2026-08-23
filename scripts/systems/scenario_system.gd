extends Node
class_name ScenarioSystemClass

## Selects one of the small playable historical slices used during exploration.
## Canonical campaign unlocking stays in StoryArchiveSystem; these three slices
## are deliberately available from the title screen for rapid playtesting.

signal scenario_changed(scenario_id: String, scenario: Dictionary)

var _scenarios: Array = []
var _scenario_by_id: Dictionary = {}
var current_scenario_id: String = ""


func _ready() -> void:
	reload_scenarios()


func reload_scenarios() -> void:
	_scenarios = ConfigSystem.get_scenarios().duplicate(true)
	_scenarios.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("order", 0)) < int(b.get("order", 0))
	)
	_scenario_by_id.clear()
	for scenario in _scenarios:
		var scenario_id: String = scenario.get("id", "")
		if not scenario_id.is_empty():
			_scenario_by_id[scenario_id] = scenario
	var configured_default := str(ConfigSystem.get_scenarios_config().get("default_scenario_id", ""))
	if current_scenario_id.is_empty() or not _scenario_by_id.has(current_scenario_id):
		current_scenario_id = configured_default
	if current_scenario_id.is_empty() and not _scenarios.is_empty():
		current_scenario_id = str(_scenarios[0].get("id", ""))


func get_scenarios() -> Array:
	return _scenarios.duplicate(true)


func get_scenario(scenario_id: String) -> Dictionary:
	return _scenario_by_id.get(scenario_id, {}).duplicate(true)


func get_current_scenario() -> Dictionary:
	return get_scenario(current_scenario_id)


func select_scenario(scenario_id: String) -> bool:
	if not _scenario_by_id.has(scenario_id):
		push_warning("Unknown scenario: %s" % scenario_id)
		return false
	if scenario_id == current_scenario_id:
		return true
	current_scenario_id = scenario_id
	var scenario := get_current_scenario()
	scenario_changed.emit(current_scenario_id, scenario)
	return true


func get_current_playtest_rule() -> Dictionary:
	return get_current_scenario().get("playtest_rule", {}).duplicate(true)


func apply_current_playtest_rule() -> void:
	## Apply after the normal new-game resets. Keeping these values in scenario
	## data lets us test identity beyond art without forking the combat code.
	var scenario := get_current_scenario()
	var roster: Array = scenario.get("building_roster", [])
	if not roster.is_empty():
		BuildingSystem.set_unlocked_buildings(roster)
	var rule := get_current_playtest_rule()
	for resource_type in rule.get("starting_resources", {}).keys():
		ResourceSystem.add_resource(str(resource_type), int(rule["starting_resources"][resource_type]))
	for stat_name in rule.get("building_bonuses", {}).keys():
		BuildingSystem.add_stat_bonus(str(stat_name), rule["building_bonuses"][stat_name])


func get_characters() -> Array:
	return get_current_scenario().get("characters", []).duplicate(true)


func get_character(character_id: String) -> Dictionary:
	for character in get_characters():
		if character.get("id", "") == character_id:
			var result: Dictionary = character.duplicate(true)
			result["category"] = "character"
			return result
	return {}


func get_guide_character() -> Dictionary:
	var scenario := get_current_scenario()
	return get_character(str(scenario.get("guide_character_id", "")))


func get_building_profile(building_id: String) -> Dictionary:
	var result := ConfigSystem.get_building_config(building_id).duplicate(true)
	var current_scenario := get_current_scenario()
	if not result.has("sources"):
		result["sources"] = current_scenario.get("sources", []).duplicate(true)
	result["id"] = building_id
	result["category"] = "building"
	return result


func get_enemy_profile(enemy_id: String) -> Dictionary:
	var result := ConfigSystem.get_enemy_config(enemy_id).duplicate(true)
	var scenario_profiles: Dictionary = get_current_scenario().get("enemy_profiles", {})
	result.merge(scenario_profiles.get(enemy_id, {}), true)
	result["id"] = enemy_id
	result["category"] = "enemy"
	return result


func get_core_profile() -> Dictionary:
	var scenario := get_current_scenario()
	return {
		"id": "CivilizationCore",
		"category": "core",
		"name": scenario.get("core_name", "纪元锚"),
		"role": scenario.get("core_role", "需要守护的核心"),
		"description": scenario.get("core_description", ""),
		"history_note": scenario.get("historical_note", ""),
		"story_link": scenario.get("story_summary", ""),
		"portrait": scenario.get("core_texture", "res://assets/sprites/buildings/civilization-core-v1.png"),
	}


func get_rift_profile() -> Dictionary:
	var scenario := get_current_scenario()
	var result: Dictionary = scenario.get("spawn_rift", {}).duplicate(true)
	if result.is_empty():
		return {}
	result["category"] = "rift"
	result["portrait"] = result.get("texture", "")
	if not result.has("sources"):
		result["sources"] = scenario.get("sources", []).duplicate(true)
	return result


func get_catalog_entries(category: String) -> Array:
	match category:
		"scene":
			return [get_current_scenario()]
		"character":
			var characters: Array = []
			for character in get_characters():
				var entry: Dictionary = character.duplicate(true)
				entry["category"] = "character"
				characters.append(entry)
			return characters
		"building":
			var buildings: Array = []
			for building_id in BuildingSystem.get_unlocked_buildings():
				buildings.append(get_building_profile(building_id))
			return buildings
		"enemy":
			var enemies: Array = []
			for enemy_id in ConfigSystem.get_all_enemy_ids():
				enemies.append(get_enemy_profile(enemy_id))
			return enemies
		"core":
			return [get_core_profile()]
		_:
			return []
