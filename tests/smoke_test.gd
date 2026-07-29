extends Node

var failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect(ConfigSystem.validation_errors.is_empty(), "content validation should pass")
	_expect(ConfigSystem.get_civilizations().size() == 2, "two civilizations should load")
	_expect(
		ConfigSystem.get_enemy_config("AlphaBeast").get("is_boss", false),
		"wave 5 boss should be a real boss entity"
	)
	_expect(
		ConfigSystem.get_enemy_config("SiegeWarlord").get("is_boss", false),
		"wave 10 boss should be a real boss entity"
	)
	var additive_pack := ConfigSystem.load_config(
		"res://tests/fixtures/additive_content_pack.json"
	)
	ConfigSystem._merge_content_pack(additive_pack)
	ConfigSystem._rebuild_indexes()
	_expect(
		ConfigSystem.get_content_name(
			ConfigSystem.get_building_config("TestBeacon")
		) == "测试信标",
		"additive content pack should merge content and localization"
	)

	GameFlow.start_game_with_civilization("primitive", 424242)
	_expect(RunSession.run_seed == 424242, "explicit run seed should be retained")
	GameFlow.toggle_pause()
	_expect(get_tree().paused, "pause should stop the scene tree")
	GameFlow.toggle_pause()
	_expect(not get_tree().paused, "second pause action should resume the run")
	_expect(
		BuildingSystem.get_unlocked_buildings() == ["WoodWall", "WatchTower", "FoodGatherer"],
		"primitive civilization should own its starting building set"
	)
	var first_choices := _choice_ids(RogueChoiceSystem.generate_choices(3))

	GameFlow.reset_run()
	GameFlow.start_game_with_civilization("primitive", 424242)
	var repeated_choices := _choice_ids(RogueChoiceSystem.generate_choices(3))
	_expect(first_choices == repeated_choices, "same seed should reproduce reward choices")

	GridMapSystem.initialize_grid(30, 17)
	var intercept := Vector2i(6, 5)
	GridMapSystem.set_path_cells([intercept])
	GridMapSystem.set_intercept_cells([intercept])
	ResourceSystem.set_resource("wood", 999)
	var blocker := BuildingSystem.place_building("WoodWall", intercept)
	_expect(blocker != null, "intercept building should be placeable on intercept cell")
	if blocker != null:
		get_tree().root.add_child(blocker)
		var enemy := EnemySystem.spawn_enemy("Wolf")
		if enemy != null:
			get_tree().root.add_child(enemy)
			var test_path: Array[Vector2] = [
				GridMapSystem.grid_to_world(Vector2i(5, 5)),
				GridMapSystem.grid_to_world(intercept)
			]
			enemy.path_points = test_path
			enemy.position = enemy.path_points[0]
			enemy.current_path_index = 1
			var health_before: int = blocker.health
			enemy._process(1.0)
			_expect(blocker.health < health_before, "enemy should attack an intercept blocker")
			EnemySystem.remove_enemy(enemy)
		BuildingSystem.destroy_building(blocker)
	_expect(
		GridMapSystem.get_cell(intercept).get("type") == GridMapSystem.CellType.INTERCEPT,
		"destroyed blocker should restore intercept cell"
	)

	WaveSystem.start_specific_wave(1)
	GameFlow.reset_run()
	_expect(WaveSystem.current_wave == 0, "reset should clear current wave")
	_expect(not WaveSystem.is_wave_active, "reset should stop the wave")
	_expect(EnemySystem.active_enemies.is_empty(), "reset should clear enemies")
	_expect(BuildingSystem.active_buildings.is_empty(), "reset should clear buildings")
	_expect(not get_tree().paused, "reset should clear pause state")

	if failures.is_empty():
		print("WDG2_SMOKE_OK")
		get_tree().quit(0)
	else:
		for failure in failures:
			push_error("WDG2_SMOKE: " + failure)
		get_tree().quit(1)


func _choice_ids(choices: Array) -> Array[String]:
	var result: Array[String] = []
	for choice in choices:
		result.append(choice.get("id", ""))
	return result


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
