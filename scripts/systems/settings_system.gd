extends Node
class_name SettingsSystemClass

signal settings_changed()

const SETTINGS_PATH := "user://settings.json"
const SETTINGS_TEMP_PATH := "user://settings.json.tmp"

var reduced_motion: bool = true
var settings_path: String = SETTINGS_PATH
var settings_temp_path: String = SETTINGS_TEMP_PATH


func _ready() -> void:
	_load_settings()


func set_reduced_motion(enabled: bool) -> void:
	if reduced_motion == enabled:
		return
	reduced_motion = enabled
	_save_settings()
	settings_changed.emit()


func _load_settings() -> void:
	if not FileAccess.file_exists(settings_path):
		return
	var file := FileAccess.open(settings_path, FileAccess.READ)
	if file == null:
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return
	var stored_value = json.data.get("reduced_motion", true)
	reduced_motion = stored_value if stored_value is bool else true


func _save_settings() -> void:
	var file := FileAccess.open(settings_temp_path, FileAccess.WRITE)
	if file == null:
		push_warning("SettingsSystem: Could not save user settings")
		return
	file.store_string(JSON.stringify({"reduced_motion": reduced_motion}, "\t"))
	file.flush()
	file.close()
	var error := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(settings_temp_path),
		ProjectSettings.globalize_path(settings_path)
	)
	if error != OK:
		push_warning("SettingsSystem: Could not replace user settings")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_temp_path))
