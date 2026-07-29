extends Node
class_name RunSessionSystem

## Owns data that belongs to one run and its deterministic random stream.

signal run_started(seed_value: int, civilization_id: String)
signal run_finished(victory: bool)

var run_seed: int = 0
var civilization_id: String = ""
var result: Dictionary = {}
var rng := RandomNumberGenerator.new()
var is_active: bool = false
var ability_uses: int = 0
var defeated_enemies: int = 0


func start(civ_id: String, seed_value: int = 0) -> void:
	reset()
	civilization_id = civ_id
	run_seed = seed_value if seed_value != 0 else _make_seed()
	rng.seed = run_seed
	is_active = true
	var civilization := get_civilization()
	ability_uses = civilization.get("ability", {}).get("uses_per_wave", 1)
	run_started.emit(run_seed, civilization_id)


func reset() -> void:
	run_seed = 0
	civilization_id = ""
	result.clear()
	is_active = false
	ability_uses = 0
	defeated_enemies = 0
	rng.seed = 0


func finish(victory: bool) -> void:
	if not is_active:
		return
	result = {
		"victory": victory,
		"seed": run_seed,
		"civilization_id": civilization_id,
		"wave": WaveSystem.current_wave,
		"defeated_enemies": defeated_enemies,
		"choices": RogueChoiceSystem.get_chosen_history().size()
	}
	is_active = false
	run_finished.emit(victory)


func get_civilization() -> Dictionary:
	return ConfigSystem.get_civilization_config(civilization_id)


func refill_wave_ability() -> void:
	ability_uses = get_civilization().get("ability", {}).get("uses_per_wave", 1)


func consume_ability() -> bool:
	if ability_uses <= 0:
		return false
	ability_uses -= 1
	return true


func randi_index(size: int) -> int:
	if size <= 0:
		return -1
	return rng.randi_range(0, size - 1)


func rollf() -> float:
	return rng.randf()


func _make_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_msec()
