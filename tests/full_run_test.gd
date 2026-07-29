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
	WaveSystem.current_wave = 4
	world.hud._update_threat_display()
	_expect(
		"机制" in world.hud.threat_label.text and "狂暴" in world.hud.threat_label.text,
		"boss preview should explain its mechanic before the wave"
	)
	WaveSystem.current_wave = 0
	var boss := EnemySystem.spawn_enemy("AlphaBeast")
	_expect(boss != null, "boss feedback regression test should spawn the wave 5 boss")
	if boss != null:
		var speed_before: float = boss.speed
		boss.take_damage(int(boss.max_health * 0.45))
		_expect(boss.phase_triggered, "boss should enter phase two below its threshold")
		_expect(boss.speed > speed_before, "boss phase two should apply its speed mechanic")
		_expect(
			boss.phase_label != null and "狂暴" in boss.phase_label.text,
			"boss phase change should have a persistent text label"
		)
		EnemySystem.remove_enemy(boss)

	GameFlow.start_wave()
	for entry in WaveSystem.spawn_queue:
		entry["timer"] = 0.0
	WaveSystem._process(0.1)
	world.core.take_damage(world.core.current_health)
	_expect(
		GameFlow.current_state == GameFlow.GameState.GAME_OVER,
		"core destruction should immediately enter failure"
	)
	for frame in range(3):
		WaveSystem._process(0.1)
		await get_tree().process_frame
	_expect(not WaveSystem.is_wave_active, "failure should abort the active wave")
	_expect(EnemySystem.active_enemies.is_empty(), "failure should clear surviving enemies")
	_expect(
		GameFlow.current_state == GameFlow.GameState.GAME_OVER,
		"wave cleanup must not overwrite failure with rewards or victory"
	)
	_expect(
		not RunSession.result.get("victory", true),
		"failure result should remain recorded after cleanup frames"
	)
	world.queue_free()
	await get_tree().process_frame
	GameFlow.start_game_with_civilization("primitive", 101010)
	_expect(RunSession.is_active, "a failed run should allow a clean restart")
	_expect(WaveSystem.current_wave == 0, "restart after failure should reset wave progress")
	world = game_world_scene.instantiate()
	add_child(world)
	await get_tree().process_frame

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
