extends Node
class_name ConfigSystemClass

## ConfigSystem autoload - loads and caches JSON config files from data/ directory

var _cache: Dictionary = {}  # path -> parsed data
var _buildings_config: Dictionary = {}
var _enemies_config: Dictionary = {}
var _waves_config: Dictionary = {}
var _roguelike_config: Dictionary = {}
var _campaign_chapters_config: Dictionary = {}
var _scenarios_config: Dictionary = {}


func _ready() -> void:
	_preload_configs()


func _preload_configs() -> void:
	_buildings_config = load_config("res://data/buildings.json")
	_enemies_config = load_config("res://data/enemies.json")
	_waves_config = load_config("res://data/waves.json")
	_roguelike_config = load_config("res://data/roguelike_choices.json")
	_campaign_chapters_config = load_config("res://data/campaign_chapters.json")
	_scenarios_config = load_config("res://data/scenarios.json")


func load_config(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]

	if not FileAccess.file_exists(path):
		push_warning("ConfigSystem: Config file not found: " + path)
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("ConfigSystem: Failed to open config file: " + path)
		return {}

	var json_text := file.get_as_text()
	file.close()

	var json := JSON.new()
	var error := json.parse(json_text)
	if error != OK:
		push_warning("ConfigSystem: Failed to parse JSON in " + path + ": " + json.get_error_message())
		return {}

	var data: Dictionary = {}
	if json.data is Dictionary:
		data = json.data
	else:
		data = {"data": json.data}

	_cache[path] = data
	return data


func get_building_config(building_id: String) -> Dictionary:
	var buildings: Array = _buildings_config.get("buildings", [])
	for building in buildings:
		if building.get("id", "") == building_id:
			return building
	return {}


func get_enemy_config(enemy_id: String) -> Dictionary:
	var enemies: Array = _enemies_config.get("enemies", [])
	for enemy in enemies:
		if enemy.get("id", "") == enemy_id:
			return enemy
	return {}


func get_wave_config(wave_num: int) -> Dictionary:
	var waves: Array = _waves_config.get("waves", [])
	if wave_num < 1 or wave_num > waves.size():
		return {}
	return waves[wave_num - 1]


func get_roguelike_choices() -> Array:
	return _roguelike_config.get("choices", [])


func get_choices_by_category(category: String) -> Array:
	var all_choices: Array = get_roguelike_choices()
	var filtered: Array = []
	for choice in all_choices:
		if choice.get("category", "") == category:
			filtered.append(choice)
	return filtered


func get_campaign_chapters() -> Array:
	return _campaign_chapters_config.get("chapters", [])


func get_campaign_chapter(chapter_id: String) -> Dictionary:
	for chapter in get_campaign_chapters():
		if chapter.get("id", "") == chapter_id:
			return chapter
	return {}


func get_scenarios_config() -> Dictionary:
	return _scenarios_config


func get_scenarios() -> Array:
	return _scenarios_config.get("scenarios", [])


func get_scenario(scenario_id: String) -> Dictionary:
	for scenario in get_scenarios():
		if scenario.get("id", "") == scenario_id:
			return scenario
	return {}


func reload_configs() -> void:
	_cache.clear()
	_preload_configs()


func get_all_building_ids() -> Array:
	var buildings: Array = _buildings_config.get("buildings", [])
	var ids: Array = []
	for building in buildings:
		ids.append(building.get("id", ""))
	return ids


func get_all_enemy_ids() -> Array:
	var enemies: Array = _enemies_config.get("enemies", [])
	var ids: Array = []
	for enemy in enemies:
		ids.append(enemy.get("id", ""))
	return ids
