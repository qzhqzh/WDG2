extends Node

const MAX_FRAMES_PER_WAVE := 1800

@export var civilization_id: String = "primitive"

var failures: Array[String] = []
var world: Node2D
var tower_cells: Array[Vector2i] = [
	Vector2i(4, 7), Vector2i(7, 4), Vector2i(9, 7), Vector2i(11, 6),
	Vector2i(14, 7), Vector2i(16, 6), Vector2i(19, 4), Vector2i(21, 7),
	Vector2i(23, 6), Vector2i(26, 7), Vector2i(27, 6), Vector2i(15, 9)
]
var intercept_cells: Array[Vector2i] = [
	Vector2i(6, 5), Vector2i(12, 8), Vector2i(18, 5), Vector2i(24, 8)
]


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = 30.0
	GameFlow.start_game_with_civilization(civilization_id, 7654321)
	world = preload("res://scenes/game/game_world.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame

	_build_if_possible(_economy_id(), Vector2i(3, 4))
	_prepare_defenses()

	for expected_wave in range(1, 11):
		_prepare_defenses()
		GameFlow.start_wave()
		var ability: Dictionary = RunSession.get_civilization().get("ability", {})
		if RunSession.consume_ability():
			EffectSystem.apply_effects(ability.get("effects", []))

		var frames := 0
		while GameFlow.current_state in [
			GameFlow.GameState.WAVE_ACTIVE, GameFlow.GameState.BOSS
		] and frames < MAX_FRAMES_PER_WAVE:
			frames += 1
			await get_tree().process_frame

		_expect(frames < MAX_FRAMES_PER_WAVE, "wave %d should resolve" % expected_wave)
		if GameFlow.current_state == GameFlow.GameState.GAME_OVER:
			failures.append("baseline strategy lost on wave %d" % expected_wave)
			break
		if expected_wave < 10:
			_expect(
				GameFlow.current_state == GameFlow.GameState.WAVE_COMPLETE,
				"wave %d should reach reward choice" % expected_wave
			)
			var choices := RogueChoiceSystem.generate_choices(3)
			if not choices.is_empty():
				RogueChoiceSystem.apply_choice(_pick_choice(choices))
			GameFlow.advance_to_preparing()

	_expect(
		GameFlow.current_state == GameFlow.GameState.VICTORY,
		"baseline %s build should complete ten waves" % civilization_id
	)
	var core_nodes := get_tree().get_nodes_in_group("civilization_core")
	if not core_nodes.is_empty():
		print("WDG2_BALANCE_CORE_HEALTH_%s=%d" % [
			civilization_id, core_nodes[0].current_health
		])

	Engine.time_scale = 1.0
	GameFlow.return_to_menu()
	world.queue_free()
	await get_tree().process_frame
	if failures.is_empty():
		print("WDG2_BALANCE_OK_" + civilization_id)
		get_tree().quit(0)
	else:
		for failure in failures:
			push_error("WDG2_BALANCE: " + failure)
		get_tree().quit(1)


func _prepare_defenses() -> void:
	var desired_towers: int = mini(2 + WaveSystem.current_wave, tower_cells.size())
	var tower_id := _tower_id()
	var tower_count := _count_buildings(tower_id)
	for grid_pos in tower_cells:
		if tower_count >= desired_towers:
			break
		if not ResourceSystem.can_afford(
			ConfigSystem.get_building_config(tower_id).get("cost", {})
		):
			break
		if GridMapSystem.is_cell_buildable(grid_pos):
			_build_if_possible(tower_id, grid_pos)
			tower_count += 1
	var desired_blockers: int = mini(1 + WaveSystem.current_wave / 2, intercept_cells.size())
	var blocker_id := _blocker_id()
	var blocker_count := _count_buildings(blocker_id)
	for grid_pos in intercept_cells:
		if blocker_count >= desired_blockers:
			break
		if BuildingSystem.get_building_at_grid(grid_pos) == null:
			var before := BuildingSystem.active_buildings.size()
			_build_if_possible(blocker_id, grid_pos)
			if BuildingSystem.active_buildings.size() > before:
				blocker_count += 1


func _build_if_possible(building_id: String, grid_pos: Vector2i) -> void:
	var building := BuildingSystem.place_building(building_id, grid_pos)
	if building != null:
		world.building_container.add_child(building)


func _count_buildings(building_id: String) -> int:
	var count := 0
	for building in BuildingSystem.active_buildings:
		if building != null and is_instance_valid(building) and building.building_id == building_id:
			count += 1
	return count


func _tower_id() -> String:
	return "BoltTurret" if civilization_id == "industrial" else "WatchTower"


func _blocker_id() -> String:
	return "BoilerWall" if civilization_id == "industrial" else "WoodWall"


func _economy_id() -> String:
	return "Foundry" if civilization_id == "industrial" else "FoodGatherer"


func _pick_choice(choices: Array) -> Dictionary:
	var priorities: Array[String] = [
		"building_damage_up_2", "building_damage_up_1", "tech_double_shot",
		"building_speed_up_1", "resource_wood_gen", "building_range_up_1",
		"multi_resource_bonus", "wood_bonus_large", "wood_bonus_small"
	]
	for choice_id in priorities:
		for choice in choices:
			if choice.get("id", "") == choice_id:
				return choice
	return choices[0]


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
