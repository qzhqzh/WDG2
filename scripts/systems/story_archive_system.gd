extends Node
class_name StoryArchiveSystemClass

signal archive_updated(entry_id: String)

const DATA_PATH := "res://data/story_archive.json"
const CIVILIZATION_DATA_PATH := "res://data/civilization_tree.json"
const SAVE_PATH := "user://story_progress.cfg"

var entries: Array = []
var periods: Array = []
var civilizations: Dictionary = {}
var unlocked_ids: Dictionary = {}


func _ready() -> void:
	_load_entries()
	_load_progress()
	_unlock_defaults()
	if not WaveSystem.wave_completed.is_connected(_on_wave_completed):
		WaveSystem.wave_completed.connect(_on_wave_completed)


func _load_entries() -> void:
	entries = ConfigSystem.load_config(DATA_PATH).get("entries", []).duplicate(true)
	periods = ConfigSystem.load_config(CIVILIZATION_DATA_PATH).get("periods", []).duplicate(true)
	civilizations.clear()
	for period in periods:
		period["category"] = "period"
		entries.append(period)
		var period_id: String = period.get("id", "")
		for civilization in period.get("civilizations", []):
			civilization["category"] = "civilization"
			civilization["period_id"] = period_id
			civilization["era"] = period.get("era", "年代未知")
			civilization["evidence_tags"] = period.get("evidence_tags", [])
			civilizations[civilization.get("id", "")] = civilization
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order", 0)) < int(b.get("order", 0)))


func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	for entry_id in config.get_value("archive", "unlocked_ids", []):
		unlocked_ids[str(entry_id)] = true


func _unlock_defaults() -> void:
	for entry in entries:
		if entry.get("default_unlocked", false):
			unlocked_ids[entry.get("id", "")] = true


func _on_wave_completed(wave_num: int) -> void:
	unlock_for_wave(wave_num)


func unlock_for_wave(wave_num: int) -> void:
	for entry in entries:
		var unlock_wave := int(entry.get("unlock_wave", 0))
		if unlock_wave > 0 and unlock_wave <= wave_num:
			unlock_entry(entry.get("id", ""))


func unlock_entry(entry_id: String) -> bool:
	if civilizations.has(entry_id):
		entry_id = civilizations[entry_id].get("period_id", entry_id)
	if entry_id.is_empty() or unlocked_ids.has(entry_id):
		return false
	unlocked_ids[entry_id] = true
	_save_progress()
	archive_updated.emit(entry_id)
	return true


func is_unlocked(entry_id: String) -> bool:
	if civilizations.has(entry_id):
		return unlocked_ids.has(civilizations[entry_id].get("period_id", ""))
	return unlocked_ids.has(entry_id)


func get_entry(entry_id: String) -> Dictionary:
	if civilizations.has(entry_id):
		return civilizations[entry_id]
	for entry in entries:
		if entry.get("id", "") == entry_id:
			return entry
	return {}


func get_period(period_id: String) -> Dictionary:
	for period in periods:
		if period.get("id", "") == period_id:
			return period
	return {}


func get_civilizations_for_period(period_id: String) -> Array:
	var period := get_period(period_id)
	return period.get("civilizations", []) if not period.is_empty() else []


func get_display_entries() -> Array:
	var result: Array = []
	for entry in entries:
		var entry_id: String = entry.get("id", "")
		if is_unlocked(entry_id) or entry.get("visible_when_locked", true):
			result.append(entry)
	return result


func get_unlocked_count() -> int:
	var count := 0
	for entry in entries:
		if is_unlocked(entry.get("id", "")):
			count += 1
	return count


func get_period_count() -> int:
	return periods.size()


func get_unlocked_period_count() -> int:
	var count := 0
	for period in periods:
		if is_unlocked(period.get("id", "")):
			count += 1
	return count


func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("archive", "unlocked_ids", unlocked_ids.keys())
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_warning("Story archive progress could not be saved: %s" % error)
