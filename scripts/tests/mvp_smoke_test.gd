extends SceneTree

var failures: Array[String] = []
enum State { MENU, PREPARING, WAVE_ACTIVE, WAVE_COMPLETE, BOSS, GAME_OVER, VICTORY }


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] " + message)


func _run() -> void:
	var game_flow: Node = root.get_node("GameFlow")
	var wave_system: Node = root.get_node("WaveSystem")
	var building_system: Node = root.get_node("BuildingSystem")
	var config_system: Node = root.get_node("ConfigSystem")
	var resource_system: Node = root.get_node("ResourceSystem")
	var rogue_system: Node = root.get_node("RogueChoiceSystem")
	change_scene_to_file("res://scenes/main/main.tscn")
	await process_frame
	await process_frame
	current_scene.start_new_game()
	await process_frame
	await process_frame

	var world: Node = get_first_node_in_group("game_world")
	_check(world != null, "主游戏场景可以启动")
	if world == null:
		quit(1)
		return

	_check(game_flow.current_state == State.PREPARING, "开局进入整备阶段")
	_check(world.default_path_points.size() > 40, "道路使用平滑曲线路径")
	_check(world.get_node_or_null("RammedEarthRoad") != null, "夯土道路纹理层已创建")
	_check(root.get_node("GridMapSystem").core_cells.size() == 4, "文明核心占用 2×2 格")
	var roster: Array = root.get_node("ScenarioSystem").get_current_scenario().get("building_roster", [])
	var tower_id := str(roster[1])
	var tower_config: Dictionary = config_system.get_building_config(tower_id)
	var resources_before: Dictionary = resource_system.get_all_resources()
	var tower: Node2D = building_system.place_building(tower_id, Vector2i(7, 4))
	_check(tower != null, "可以在路径外建造本时代远程工造")
	if tower != null:
		world.building_container.add_child(tower)
	for resource_type in tower_config.get("cost", {}).keys():
		var expected := int(resources_before.get(resource_type, 0)) - int(tower_config["cost"][resource_type])
		_check(resource_system.get_resource(resource_type) == expected, "建造正确扣除%s" % resource_type)

	Engine.time_scale = 20.0
	world.start_next_wave()
	_check(game_flow.current_state == State.WAVE_ACTIVE, "第一波可以开始")
	await create_timer(0.12).timeout
	if not root.get_node("EnemySystem").active_enemies.is_empty():
		var sample_enemy: Node2D = root.get_node("EnemySystem").active_enemies[0]
		var sample_sprite: Sprite2D = sample_enemy.get_node("Sprite")
		_check(sample_sprite.hframes == 4, "敌人使用四帧行走序列")
		_check(sample_sprite.vframes == 4, "敌人使用南东南西四向行走序列")
	var safety := 0
	while game_flow.current_state != State.WAVE_COMPLETE and safety < 500:
		await create_timer(0.05).timeout
		safety += 1
	_check(game_flow.current_state == State.WAVE_COMPLETE, "第一波可自然完成")
	_check(resource_system.get_resource("gold") >= 105, "击杀与波次金奖励到账")
	_check(resource_system.get_resource("wood") >= 40, "波次木奖励到账")

	var choice_panel: Control = world.rogue_choice_panel
	_check(choice_panel.current_choices.size() == 3, "波后生成三个抉择")
	choice_panel.choice_button_1.pressed.emit()
	await process_frame
	_check(game_flow.current_state == State.PREPARING, "点击强化卡后返回整备")

	wave_system.current_wave = wave_system.max_waves
	game_flow.advance_to_preparing()
	await process_frame
	_check(game_flow.current_state == State.VICTORY, "最终波后进入胜利结算")
	_check(world.result_overlay.visible, "胜利结算界面可见")

	game_flow.change_state(State.PREPARING)
	world.core.take_damage(world.core.max_health + 999)
	await process_frame
	_check(game_flow.current_state == State.GAME_OVER, "核心归零进入失败结算")
	_check(world.result_overlay.visible, "失败结算界面可见")

	Engine.time_scale = 1.0
	if failures.is_empty():
		print("[PASS] MVP smoke test completed")
		quit(0)
	else:
		print("[FAIL] MVP smoke test failures: ", failures)
		quit(1)
