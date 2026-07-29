extends Node
class_name WaveSystemClass

## WaveSystem autoload - manages wave progression, spawning schedules, and completion

signal wave_started(wave_num: int)
signal wave_completed(wave_num: int)
signal all_waves_completed()
signal enemy_spawn_requested(enemy_id: String)

var current_wave: int = 0
var max_waves: int = 10
var wave_data: Array = []
var is_wave_active: bool = false
var spawn_queue: Array = []  # Array of {enemy_id, delay_timer}
var spawn_timer: float = 0.0
var total_enemies_to_spawn: int = 0
var total_enemies_spawned: int = 0


func _ready() -> void:
	ConfigSystem.content_loaded.connect(_on_content_loaded)
	_load_wave_data()


func _process(delta: float) -> void:
	if not is_wave_active:
		return

	_process_spawn_queue(delta)
	_check_wave_completion()


func _load_wave_data() -> void:
	wave_data = ConfigSystem.get_waves()
	if not wave_data.is_empty():
		max_waves = wave_data.size()


func _on_content_loaded(_error_count: int) -> void:
	_load_wave_data()


func start_wave() -> void:
	current_wave += 1
	is_wave_active = true
	total_enemies_spawned = 0

	# Apply recurring per-wave resource generation bonuses
	RogueChoiceSystem.apply_per_wave_generation()

	# Apply resource building per-wave generation
	_apply_resource_building_generation()

	var config: Dictionary = get_wave_config(current_wave)
	_build_spawn_queue(config)

	wave_started.emit(current_wave)


func start_specific_wave(wave_num: int) -> void:
	current_wave = wave_num
	is_wave_active = true
	total_enemies_spawned = 0

	var config: Dictionary = get_wave_config(wave_num)
	_build_spawn_queue(config)

	wave_started.emit(current_wave)


func get_wave_config(wave_num: int) -> Dictionary:
	if wave_num < 1 or wave_num > wave_data.size():
		return {}
	return wave_data[wave_num - 1]


func get_current_wave_config() -> Dictionary:
	return get_wave_config(current_wave)


func get_reward_choices_count() -> int:
	var config := get_wave_config(current_wave)
	return config.get("reward_choices_count", 3)


func is_last_wave() -> bool:
	return current_wave >= max_waves


func _build_spawn_queue(config: Dictionary) -> void:
	spawn_queue.clear()
	total_enemies_to_spawn = 0
	var enemies: Array = config.get("enemies", [])

	for enemy_group in enemies:
		var enemy_id: String = enemy_group.get("enemy_id", "")
		var count: int = enemy_group.get("count", 1)
		var spawn_delay: float = enemy_group.get("spawn_delay", 1.0)

		for i in range(count):
			spawn_queue.append({
				"enemy_id": enemy_id,
				"delay": spawn_delay,
				"timer": spawn_delay * i
			})
			total_enemies_to_spawn += 1

	# Sort by timer so earliest spawns come first
	spawn_queue.sort_custom(func(a, b): return a["timer"] < b["timer"])

	# Convert timers to relative delays
	var accumulated: float = 0.0
	for i in range(spawn_queue.size()):
		var absolute_time: float = spawn_queue[i]["timer"]
		spawn_queue[i]["timer"] = absolute_time - accumulated
		accumulated = absolute_time

	spawn_timer = 0.0


func _process_spawn_queue(delta: float) -> void:
	if spawn_queue.is_empty():
		return

	spawn_timer += delta

	while not spawn_queue.is_empty() and spawn_timer >= spawn_queue[0]["timer"]:
		var spawn_entry: Dictionary = spawn_queue.pop_front()
		spawn_timer -= spawn_entry["timer"]
		_spawn_enemy(spawn_entry["enemy_id"])


func _spawn_enemy(enemy_id: String) -> void:
	total_enemies_spawned += 1
	EnemySystem.spawn_enemy(enemy_id)
	enemy_spawn_requested.emit(enemy_id)


func _check_wave_completion() -> void:
	if not is_wave_active:
		return
	if not spawn_queue.is_empty():
		return
	if total_enemies_spawned < total_enemies_to_spawn:
		return
	if not EnemySystem.are_all_enemies_dead():
		return

	# Wave complete
	is_wave_active = false
	wave_completed.emit(current_wave)

	if current_wave >= max_waves:
		all_waves_completed.emit()


func reset() -> void:
	current_wave = 0
	is_wave_active = false
	spawn_queue.clear()
	total_enemies_to_spawn = 0
	total_enemies_spawned = 0


func abort_wave() -> void:
	is_wave_active = false
	spawn_queue.clear()
	total_enemies_to_spawn = total_enemies_spawned


func _apply_resource_building_generation() -> void:
	for building in BuildingSystem.active_buildings:
		if building == null or not is_instance_valid(building):
			continue
		var building_id: String = building.get("building_id") if building.get("building_id") != null else ""
		var config: Dictionary = ConfigSystem.get_building_config(building_id)
		var special: Dictionary = config.get("special", {})
		var resource_type: String = special.get("resource_type", "")
		var amount: int = special.get("amount_per_wave", 0)
		if resource_type.is_empty() or amount <= 0:
			continue
		# Apply efficient_gathering tech: 50% bonus
		if RogueChoiceSystem.is_tech_unlocked("efficient_gathering"):
			amount = int(amount * 1.5)
		ResourceSystem.add_resource(resource_type, amount)
