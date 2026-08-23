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
	var scenario_system: Node = root.get_node("ScenarioSystem")
	var config_system: Node = root.get_node("ConfigSystem")
	var building_system: Node = root.get_node("BuildingSystem")
	var resource_system: Node = root.get_node("ResourceSystem")
	var scenarios: Array = scenario_system.get_scenarios()
	_check(scenarios.size() == 3, "开发探索只启用三个可玩纵向切片")
	_check(scenario_system.current_scenario_id == "dragonbone_dream", "默认从零号异常进入")
	var all_roster_ids: Dictionary = {}

	for scenario in scenarios:
		_check(ResourceLoader.exists(scenario.get("environment_texture", "")), "%s 环境母图存在" % scenario.get("title", "时层"))
		_check(ResourceLoader.exists(scenario.get("portrait", "")), "%s 见证人立绘存在" % scenario.get("title", "时层"))
		_check(ResourceLoader.exists(scenario.get("core_texture", "")), "%s 纪元锚素材存在" % scenario.get("title", "时层"))
		_check(scenario.get("characters", []).size() >= 1, "%s 具备卷内人物" % scenario.get("title", "时层"))
		var roster: Array = scenario.get("building_roster", [])
		_check(roster.size() == 4, "%s 配置四种专属工造" % scenario.get("title", "时层"))
		for building_id in roster:
			var config: Dictionary = config_system.get_building_config(str(building_id))
			_check(not config.is_empty(), "%s 的工造 %s 存在" % [scenario.get("title", "时层"), building_id])
			_check(config.get("scenario_id", "") == scenario.get("id", ""), "%s 的工造不跨时代复用" % scenario.get("title", "时层"))
			var visual: Dictionary = config.get("visual", {})
			_check(ResourceLoader.exists(str(visual.get("texture", ""))), "%s 的工造 %s 素材存在" % [scenario.get("title", "时层"), building_id])
			_check(not all_roster_ids.has(building_id), "工造 %s 只属于一个时代" % building_id)
			all_roster_ids[building_id] = true
		_check(scenario.get("enemy_profiles", {}).size() == 8, "%s 的时潮单位都具有叙事身份" % scenario.get("title", "时层"))
		_check(not scenario.get("playtest_rule", {}).get("name", "").is_empty(), "%s 具备独立玩法变奏" % scenario.get("title", "时层"))
	_check(all_roster_ids.size() == 12, "三个时代的十二种工造 ID 完全独立")

	change_scene_to_file("res://scenes/main/main.tscn")
	await process_frame
	await process_frame
	var main: Node = current_scene
	_check(main.scenario_card_buttons.size() == 3, "主菜单选择器显示三张时层卡")

	var path_signatures := PackedStringArray()
	for scenario in scenarios:
		var scenario_id := str(scenario.get("id", ""))
		_check(scenario_system.select_scenario(scenario_id), "可选择 %s" % scenario.get("title", "时层"))
		main.start_new_game()
		await process_frame
		await process_frame
		var world: Node = get_first_node_in_group("game_world")
		_check(world != null, "%s 可进入战场" % scenario.get("title", "时层"))
		if world == null:
			continue
		_check(world.scenario.get("id", "") == scenario_id, "%s 战场读取正确场景数据" % scenario.get("title", "时层"))
		_check(world.environment_texture.resource_path == scenario.get("environment_texture", ""), "%s 使用专属环境母图" % scenario.get("title", "时层"))
		_check(world.core.get_node("Sprite").texture.resource_path == scenario.get("core_texture", ""), "%s 使用专属纪元锚" % scenario.get("title", "时层"))
		_check(world.hud.scene_title_label.text == scenario.get("title", ""), "%s HUD 显示卷名" % scenario.get("title", "时层"))
		_check(world.hud.scene_meta_label.text.contains(scenario.get("playtest_rule", {}).get("name", "")), "%s HUD 显示本卷变奏" % scenario.get("title", "时层"))
		var roster: Array = scenario.get("building_roster", [])
		_check(building_system.get_unlocked_buildings() == roster, "%s 只解锁本时代工造" % scenario.get("title", "时层"))
		_check(world.build_menu.building_buttons.size() == roster.size(), "%s 工造谱显示完整专属建筑表" % scenario.get("title", "时层"))
		var attack_building_id := str(roster[1])
		var attack_building_config: Dictionary = config_system.get_building_config(attack_building_id)
		_check(world.build_menu.get_building_display_name(attack_building_id) == attack_building_config.get("name", ""), "%s 工造名称与故事一致" % scenario.get("title", "时层"))
		var starting_bonuses: Dictionary = scenario.get("playtest_rule", {}).get("starting_resources", {})
		for resource_type in starting_bonuses.keys():
			var expected_amount := int(resource_system.starting_resources.get(resource_type, 0)) + int(starting_bonuses[resource_type])
			_check(resource_system.get_resource(resource_type) == expected_amount, "%s 开局资源变奏已生效" % scenario.get("title", "时层"))
		path_signatures.append("%.1f/%.1f" % [world.default_path_points[24].x, world.default_path_points[24].y])

		var dossier: Node = world.entity_dossier_panel
		dossier.show_archive("character", str(scenario.get("guide_character_id", "")))
		_check(dossier.visible and paused, "%s 卷内档案可随时打开并暂停战斗" % scenario.get("title", "时层"))
		_check(dossier._title_label.text == scenario.get("characters", [])[0].get("name", ""), "%s 人物介绍可读" % scenario.get("title", "时层"))
		var backdrop_click := InputEventMouseButton.new()
		backdrop_click.button_index = MOUSE_BUTTON_LEFT
		backdrop_click.pressed = true
		dossier.get_node("Backdrop").gui_input.emit(backdrop_click)
		_check(not dossier.visible and not paused, "点击档案外空白区域会自动合卷并恢复战斗")

		var grid_pos := Vector2i(6, 12)
		if not building_system.is_valid_placement_cell(attack_building_id, grid_pos):
			grid_pos = Vector2i(12, 12)
		var building: Node2D = building_system.place_building(attack_building_id, grid_pos)
		_check(building != null, "%s 可建造并检查工造" % scenario.get("title", "时层"))
		if building != null:
			world.building_container.add_child(building)
			var building_bonuses: Dictionary = scenario.get("playtest_rule", {}).get("building_bonuses", {})
			if building_bonuses.has("health"):
				_check(building.max_health == int(attack_building_config.get("health", 0)) + int(building_bonuses["health"]), "%s 工造耐久变奏已生效" % scenario.get("title", "时层"))
			if building_bonuses.has("attack_speed"):
				_check(is_equal_approx(building.attack_speed, float(attack_building_config.get("attack_speed", 0.0)) + float(building_bonuses["attack_speed"])), "%s 工造射速变奏已生效" % scenario.get("title", "时层"))
			dossier.show_building(building)
			_check(dossier._title_label.text == attack_building_config.get("name", ""), "%s 建筑点击显示时代资料" % scenario.get("title", "时层"))
			_check(dossier._stats_label.text.contains("伤害"), "建筑资料包含实时战斗数据")
			dossier.hide_archive()

		root.get_node("GameFlow").return_to_menu()
		await process_frame
		await process_frame

	var unique_paths: Dictionary = {}
	for signature in path_signatures:
		unique_paths[signature] = true
	_check(unique_paths.size() == 3, "三个时层使用不同战术路径")

	if failures.is_empty():
		print("[PASS] scenario slice regression test completed")
		quit(0)
	else:
		quit(1)
