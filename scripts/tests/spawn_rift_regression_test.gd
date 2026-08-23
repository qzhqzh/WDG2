extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] " + message)


func _run() -> void:
	change_scene_to_file("res://scenes/main/main.tscn")
	await _settle()
	var main: Node = current_scene
	var scenario_system: Node = root.get_node("ScenarioSystem")
	var enemy_system: Node = root.get_node("EnemySystem")
	var wave_system: Node = root.get_node("WaveSystem")

	for scenario in scenario_system.get_scenarios():
		var scenario_id := str(scenario.get("id", ""))
		var configured_rift: Dictionary = scenario.get("spawn_rift", {})
		scenario_system.select_scenario(scenario_id)
		main.start_new_game()
		await _settle()
		var world: Node = get_first_node_in_group("game_world")
		var rift: Node2D = world.spawn_rift
		_check(rift != null and is_instance_valid(rift), "%s 创建可交互出怪裂隙" % scenario_id)
		if rift == null:
			continue
		var profile: Dictionary = rift.get_profile()
		_check(profile.get("id", "") == configured_rift.get("id", ""), "%s 读取正确裂隙档案" % scenario_id)
		_check(rift.sprite != null and rift.sprite.texture != null, "%s 裂隙素材成功加载" % scenario_id)
		_check(rift.position.x > 0.0 and rift.position.x < 220.0, "%s 出怪口位于地图左缘可见范围" % scenario_id)
		_check((rift.sprite.material != null) == bool(configured_rift.get("matte_key", false)), "%s 按配置应用背景处理" % scenario_id)

		rift.play_wave_charge()
		_check(rift.wave_active, "%s 开波时裂隙进入蓄能状态" % scenario_id)
		var enemy: Node2D = enemy_system.spawn_enemy("Wolf")
		if enemy != null:
			enemy.is_moving = false
			_check(enemy.modulate.a < 0.05 and enemy.scale.x < 0.7, "%s 敌人由透明缩放状态凝成" % scenario_id)
		wave_system.enemy_spawn_requested.emit("Wolf")
		_check(rift.spawned_count == 1 and rift.burst_level > 0.95, "%s 每次出怪触发入口脉冲并计数" % scenario_id)
		await create_timer(0.38, false).timeout
		if enemy != null and is_instance_valid(enemy):
			_check(enemy.modulate.a > 0.98 and absf(enemy.scale.x - 1.0) < 0.02, "%s 敌人凝成动画完整收束" % scenario_id)

		world.entity_dossier_panel.show_rift(rift)
		_check(world.entity_dossier_panel._title_label.text == configured_rift.get("name", ""), "%s 点击裂隙打开对应档案" % scenario_id)
		_check(world.entity_dossier_panel._kind_label.text == "时潮裂隙", "%s 裂隙档案类型清晰" % scenario_id)
		_check(world.entity_dossier_panel._stats_label.text.contains("本局已投放 1 个"), "%s 裂隙档案显示实时投放数据" % scenario_id)
		world.entity_dossier_panel.hide_archive()
		rift.settle()
		_check(not rift.wave_active, "%s 波后裂隙恢复低频呼吸" % scenario_id)

		enemy_system.clear_all_enemies()
		root.get_node("GameFlow").return_to_menu()
		await _settle()

	if failures.is_empty():
		print("[PASS] spawn rift regression test completed")
		quit(0)
	else:
		quit(1)


func _settle() -> void:
	for frame in range(8):
		await process_frame
	await create_timer(0.08, true).timeout
