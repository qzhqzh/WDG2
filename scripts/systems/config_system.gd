extends Node
class_name ConfigSystemClass

## Loads, validates, and indexes data-driven content.

signal content_loaded(error_count: int)

const MANIFEST_PATH := "res://data/content_manifest.json"
const EXTERNAL_PACKS_DIR := "user://content_packs"

var _cache: Dictionary = {}
var _buildings_config: Dictionary = {}
var _enemies_config: Dictionary = {}
var _waves_config: Dictionary = {}
var _roguelike_config: Dictionary = {}
var _civilizations_config: Dictionary = {}
var _localization_config: Dictionary = {}
var _indexes: Dictionary = {}
var validation_errors: Array[String] = []
var active_locale: String = "zh"


func _init() -> void:
	_mount_external_resource_packs()


func _ready() -> void:
	_preload_configs()


func _preload_configs() -> void:
	validation_errors.clear()
	var manifest := load_config(MANIFEST_PATH)
	var files: Dictionary = manifest.get("files", {})
	_buildings_config = load_config(files.get("buildings", "res://data/buildings.json"))
	_enemies_config = load_config(files.get("enemies", "res://data/enemies.json"))
	_waves_config = load_config(files.get("waves", "res://data/waves.json"))
	_roguelike_config = load_config(files.get("choices", "res://data/roguelike_choices.json"))
	_civilizations_config = load_config(files.get("civilizations", "res://data/civilizations.json"))
	_localization_config = load_config(files.get("localization", "res://data/localization.json"))
	_load_external_json_packs()
	_rebuild_indexes()
	_validate_content()
	content_loaded.emit(validation_errors.size())


func load_config(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]

	if not FileAccess.file_exists(path):
		_record_error("Config file not found: " + path)
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_record_error("Failed to open config file: " + path)
		return {}

	var json_text := file.get_as_text()
	file.close()

	var json := JSON.new()
	var error := json.parse(json_text)
	if error != OK:
		_record_error("Failed to parse JSON in %s: %s" % [path, json.get_error_message()])
		return {}

	var data: Dictionary = {}
	if json.data is Dictionary:
		data = json.data
	else:
		data = {"data": json.data}

	_cache[path] = data
	return data


func get_building_config(building_id: String) -> Dictionary:
	return _indexes.get("buildings", {}).get(building_id, {})


func get_enemy_config(enemy_id: String) -> Dictionary:
	return _indexes.get("enemies", {}).get(enemy_id, {})


func get_wave_config(wave_num: int) -> Dictionary:
	var waves: Array = _waves_config.get("waves", [])
	if wave_num < 1 or wave_num > waves.size():
		return {}
	return waves[wave_num - 1]


func get_roguelike_choices() -> Array:
	return _roguelike_config.get("choices", [])


func get_civilization_config(civilization_id: String) -> Dictionary:
	return _indexes.get("civilizations", {}).get(civilization_id, {})


func get_civilizations() -> Array:
	return _civilizations_config.get("civilizations", [])


func get_text(key: String, fallback: String = "") -> String:
	var locales: Dictionary = _localization_config.get("locales", {})
	var active: Dictionary = locales.get(active_locale, locales.get("zh", {}))
	return active.get(key, fallback if not fallback.is_empty() else key)


func set_locale(locale: String) -> void:
	if _localization_config.get("locales", {}).has(locale):
		active_locale = locale
		TranslationServer.set_locale(locale)


func get_visual(content: Dictionary) -> Dictionary:
	return content.get("visual", {})


func get_content_name(content: Dictionary) -> String:
	return get_text(
		content.get("name_key", ""),
		content.get("fallback_name", content.get("name", content.get("id", "未命名内容")))
	)


func get_content_description(content: Dictionary) -> String:
	return get_text(
		content.get("description_key", ""),
		content.get("fallback_description", content.get("description", ""))
	)


func has_blocking_errors() -> bool:
	return not validation_errors.is_empty()


func get_choices_by_category(category: String) -> Array:
	var all_choices: Array = get_roguelike_choices()
	var filtered: Array = []
	for choice in all_choices:
		if choice.get("category", "") == category:
			filtered.append(choice)
	return filtered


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


func _rebuild_indexes() -> void:
	_indexes.clear()
	_indexes["buildings"] = _index_collection(_buildings_config.get("buildings", []), "building")
	_indexes["enemies"] = _index_collection(_enemies_config.get("enemies", []), "enemy")
	_indexes["civilizations"] = _index_collection(
		_civilizations_config.get("civilizations", []), "civilization"
	)
	_indexes["choices"] = _index_collection(_roguelike_config.get("choices", []), "choice")


func _index_collection(items: Array, kind: String) -> Dictionary:
	var result: Dictionary = {}
	for raw_item in items:
		if not raw_item is Dictionary:
			_record_error("%s entry is not an object" % kind.capitalize())
			continue
		var item: Dictionary = raw_item
		var content_id: String = item.get("id", "")
		if content_id.is_empty():
			_record_error("%s entry has no id" % kind.capitalize())
		elif result.has(content_id):
			_record_error("Duplicate %s id: %s" % [kind, content_id])
		else:
			result[content_id] = item
	return result


func _validate_content() -> void:
	var supported_effects: Array[String] = [
		"add_resource", "unlock_building", "heal_core", "heal_all_buildings",
		"damage_all_enemies", "slow_all_enemies"
	]
	for civilization in get_civilizations():
		for building_id in civilization.get("starting_buildings", []):
			if get_building_config(building_id).is_empty():
				_record_error(
					"Civilization %s references missing building %s"
					% [civilization.get("id", "?"), building_id]
				)
		for effect in civilization.get("ability", {}).get("effects", []):
			var operation: String = effect.get("op", "")
			if operation not in supported_effects:
				_record_error(
					"Civilization %s uses unsupported effect %s"
					% [civilization.get("id", "?"), operation]
				)

	var waves: Array = _waves_config.get("waves", [])
	for wave in waves:
		for enemy_group in wave.get("enemies", []):
			var enemy_id: String = enemy_group.get("enemy_id", "")
			if get_enemy_config(enemy_id).is_empty():
				_record_error(
					"Wave %s references missing enemy %s"
					% [wave.get("wave_number", "?"), enemy_id]
				)

	for choice in get_roguelike_choices():
		var building_id: String = choice.get("effects", {}).get("building_id", "")
		if not building_id.is_empty() and get_building_config(building_id).is_empty():
			_record_error(
				"Choice %s references missing building %s"
				% [choice.get("id", "?"), building_id]
			)

	for error_message in validation_errors:
		push_error("ConfigSystem: " + error_message)


func _record_error(message: String) -> void:
	if message not in validation_errors:
		validation_errors.append(message)


func _mount_external_resource_packs() -> void:
	var directory := DirAccess.open(EXTERNAL_PACKS_DIR)
	if directory == null:
		return
	var files := directory.get_files()
	files.sort()
	for file_name in files:
		var extension := file_name.get_extension().to_lower()
		if extension not in ["pck", "zip"]:
			continue
		var pack_path := EXTERNAL_PACKS_DIR.path_join(file_name)
		if not ProjectSettings.load_resource_pack(pack_path, false):
			push_warning("ConfigSystem: Failed to mount resource pack " + pack_path)


func _load_external_json_packs() -> void:
	var directory := DirAccess.open(EXTERNAL_PACKS_DIR)
	if directory == null:
		return
	var files := directory.get_files()
	files.sort()
	for file_name in files:
		if file_name.get_extension().to_lower() != "json":
			continue
		var pack := load_config(EXTERNAL_PACKS_DIR.path_join(file_name))
		_merge_content_pack(pack)


func _merge_content_pack(pack: Dictionary) -> void:
	var targets := {
		"buildings": _buildings_config,
		"enemies": _enemies_config,
		"waves": _waves_config,
		"choices": _roguelike_config,
		"civilizations": _civilizations_config
	}
	for collection_name in targets:
		var additions: Array = pack.get(collection_name, [])
		if additions.is_empty():
			continue
		var target: Dictionary = targets[collection_name]
		var existing: Array = target.get(collection_name, [])
		existing.append_array(additions)
		target[collection_name] = existing
	var pack_locales: Dictionary = pack.get("localization", {})
	var locales: Dictionary = _localization_config.get("locales", {})
	for locale in pack_locales:
		var entries: Dictionary = locales.get(locale, {})
		entries.merge(pack_locales[locale], false)
		locales[locale] = entries
	_localization_config["locales"] = locales
