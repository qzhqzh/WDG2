extends Node
class_name ConfigSystemClass

## Loads, validates, and indexes data-driven content.

signal content_loaded(error_count: int)

const MANIFEST_PATH := "res://data/content_manifest.json"
const EXTERNAL_PACKS_DIR := "user://content_packs"
const SUPPORTED_EFFECT_OPERATIONS: Array[String] = [
	"add_resource",
	"unlock_building",
	"add_stat",
	"heal_core",
	"heal_all_buildings",
	"damage_all_enemies",
	"slow_all_enemies",
	"grant_per_wave",
	"unlock_tech"
]
const RESOURCE_TYPES: Array[String] = ["gold", "wood", "stone", "food"]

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
var external_json_packs_dir: String = EXTERNAL_PACKS_DIR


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

	if not json.data is Dictionary:
		_record_error("Config root must be an object: " + path)
		return {}
	var data: Dictionary = json.data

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


func get_waves() -> Array:
	return _waves_config.get("waves", [])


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
		var raw_content_id = item.get("id", "")
		if not raw_content_id is String:
			_record_error("%s entry id must be a string" % kind.capitalize())
			continue
		var content_id: String = raw_content_id
		if content_id.is_empty():
			_record_error("%s entry has no id" % kind.capitalize())
		elif result.has(content_id):
			_record_error("Duplicate %s id: %s" % [kind, content_id])
		else:
			result[content_id] = item
	return result


func _validate_content() -> void:
	for civilization in get_civilizations():
		for building_id in civilization.get("starting_buildings", []):
			if get_building_config(building_id).is_empty():
				_record_error(
					"Civilization %s references missing building %s"
					% [civilization.get("id", "?"), building_id]
				)
		_validate_effects(
			civilization.get("ability", {}).get("effects", []),
			"Civilization %s" % civilization.get("id", "?"),
			true
		)

	var waves := _sort_and_validate_waves()
	for wave in waves:
		for enemy_group in wave.get("enemies", []):
			var enemy_id: String = enemy_group.get("enemy_id", "")
			if get_enemy_config(enemy_id).is_empty():
				_record_error(
					"Wave %s references missing enemy %s"
					% [wave.get("wave_number", "?"), enemy_id]
				)

	for choice in get_roguelike_choices():
		_validate_effects(
			choice.get("effects", []),
			"Choice %s" % choice.get("id", "?"),
			choice.get("enabled", true)
		)

	for error_message in validation_errors:
		push_error("ConfigSystem: " + error_message)


func _sort_and_validate_waves() -> Array:
	var waves: Array = _waves_config.get("waves", [])
	waves.sort_custom(
		func(left: Dictionary, right: Dictionary):
			return int(left.get("wave_number", 0)) < int(right.get("wave_number", 0))
	)
	_waves_config["waves"] = waves
	var seen_numbers: Dictionary = {}
	for wave_index in range(waves.size()):
		var wave_number := int(waves[wave_index].get("wave_number", 0))
		if seen_numbers.has(wave_number):
			_record_error("Duplicate wave_number: %d" % wave_number)
		seen_numbers[wave_number] = true
		var expected_number := wave_index + 1
		if wave_number != expected_number:
			_record_error(
				"Wave numbers must be continuous; expected %d, found %d"
				% [expected_number, wave_number]
			)
	return waves


func _record_error(message: String) -> void:
	if message not in validation_errors:
		validation_errors.append(message)


func _validate_effects(raw_effects, owner: String, require_effect: bool) -> void:
	if not raw_effects is Array:
		_record_error("%s effects must be an array" % owner)
		return
	if require_effect and raw_effects.is_empty():
		_record_error("%s effects must contain at least one operation" % owner)
		return
	for effect_index in range(raw_effects.size()):
		var error_message := get_effect_validation_error(raw_effects[effect_index])
		if not error_message.is_empty():
			_record_error("%s %s" % [owner, error_message])


func get_effect_validation_error(raw_effect) -> String:
	if not raw_effect is Dictionary:
		return "effect must be an object"
	var effect: Dictionary = raw_effect
	var raw_operation = effect.get("op", "")
	if not raw_operation is String or raw_operation not in SUPPORTED_EFFECT_OPERATIONS:
		return "uses unsupported effect %s" % str(raw_operation)
	var operation: String = raw_operation
	match operation:
		"unlock_building":
			var raw_building_id = effect.get("building_id", "")
			if (
				not raw_building_id is String
				or raw_building_id.is_empty()
				or get_building_config(raw_building_id).is_empty()
			):
				return "references missing building %s" % str(raw_building_id)
		"add_resource", "grant_per_wave":
			var raw_resource = effect.get("resource", "")
			if not raw_resource is String or raw_resource not in RESOURCE_TYPES:
				return "references unknown resource %s" % str(raw_resource)
			if not _is_positive_integer(effect.get("value")):
				return "%s value must be a positive integer" % operation
		"add_stat":
			var stat_error := _get_stat_effect_error(effect)
			if not stat_error.is_empty():
				return stat_error
		"heal_core", "heal_all_buildings", "damage_all_enemies":
			if not _is_positive_integer(effect.get("value")):
				return "%s value must be a positive integer" % operation
		"slow_all_enemies":
			var multiplier = effect.get("multiplier")
			if (
				not _is_number(multiplier)
				or float(multiplier) <= 0.0
				or float(multiplier) > 1.0
			):
				return "slow_all_enemies multiplier must be within (0, 1]"
			if not _is_positive_number(effect.get("duration")):
				return "slow_all_enemies duration must be a positive number"
		"unlock_tech":
			var raw_tech_id = effect.get("tech_id", "")
			if not raw_tech_id is String or raw_tech_id.is_empty():
				return "has an empty tech id"
	return ""


func _get_stat_effect_error(effect: Dictionary) -> String:
	var raw_target = effect.get("target", {})
	if not raw_target is Dictionary:
		return "add_stat target must be an object"
	var raw_scope = raw_target.get("scope", "")
	var raw_stat = effect.get("stat", "")
	if not raw_scope is String or not raw_stat is String:
		return "add_stat scope and stat must be strings"
	var allowed_stats := {
		"buildings": ["attack_damage", "attack_range", "attack_speed", "health"],
		"core": ["max_health"]
	}
	if raw_scope not in allowed_stats or raw_stat not in allowed_stats[raw_scope]:
		return "uses unsupported stat target %s.%s" % [raw_scope, raw_stat]
	var value = effect.get("value")
	if (
		raw_scope == "core"
		or raw_stat in ["attack_damage", "health"]
	):
		if not _is_positive_integer(value):
			return "add_stat value for %s.%s must be a positive integer" % [
				raw_scope, raw_stat
			]
	elif not _is_positive_number(value):
		return "add_stat value for %s.%s must be positive" % [raw_scope, raw_stat]
	return ""


func _is_number(value) -> bool:
	return value is int or value is float


func _is_positive_number(value) -> bool:
	return _is_number(value) and float(value) > 0.0


func _is_integer_number(value) -> bool:
	return _is_number(value) and floorf(float(value)) == float(value)


func _is_positive_integer(value) -> bool:
	return _is_integer_number(value) and float(value) > 0.0


func _is_non_negative_integer(value) -> bool:
	return _is_integer_number(value) and float(value) >= 0.0


func _is_non_negative_number(value) -> bool:
	return _is_number(value) and float(value) >= 0.0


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
	var directory := DirAccess.open(external_json_packs_dir)
	if directory == null:
		return
	var files := directory.get_files()
	files.sort()
	for file_name in files:
		if file_name.get_extension().to_lower() != "json":
			continue
		var pack := load_config(external_json_packs_dir.path_join(file_name))
		_merge_content_pack(pack, file_name)


func _merge_content_pack(pack: Dictionary, source_name: String = "content pack") -> void:
	var targets := {
		"buildings": _buildings_config,
		"enemies": _enemies_config,
		"waves": _waves_config,
		"choices": _roguelike_config,
		"civilizations": _civilizations_config
	}
	for collection_name in targets:
		var raw_additions = pack.get(collection_name, [])
		if not raw_additions is Array:
			_record_error(
				"%s field '%s' must be an array" % [source_name, collection_name]
			)
			continue
		var additions: Array = raw_additions
		if additions.is_empty():
			continue
		var target: Dictionary = targets[collection_name]
		var raw_existing = target.get(collection_name, [])
		if not raw_existing is Array:
			_record_error("Base field '%s' must be an array" % collection_name)
			continue
		var existing: Array = raw_existing
		var valid_additions: Array = []
		for entry_index in range(additions.size()):
			var entry_owner := "%s field '%s' entry %d" % [
				source_name, collection_name, entry_index
			]
			if not _is_valid_pack_entry(collection_name, additions[entry_index], entry_owner):
				continue
			valid_additions.append(additions[entry_index])
		existing.append_array(valid_additions)
		target[collection_name] = existing
	var raw_pack_locales = pack.get("localization", {})
	if not raw_pack_locales is Dictionary:
		_record_error("%s field 'localization' must be an object" % source_name)
		return
	var pack_locales: Dictionary = raw_pack_locales
	var raw_locales = _localization_config.get("locales", {})
	if not raw_locales is Dictionary:
		_record_error("Base field 'locales' must be an object")
		return
	var locales: Dictionary = raw_locales
	for locale in pack_locales:
		var raw_pack_entries = pack_locales[locale]
		if not raw_pack_entries is Dictionary:
			_record_error(
				"%s localization '%s' must be an object" % [source_name, locale]
			)
			continue
		var raw_entries = locales.get(locale, {})
		if not raw_entries is Dictionary:
			_record_error("Base localization '%s' must be an object" % locale)
			continue
		var entries: Dictionary = raw_entries
		var valid_entries: Dictionary = {}
		for key in raw_pack_entries:
			if not raw_pack_entries[key] is String:
				_record_error(
					"%s localization '%s.%s' must be a string"
					% [source_name, locale, key]
				)
				continue
			valid_entries[key] = raw_pack_entries[key]
		entries.merge(valid_entries, false)
		locales[locale] = entries
	_localization_config["locales"] = locales


func _is_valid_pack_entry(collection_name: String, raw_entry, owner: String) -> bool:
	if not raw_entry is Dictionary:
		_record_error("%s must be an object" % owner)
		return false
	var entry: Dictionary = raw_entry
	if collection_name != "waves" and not _has_non_empty_string(entry, "id", owner):
		return false
	match collection_name:
		"buildings":
			return _validate_building_shape(entry, owner)
		"enemies":
			return _validate_enemy_shape(entry, owner)
		"waves":
			return _validate_wave_shape(entry, owner)
		"choices":
			return _validate_choice_shape(entry, owner)
		"civilizations":
			return _validate_civilization_shape(entry, owner)
	return true


func _validate_building_shape(building: Dictionary, owner: String) -> bool:
	if not (
		_validate_content_text_fields(building, owner)
		and _validate_optional_strings(
			building, ["building_type", "placement", "era"], owner
		)
		and _validate_optional_string_array(building, "tags", owner)
		and _validate_optional_resource_dictionary(building, "cost", owner)
		and _validate_optional_positive_integer(building, "health", owner)
		and _validate_optional_non_negative_integer(
			building, "attack_damage", owner
		)
		and _validate_optional_non_negative_number(
			building, "attack_range", owner
		)
		and _validate_optional_non_negative_number(
			building, "attack_speed", owner
		)
		and _validate_optional_string_dictionary(building, "visual", owner)
		and _validate_optional_string_dictionary(building, "audio", owner)
		and _validate_optional_dictionary(building, "special", owner)
	):
		return false
	var special: Dictionary = building.get("special", {})
	return (
		_validate_optional_resource_name(special, "resource_type", owner)
		and _validate_optional_non_negative_integer(
			special, "amount_per_wave", owner
		)
		and _validate_optional_positive_number(special, "heal_rate", owner)
		and _validate_optional_positive_number(special, "heal_range", owner)
	)


func _validate_enemy_shape(enemy: Dictionary, owner: String) -> bool:
	if not (
		_validate_content_text_fields(enemy, owner)
		and _validate_optional_strings(enemy, ["era"], owner)
		and _validate_optional_positive_integer(enemy, "health", owner)
		and _validate_optional_positive_number(enemy, "speed", owner)
		and _validate_optional_non_negative_integer(enemy, "damage", owner)
		and _validate_optional_non_negative_integer(enemy, "armor", owner)
		and _validate_optional_bool(enemy, "is_boss", owner)
		and _validate_optional_resource_dictionary(enemy, "reward", owner)
		and _validate_optional_string_dictionary(enemy, "visual", owner)
		and _validate_optional_string_dictionary(enemy, "audio", owner)
		and _validate_optional_dictionary(enemy, "special", owner)
	):
		return false
	var special: Dictionary = enemy.get("special", {})
	return (
		_validate_optional_strings(special, ["aura"], owner)
		and _validate_optional_positive_numbers(
			special,
			[
				"aura_range",
				"aura_value",
				"blocker_damage_multiplier",
				"enrage_speed_multiplier",
				"enrage_damage_multiplier",
				"attack_interval"
			],
			owner
		)
		and _validate_optional_non_negative_integer(
			special, "enrage_armor_bonus", owner
		)
		and _validate_optional_ratio(special, "enrage_threshold", owner)
	)


func _validate_wave_shape(wave: Dictionary, owner: String) -> bool:
	if not _is_positive_integer(wave.get("wave_number")):
		_record_error("%s wave_number must be a positive integer" % owner)
		return false
	if not (
		_validate_optional_strings(wave, ["name"], owner)
		and _validate_optional_bool(wave, "is_boss", owner)
		and _validate_optional_integer_range(
			wave, "reward_choices_count", 0, 3, owner
		)
		and _validate_optional_resource_dictionary(
			wave, "reward_resources", owner
		)
	):
		return false
	var raw_groups = wave.get("enemies", [])
	if not raw_groups is Array:
		_record_error("%s enemies must be an array" % owner)
		return false
	for group_index in range(raw_groups.size()):
		var raw_group = raw_groups[group_index]
		if not raw_group is Dictionary:
			_record_error("%s enemy group %d must be an object" % [owner, group_index])
			return false
		if not _has_non_empty_string(raw_group, "enemy_id", owner):
			return false
		if not _is_positive_integer(raw_group.get("count", 1)):
			_record_error("%s enemy count must be a positive integer" % owner)
			return false
		if not _is_non_negative_number(raw_group.get("spawn_delay", 1.0)):
			_record_error("%s spawn_delay must be non-negative" % owner)
			return false
	return true


func _validate_choice_shape(choice: Dictionary, owner: String) -> bool:
	if not (
		_validate_content_text_fields(choice, owner)
		and _validate_optional_strings(choice, ["type"], owner)
		and _has_non_empty_string(choice, "category", owner)
	):
		return false
	var raw_effects = choice.get("effects", [])
	if not raw_effects is Array:
		_record_error("%s effects must be an array" % owner)
		return false
	for raw_effect in raw_effects:
		if not raw_effect is Dictionary:
			_record_error("%s effect must be an object" % owner)
			return false
	return (
		_validate_optional_string_array(choice, "civilizations", owner)
		and _validate_optional_string_array(choice, "requires_buildings", owner)
		and _validate_optional_bool(choice, "enabled", owner)
		and _validate_optional_bool(choice, "one_time", owner)
		and _validate_optional_non_negative_integer(choice, "min_wave", owner)
	)


func _validate_civilization_shape(civilization: Dictionary, owner: String) -> bool:
	var raw_ability = civilization.get("ability", {})
	if not raw_ability is Dictionary:
		_record_error("%s ability must be an object" % owner)
		return false
	var raw_effects = raw_ability.get("effects", [])
	if not raw_effects is Array:
		_record_error("%s ability effects must be an array" % owner)
		return false
	for raw_effect in raw_effects:
		if not raw_effect is Dictionary:
			_record_error("%s ability effect must be an object" % owner)
			return false
	return (
		_validate_content_text_fields(civilization, owner)
		and _validate_optional_string_array(civilization, "starting_buildings", owner)
		and _validate_optional_resource_dictionary(
			civilization, "starting_resources", owner
		)
		and _validate_optional_string_dictionary(civilization, "visual", owner)
		and _validate_optional_string_array(civilization, "tags", owner)
		and _validate_optional_positive_integer(civilization, "core_health", owner)
		and _validate_content_text_fields(raw_ability, owner + " ability")
		and _validate_optional_non_negative_integer(
			raw_ability, "uses_per_wave", owner + " ability"
		)
	)


func _has_non_empty_string(data: Dictionary, field: String, owner: String) -> bool:
	var value = data.get(field)
	if not value is String or value.is_empty():
		_record_error("%s %s must be a non-empty string" % [owner, field])
		return false
	return true


func _validate_optional_dictionary(
	data: Dictionary, field: String, owner: String
) -> bool:
	if data.has(field) and not data[field] is Dictionary:
		_record_error("%s %s must be an object" % [owner, field])
		return false
	return true


func _validate_optional_resource_dictionary(
	data: Dictionary, field: String, owner: String
) -> bool:
	if not _validate_optional_dictionary(data, field, owner):
		return false
	if not data.has(field):
		return true
	for resource_type in data[field]:
		if resource_type not in RESOURCE_TYPES:
			_record_error(
				"%s %s has unknown resource %s" % [owner, field, resource_type]
			)
			return false
		if not _is_non_negative_integer(data[field][resource_type]):
			_record_error(
				"%s %s values must be non-negative integers" % [owner, field]
			)
			return false
	return true


func _validate_optional_string_dictionary(
	data: Dictionary, field: String, owner: String
) -> bool:
	if not _validate_optional_dictionary(data, field, owner):
		return false
	if not data.has(field):
		return true
	for value in data[field].values():
		if not value is String:
			_record_error("%s %s values must be strings" % [owner, field])
			return false
	return true


func _validate_optional_string_array(
	data: Dictionary, field: String, owner: String
) -> bool:
	if not data.has(field):
		return true
	if not data[field] is Array:
		_record_error("%s %s must be an array" % [owner, field])
		return false
	for value in data[field]:
		if not value is String:
			_record_error("%s %s entries must be strings" % [owner, field])
			return false
	return true


func _validate_optional_strings(
	data: Dictionary, fields: Array[String], owner: String
) -> bool:
	for field in fields:
		if data.has(field) and not data[field] is String:
			_record_error("%s %s must be a string" % [owner, field])
			return false
	return true


func _validate_content_text_fields(data: Dictionary, owner: String) -> bool:
	return _validate_optional_strings(
		data,
		[
			"name",
			"description",
			"name_key",
			"description_key",
			"fallback_name",
			"fallback_description"
		],
		owner
	)


func _validate_optional_bool(data: Dictionary, field: String, owner: String) -> bool:
	if data.has(field) and not data[field] is bool:
		_record_error("%s %s must be boolean" % [owner, field])
		return false
	return true


func _validate_optional_positive_integer(
	data: Dictionary, field: String, owner: String
) -> bool:
	if data.has(field) and not _is_positive_integer(data[field]):
		_record_error("%s %s must be a positive integer" % [owner, field])
		return false
	return true


func _validate_optional_non_negative_integer(
	data: Dictionary, field: String, owner: String
) -> bool:
	if data.has(field) and not _is_non_negative_integer(data[field]):
		_record_error("%s %s must be a non-negative integer" % [owner, field])
		return false
	return true


func _validate_optional_integer_range(
	data: Dictionary,
	field: String,
	minimum: int,
	maximum: int,
	owner: String
) -> bool:
	if not data.has(field):
		return true
	var value = data[field]
	if (
		not _is_integer_number(value)
		or int(value) < minimum
		or int(value) > maximum
	):
		_record_error(
			"%s %s must be an integer within [%d, %d]"
			% [owner, field, minimum, maximum]
		)
		return false
	return true


func _validate_optional_positive_number(
	data: Dictionary, field: String, owner: String
) -> bool:
	if data.has(field) and not _is_positive_number(data[field]):
		_record_error("%s %s must be positive" % [owner, field])
		return false
	return true


func _validate_optional_positive_numbers(
	data: Dictionary, fields: Array[String], owner: String
) -> bool:
	for field in fields:
		if not _validate_optional_positive_number(data, field, owner):
			return false
	return true


func _validate_optional_non_negative_number(
	data: Dictionary, field: String, owner: String
) -> bool:
	if data.has(field) and not _is_non_negative_number(data[field]):
		_record_error("%s %s must be non-negative" % [owner, field])
		return false
	return true


func _validate_optional_ratio(data: Dictionary, field: String, owner: String) -> bool:
	if not data.has(field):
		return true
	if (
		not _is_number(data[field])
		or float(data[field]) <= 0.0
		or float(data[field]) > 1.0
	):
		_record_error("%s %s must be within (0, 1]" % [owner, field])
		return false
	return true


func _validate_optional_resource_name(
	data: Dictionary, field: String, owner: String
) -> bool:
	if not data.has(field):
		return true
	if not data[field] is String or data[field] not in RESOURCE_TYPES:
		_record_error("%s %s must name a known resource" % [owner, field])
		return false
	return true
