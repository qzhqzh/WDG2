extends Node

var failures: Array[String] = []
var game_world_scene: PackedScene = preload("res://scenes/game/game_world.tscn")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	GameFlow.start_game_with_civilization("primitive", 101010)
	var world := game_world_scene.instantiate()
	add_child(world)
	await get_tree().process_frame
	_expect(
		not GridMapSystem.is_cell_buildable(Vector2i(4, 7)),
		"intermediate visible path cells should reject ground buildings"
	)

	var boss_states: Array[int] = []
	for expected_wave in range(1, 11):
		GameFlow.start_wave()
		_expect(WaveSystem.current_wave == expected_wave, "wave should advance exactly once")
		if expected_wave in [5, 10]:
			boss_states.append(GameFlow.current_state)
		for entry in WaveSystem.spawn_queue:
			entry["timer"] = 0.0
		WaveSystem._process(0.1)
		for enemy in EnemySystem.active_enemies.duplicate():
			if enemy != null and is_instance_valid(enemy):
				enemy.die()
		WaveSystem._process(0.1)

		if expected_wave < 10:
			_expect(
				GameFlow.current_state == GameFlow.GameState.WAVE_COMPLETE,
				"non-final wave should enter reward choice"
			)
			var choices := RogueChoiceSystem.generate_choices(3)
			_expect(not choices.is_empty(), "reward choice pool should not be empty")
			if not choices.is_empty():
				RogueChoiceSystem.apply_choice(choices[0])
			GameFlow.advance_to_preparing()
		else:
			_expect(
				GameFlow.current_state == GameFlow.GameState.VICTORY,
				"wave 10 should enter victory"
			)

	_expect(
		boss_states == [GameFlow.GameState.BOSS, GameFlow.GameState.BOSS],
		"waves 5 and 10 should use boss state"
	)
	_expect(RunSession.result.get("victory", false), "completed run should record victory")
	_expect(RunSession.result.get("wave", 0) == 10, "result should record final wave")
	_expect(
		RunSession.result.get("defeated_enemies", 0) > 0,
		"result should count defeated enemies"
	)

	GameFlow.return_to_menu()
	await get_tree().process_frame
	_expect(WaveSystem.current_wave == 0, "return to menu should reset wave")
	_expect(EnemySystem.active_enemies.is_empty(), "return to menu should clear enemies")
	_expect(BuildingSystem.active_buildings.is_empty(), "return to menu should clear buildings")

	GameFlow.start_game_with_civilization("industrial", 202020)
	_expect(
		BuildingSystem.get_unlocked_buildings() == ["BoilerWall", "BoltTurret", "Foundry"],
		"industrial restart should replace primitive unlocks"
	)
	_expect(ResourceSystem.get_resource("stone") == 65, "industrial resources should load")

	world.queue_free()
	await get_tree().process_frame
	if failures.is_empty():
		print("WDG2_FULL_RUN_OK")
		get_tree().quit(0)
	else:
		for failure in failures:
			push_error("WDG2_FULL_RUN: " + failure)
		get_tree().quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
