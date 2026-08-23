extends SceneTree

const OUTPUT_DIR := "res://build/qa"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	change_scene_to_file("res://scenes/main/main.tscn")
	for frame in range(6):
		await process_frame
	await create_timer(0.2).timeout
	_save_capture("scene-main-menu.png")

	var main: Node = current_scene
	main.story_archive_panel.show_archive()
	for frame in range(4):
		await process_frame
	_save_capture("scene-story-archive.png")
	var archive: Node = root.get_node("StoryArchiveSystem")
	archive.unlocked_ids["period_01_paleolithic"] = true
	main.story_archive_panel._refresh_entries()
	main.story_archive_panel._show_entry("civ_01_east_asia_hunters")
	for frame in range(4):
		await process_frame
	_save_capture("scene-civilization-detail.png")
	main.story_archive_panel.hide_archive()
	main.start_new_game()
	for frame in range(6):
		await process_frame
	await create_timer(0.2).timeout
	_save_capture("scene-preparation.png")

	var world: Node = get_first_node_in_group("game_world")
	var enemy_system: Node = root.get_node("EnemySystem")
	var showcase_enemies := ["Wolf", "ShieldBrute", "Shaman", "EliteWarrior"]
	for index in range(showcase_enemies.size()):
		var enemy: Node2D = enemy_system.spawn_enemy(showcase_enemies[index])
		enemy.current_path_index = mini(index * 18 + 1, enemy.path_points.size() - 1)
		enemy.position = enemy.path_points[enemy.current_path_index - 1]
	for frame in range(10):
		await process_frame
	await create_timer(0.35).timeout
	_save_capture("scene-enemy-walk.png")

	# Stage both projectile types mid-flight for visual regression review.
	var building_scene: PackedScene = load("res://scenes/entities/building.tscn")
	var enemy_scene: PackedScene = load("res://scenes/entities/enemy.tscn")
	var arrow_tower: Node2D = building_scene.instantiate()
	arrow_tower.building_id = "WatchTower"
	arrow_tower.attack_damage = 12
	arrow_tower.position = Vector2(310, 310)
	world.building_container.add_child(arrow_tower)
	var arrow_target: Node2D = enemy_scene.instantiate()
	arrow_target.enemy_id = "Raider"
	arrow_target.health = 100
	arrow_target.max_health = 100
	arrow_target.position = Vector2(790, 310)
	world.enemy_container.add_child(arrow_target)
	var stone_tower: Node2D = building_scene.instantiate()
	stone_tower.building_id = "StoneThrower"
	stone_tower.attack_damage = 20
	stone_tower.position = Vector2(840, 610)
	world.building_container.add_child(stone_tower)
	var stone_target: Node2D = enemy_scene.instantiate()
	stone_target.enemy_id = "ShieldBrute"
	stone_target.health = 120
	stone_target.max_health = 120
	stone_target.position = Vector2(1360, 610)
	world.enemy_container.add_child(stone_target)
	root.get_node("CombatSystem")._perform_attack(arrow_tower, arrow_target)
	root.get_node("CombatSystem")._perform_attack(stone_tower, stone_target)
	await create_timer(0.14).timeout
	_save_capture("scene-projectiles.png")

	var choices: Array = root.get_node("RogueChoiceSystem").generate_choices(3)
	world.build_menu.visible = false
	world.rogue_choice_panel.show_choices(choices)
	for frame in range(4):
		await process_frame
	_save_capture("scene-choice-cards.png")
	quit(0)


func _save_capture(file_name: String) -> void:
	var viewport_texture := root.get_viewport().get_texture()
	if viewport_texture == null:
		push_warning("Visual capture requires a graphical display: %s" % file_name)
		return
	var image := viewport_texture.get_image()
	if image == null:
		push_warning("Visual capture returned no image: %s" % file_name)
		return
	var error := image.save_png(OUTPUT_DIR.path_join(file_name))
	if error != OK:
		push_error("Failed to save visual capture: %s" % file_name)
	else:
		print("[CAPTURE] ", OUTPUT_DIR.path_join(file_name))
