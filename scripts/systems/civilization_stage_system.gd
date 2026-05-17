extends Node
class_name CivilizationStageSystemClass

## CivilizationStageSystem autoload - tracks civilization progression through eras

signal stage_changed(new_stage: int, stage_name: String)

enum Stage {
	VILLAGE,
	TOWN,
	CITY,
	TERRITORY,
	NATION,
	PLANET
}

const STAGE_NAMES: Dictionary = {
	Stage.VILLAGE: "Village",
	Stage.TOWN: "Town",
	Stage.CITY: "City",
	Stage.TERRITORY: "Territory",
	Stage.NATION: "Nation",
	Stage.PLANET: "Planet"
}

const STAGE_THRESHOLDS: Dictionary = {
	Stage.TOWN: 5,
	Stage.CITY: 10,
	Stage.TERRITORY: 15,
	Stage.NATION: 20,
	Stage.PLANET: 25
}

var current_stage: Stage = Stage.VILLAGE
var stage_bonuses_applied: Array = []


func _ready() -> void:
	pass


func check_stage_upgrade(wave_num: int) -> bool:
	var new_stage := _get_stage_for_wave(wave_num)
	if new_stage != current_stage:
		var old_stage := current_stage
		current_stage = new_stage
		_apply_stage_bonuses(new_stage)
		stage_changed.emit(new_stage, get_stage_name(new_stage))
		return true
	return false


func get_current_stage() -> Stage:
	return current_stage


func get_current_stage_name() -> String:
	return STAGE_NAMES.get(current_stage, "Unknown")


func get_stage_name(stage: Stage) -> String:
	return STAGE_NAMES.get(stage, "Unknown")


func get_stage_progress() -> float:
	## Returns progress within current stage (0.0 to 1.0)
	var current_threshold: int = STAGE_THRESHOLDS.get(current_stage, 0)
	var next_stage: Stage = _get_next_stage()
	var next_threshold: int = STAGE_THRESHOLDS.get(next_stage, 30)

	if next_threshold <= current_threshold:
		return 1.0

	var current_wave: int = GameFlow.current_wave
	var progress: float = float(current_wave - current_threshold) / float(next_threshold - current_threshold)
	return clampf(progress, 0.0, 1.0)


func reset() -> void:
	current_stage = Stage.VILLAGE
	stage_bonuses_applied.clear()


func _get_stage_for_wave(wave_num: int) -> Stage:
	if wave_num >= 25:
		return Stage.PLANET
	elif wave_num >= 20:
		return Stage.NATION
	elif wave_num >= 15:
		return Stage.TERRITORY
	elif wave_num >= 10:
		return Stage.CITY
	elif wave_num >= 5:
		return Stage.TOWN
	else:
		return Stage.VILLAGE


func _get_next_stage() -> Stage:
	match current_stage:
		Stage.VILLAGE:
			return Stage.TOWN
		Stage.TOWN:
			return Stage.CITY
		Stage.CITY:
			return Stage.TERRITORY
		Stage.TERRITORY:
			return Stage.NATION
		Stage.NATION:
			return Stage.PLANET
		_:
			return Stage.PLANET


func _apply_stage_bonuses(stage: Stage) -> void:
	if stage in stage_bonuses_applied:
		return
	stage_bonuses_applied.append(stage)

	match stage:
		Stage.TOWN:
			# Unlock additional buildings
			ResourceSystem.add_resource("gold", 50)
			ResourceSystem.add_resource("wood", 30)
		Stage.CITY:
			ResourceSystem.add_resource("gold", 100)
			ResourceSystem.add_resource("stone", 50)
		Stage.TERRITORY:
			ResourceSystem.add_resource("gold", 150)
			ResourceSystem.add_resource("food", 100)
		Stage.NATION:
			ResourceSystem.add_resource("gold", 200)
		Stage.PLANET:
			ResourceSystem.add_resource("gold", 300)
