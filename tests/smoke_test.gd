extends Node

var failures: Array[String] = []
var test_storage_root: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _run() -> void:
	_setup_test_storage()
	ConfigSystem.reload_configs()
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
	await _assert_external_pack_loading()

	await _assert_world_pauses()
	_assert_settings_persistence()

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

	_cleanup_test_storage()
	if failures.is_empty():
		print("WDG2_SMOKE_OK")
		get_tree().quit(0)
	else:
		for failure in failures:
			push_error("WDG2_SMOKE: " + failure)
		get_tree().quit(1)


func _assert_external_pack_loading() -> void:
	var pack_directory := ConfigSystem.external_json_packs_dir
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pack_directory))
	var additive_name := "__wdg2_test_additive.json"
	var malformed_name := "__wdg2_test_malformed.json"
	var boundary_name := "__wdg2_test_boundary.json"
	var wave_extension_name := "__wdg2_test_00_wave_extension.json"
	_copy_fixture(
		"res://tests/fixtures/additive_content_pack.json",
		pack_directory.path_join(additive_name)
	)
	_copy_fixture(
		"res://tests/fixtures/malformed_content_pack.json",
		pack_directory.path_join(malformed_name)
	)
	_copy_fixture(
		"res://tests/fixtures/boundary_content_pack.json",
		pack_directory.path_join(boundary_name)
	)
	_copy_fixture(
		"res://tests/fixtures/additive_wave_extension_pack.json",
		pack_directory.path_join(wave_extension_name)
	)
	ConfigSystem.reload_configs()
	_expect(
		ConfigSystem.get_building_config("TestBeacon").get("id", "") == "TestBeacon",
		"JSON packs in user://content_packs should be discovered"
	)
	_expect(
		WaveSystem.max_waves == 12
		and WaveSystem.get_wave_config(11).get("name", "") == "外部首领验证",
		"out-of-order waves from multiple packs should be sorted into runtime order"
	)
	WaveSystem.current_wave = 12
	_expect(
		WaveSystem.get_reward_choices_count() == 2,
		"external wave reward choice counts should reach gameplay"
	)
	WaveSystem.current_wave = 0
	_expect(
		ConfigSystem.get_content_name(
			ConfigSystem.get_building_config("TestBeacon")
		) == "测试信标",
		"additive content pack should merge content and localization"
	)
	_expect(
		_has_config_error("field 'buildings' must be an array"),
		"malformed content collections should produce a validation error"
	)
	_expect(
		_has_config_error("field 'enemies' entry 0 must be an object"),
		"malformed content entries should produce a validation error"
	)
	_expect(
		_has_config_error("localization 'zh' must be an object"),
		"malformed locale collections should produce a validation error"
	)
	_expect(
		_has_config_error("localization 'test.test.invalid_value' must be a string"),
		"malformed localization values should produce a validation error"
	)
	_expect(
		_has_config_error("uses unsupported effect run_script"),
		"unsupported external choice operations should block content validation"
	)
	_expect(
		_has_config_error("entry 1 id must be a non-empty string"),
		"nested content ids should be type checked before indexing"
	)
	_expect(
		_has_config_error("field 'waves' entry 0 enemies must be an array"),
		"nested wave groups should be isolated before semantic validation"
	)
	_expect(
		_has_config_error("starting_buildings must be an array"),
		"nested civilization fields should be type checked"
	)
	_expect(
		_has_config_error("effects must contain at least one operation"),
		"enabled external choices should require at least one effect"
	)
	_expect(
		_has_config_error("add_resource value must be a positive integer"),
		"effect values should be type and range checked"
	)
	_expect(
		_has_config_error("cost values must be non-negative integers"),
		"building costs should reject negative values"
	)
	_expect(
		_has_config_error("is_boss must be boolean"),
		"enemy boss flags should be type checked"
	)
	_expect(
		_has_config_error("visual values must be strings"),
		"external asset references should remain strings"
	)
	_expect(
		_has_config_error("enemy count must be a positive integer"),
		"wave enemy counts should reject fractional values"
	)
	_expect(
		_has_config_error("spawn_delay must be non-negative"),
		"wave spawn delays should reject negative values"
	)
	_expect(
		_has_config_error("reward_choices_count must be an integer within [0, 3]"),
		"fixed three-card UI should reject larger configured reward counts"
	)
	_expect(
		_has_config_error("category must be a non-empty string"),
		"choice category should be type checked before pool generation"
	)
	_expect(
		_has_config_error("uses_per_wave must be a non-negative integer"),
		"civilization ability uses should be type checked"
	)
	_expect(
		_has_config_error(
			"add_stat value for buildings.attack_damage must be a positive integer"
		),
		"discrete stat bonuses should reject fractional values"
	)
	var test_hud := HUD.new()
	_expect(
		"本地化狂暴机制说明" in test_hud._get_boss_mechanic(
			WaveSystem.get_wave_config(11)
		),
		"external boss previews should resolve localized mechanic text"
	)
	test_hud.free()
	RogueChoiceSystem.reset()
	var gold_before := ResourceSystem.get_resource("gold")
	var external_choice := _find_choice("TestGoldGrant")
	_expect(not external_choice.is_empty(), "external choice should enter the real choice pool")
	_expect(
		RogueChoiceSystem.apply_choice(external_choice),
		"validated external choices should execute through the effect interpreter"
	)
	_expect(
		ResourceSystem.get_resource("gold") == gold_before + 17,
		"external choice effects should change the requested resource"
	)
	var invalid_choice := _find_choice("InvalidOperation")
	var history_size := RogueChoiceSystem.get_chosen_history().size()
	_expect(
		not RogueChoiceSystem.apply_choice(invalid_choice),
		"unsupported choice effects should fail instead of being recorded as applied"
	)
	_expect(
		RogueChoiceSystem.get_chosen_history().size() == history_size,
		"failed choice effects should not mutate choice history"
	)
	var invalid_value_choice := _find_choice("InvalidValue")
	var gold_before_invalid := ResourceSystem.get_resource("gold")
	_expect(
		not RogueChoiceSystem.apply_choice(invalid_value_choice),
		"wrongly typed supported effects should fail before execution"
	)
	_expect(
		ResourceSystem.get_resource("gold") == gold_before_invalid
		and RogueChoiceSystem.get_chosen_history().size() == history_size,
		"failed effect preflight should leave resources and history unchanged"
	)
	_expect(
		not RogueChoiceSystem.apply_choice(_find_choice("EmptyEffects")),
		"empty effect lists should not be recorded as successful choices"
	)
	var fractional_choice := _find_choice("FractionalResource")
	var gold_before_fractional := ResourceSystem.get_resource("gold")
	_expect(
		not RogueChoiceSystem.apply_choice(fractional_choice),
		"fractional discrete effects should fail before integer conversion"
	)
	_expect(
		ResourceSystem.get_resource("gold") == gold_before_fractional
		and RogueChoiceSystem.get_chosen_history().size() == history_size,
		"fractional effects should leave resources and history unchanged"
	)
	var fractional_stat := _find_choice("FractionalDiscreteStat")
	var bonuses_before := BuildingSystem.stat_bonuses.duplicate(true)
	_expect(
		not RogueChoiceSystem.apply_choice(fractional_stat),
		"fractional discrete stat effects should fail before execution"
	)
	_expect(
		BuildingSystem.stat_bonuses == bonuses_before
		and RogueChoiceSystem.get_chosen_history().size() == history_size,
		"failed discrete stat effects should leave bonuses and history unchanged"
	)
	_remove_user_file(pack_directory.path_join(additive_name))
	_remove_user_file(pack_directory.path_join(malformed_name))
	_remove_user_file(pack_directory.path_join(boundary_name))
	_remove_user_file(pack_directory.path_join(wave_extension_name))
	ConfigSystem.reload_configs()
	RogueChoiceSystem.reset()
	_expect(WaveSystem.max_waves == 10, "removing external packs should restore 10 waves")
	await get_tree().process_frame


func _assert_world_pauses() -> void:
	var main_scene: Node2D = load("res://scenes/main/main.tscn").instantiate()
	get_tree().root.add_child(main_scene)
	await get_tree().process_frame
	main_scene.start_new_game("primitive", 424242)
	await get_tree().process_frame
	var world: Node = main_scene.current_scene
	_expect(world != null, "main shell should load the gameplay world")
	if world == null:
		main_scene.queue_free()
		await get_tree().process_frame
		return
	_expect(
		world.process_mode == Node.PROCESS_MODE_PAUSABLE,
		"gameplay world should remain pausable under the always-processing shell"
	)
	var enemy := EnemySystem.spawn_enemy("Wolf")
	_expect(enemy != null, "pause regression test should spawn an enemy")
	if enemy != null:
		for frame in range(3):
			await get_tree().process_frame
		var position_before_pause: Vector2 = enemy.position
		GameFlow.toggle_pause()
		for frame in range(5):
			await get_tree().process_frame
		_expect(
			enemy.position.is_equal_approx(position_before_pause),
			"enemy position should not change while the pause menu is open"
		)
		GameFlow.toggle_pause()
	main_scene.queue_free()
	await get_tree().process_frame
	GameFlow.reset_run()


func _assert_settings_persistence() -> void:
	var settings_path := SettingsSystem.settings_path
	var original_value: bool = SettingsSystem.reduced_motion
	_write_text(settings_path, JSON.stringify({"reduced_motion": "invalid"}))
	SettingsSystem.reduced_motion = false
	SettingsSystem._load_settings()
	_expect(
		SettingsSystem.reduced_motion,
		"invalid reduced_motion values should fall back to the safe default"
	)
	SettingsSystem.set_reduced_motion(false)
	SettingsSystem.set_reduced_motion(true)
	var saved_json := JSON.new()
	var parse_error := saved_json.parse(_read_text(settings_path))
	_expect(
		parse_error == OK
		and saved_json.data is Dictionary
		and saved_json.data.get("reduced_motion") is bool,
		"settings should survive repeated atomic replacements as typed JSON"
	)
	_expect(
		not FileAccess.file_exists(SettingsSystem.settings_temp_path),
		"successful settings writes should not leave a temporary file"
	)
	_remove_user_file(settings_path)
	SettingsSystem.reduced_motion = original_value


func _setup_test_storage() -> void:
	test_storage_root = _get_temp_directory().path_join(
		"wdg2-tests-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	ConfigSystem.external_json_packs_dir = test_storage_root.path_join("content_packs")
	SettingsSystem.settings_path = test_storage_root.path_join("settings.json")
	SettingsSystem.settings_temp_path = test_storage_root.path_join("settings.json.tmp")
	DirAccess.make_dir_recursive_absolute(ConfigSystem.external_json_packs_dir)


func _get_temp_directory() -> String:
	for environment_name in ["TMPDIR", "TEMP", "TMP"]:
		var path := OS.get_environment(environment_name)
		if not path.is_empty():
			return path
	return ProjectSettings.globalize_path("user://").path_join("test_temp")


func _cleanup_test_storage() -> void:
	_remove_user_file(SettingsSystem.settings_path)
	_remove_user_file(SettingsSystem.settings_temp_path)
	DirAccess.remove_absolute(ConfigSystem.external_json_packs_dir)
	DirAccess.remove_absolute(test_storage_root)
	ConfigSystem.external_json_packs_dir = ConfigSystem.EXTERNAL_PACKS_DIR
	SettingsSystem.settings_path = SettingsSystem.SETTINGS_PATH
	SettingsSystem.settings_temp_path = SettingsSystem.SETTINGS_TEMP_PATH


func _copy_fixture(source_path: String, destination_path: String) -> void:
	_write_text(destination_path, _read_text(source_path))


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		failures.append("could not read test fixture: " + path)
		return ""
	return file.get_as_text()


func _write_text(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		failures.append("could not write test fixture: " + path)
		return
	file.store_string(content)


func _remove_user_file(path: String) -> void:
	if FileAccess.file_exists(path):
		var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if error != OK:
			failures.append("could not remove test fixture: " + path)


func _has_config_error(fragment: String) -> bool:
	for error_message in ConfigSystem.validation_errors:
		if fragment in error_message:
			return true
	return false


func _find_choice(choice_id: String) -> Dictionary:
	for choice in ConfigSystem.get_roguelike_choices():
		if choice.get("id", "") == choice_id:
			return choice
	return {}


func _choice_ids(choices: Array) -> Array[String]:
	var result: Array[String] = []
	for choice in choices:
		result.append(choice.get("id", ""))
	return result


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
