extends SceneTree

const OUTPUT_DIR := "res://build/qa/scenarios"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	change_scene_to_file("res://scenes/main/main.tscn")
	await _settle()
	var main: Node = current_scene
	main._show_scenario_picker()
	await _settle()
	_save_capture("00-scenario-picker.png")
	main.scenario_select_panel.visible = false

	var scenario_system: Node = root.get_node("ScenarioSystem")
	var building_system: Node = root.get_node("BuildingSystem")
	var enemy_system: Node = root.get_node("EnemySystem")
	var resource_system: Node = root.get_node("ResourceSystem")
	var capture_index := 1
	for scenario in scenario_system.get_scenarios():
		var scenario_id := str(scenario.get("id", ""))
		scenario_system.select_scenario(scenario_id)
		main.start_new_game()
		await _settle()
		var world: Node = get_first_node_in_group("game_world")
		for resource_type in ["gold", "wood", "stone", "food"]:
			resource_system.set_resource(resource_type, 999)
		var roster: Array = scenario.get("building_roster", [])
		_stage_building(world, building_system, str(roster[1]), Vector2i(8, 12))
		_stage_building(world, building_system, str(roster[2]), Vector2i(16, 12))
		var feature_building := _stage_building(world, building_system, str(roster[3]), Vector2i(20, 12))
		var path_cells: Array[Vector2i] = root.get_node("GridMapSystem").path_cells
		var road_cell: Vector2i = path_cells[int(path_cells.size() / 2)]
		_stage_building(world, building_system, str(roster[0]), road_cell)
		var enemy_ids := ["Wolf", "ShieldBrute", "Shaman", "EliteWarrior"]
		for enemy_index in range(enemy_ids.size()):
			var enemy: Node2D = enemy_system.spawn_enemy(enemy_ids[enemy_index])
			enemy.is_moving = false
			var path_index := mini(12 + enemy_index * 24, enemy.path_points.size() - 2)
			enemy.current_path_index = path_index + 1
			enemy.position = enemy.path_points[path_index]
		if world.spawn_rift != null:
			world.spawn_rift.play_wave_charge()
			world.spawn_rift.play_spawn_pulse("Wolf")
		await _settle()
		_save_capture("%02d-%s-map.png" % [capture_index, scenario_id])
		capture_index += 1
		world.entity_dossier_panel.show_archive("character", str(scenario.get("guide_character_id", "")))
		await _settle()
		_save_capture("%02d-%s-dossier.png" % [capture_index, scenario_id])
		capture_index += 1
		world.entity_dossier_panel.hide_archive()
		if world.spawn_rift != null:
			world.entity_dossier_panel.show_rift(world.spawn_rift)
			await _settle()
			_save_capture("%02d-%s-rift-dossier.png" % [capture_index, scenario_id])
			capture_index += 1
			world.entity_dossier_panel.hide_archive()
		if feature_building != null:
			world.entity_dossier_panel.show_building(feature_building)
			await _settle()
			_save_capture("%02d-%s-building-dossier.png" % [capture_index, scenario_id])
			capture_index += 1
			world.entity_dossier_panel.hide_archive()
		root.get_node("GameFlow").return_to_menu()
		await _settle()

	quit(0)


func _stage_building(world: Node, building_system: Node, building_id: String, grid_pos: Vector2i) -> Node2D:
	if not building_system.is_valid_placement_cell(building_id, grid_pos):
		return null
	var building: Node2D = building_system.place_building(building_id, grid_pos)
	if building != null:
		world.building_container.add_child(building)
	return building


func _settle() -> void:
	for frame in range(8):
		await process_frame
	await create_timer(0.12, true).timeout


func _save_capture(file_name: String) -> void:
	var image := root.get_viewport().get_texture().get_image()
	if image == null:
		push_error("Visual capture returned no image: %s" % file_name)
		return
	var path := OUTPUT_DIR.path_join(file_name)
	var error := image.save_png(path)
	if error != OK:
		push_error("Failed to save visual capture: %s" % path)
	else:
		print("[CAPTURE] ", path)
