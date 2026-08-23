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
	await process_frame
	await process_frame
	current_scene.start_new_game()
	await process_frame
	await process_frame
	var world: Node = get_first_node_in_group("game_world")
	var grid_system: Node = root.get_node("GridMapSystem")
	var building_system: Node = root.get_node("BuildingSystem")
	var enemy_system: Node = root.get_node("EnemySystem")
	var path_cell: Vector2i = grid_system.path_cells[12]
	var roster: Array = root.get_node("ScenarioSystem").get_current_scenario().get("building_roster", [])
	var blocker_id := str(roster[0])
	var tower_id := str(roster[1])

	_check(world.core.position.x >= 1700.0, "纪元锚与道路终点延伸到全屏右侧")
	_check("疾×5" in world.build_menu.threat_label.text, "工造谱会预告下一潮的特殊印记")
	world.build_menu._set_expanded(false, false)
	_check(not world.build_menu.build_scroll.visible, "工造谱可以收卷为底部窄栏")
	world.build_menu._set_expanded(true, false)
	_check(world.build_menu.build_scroll.visible, "工造谱可以重新展开")

	_check(building_system.can_place_building(blocker_id, path_cell), "本时代拒栅可以放在道路上")
	_check(not building_system.can_place_building(tower_id, path_cell), "本时代常规防御塔不能占用道路")
	var wall: Node2D = building_system.place_building(blocker_id, path_cell)
	_check(wall != null, "道路拒栅能够完成建造")
	if wall != null:
		world.building_container.add_child(wall)
		var road_tangent: Vector2 = grid_system.get_path_tangent(path_cell)
		var barrier_axis: Vector2 = wall.get_barrier_axis()
		_check(absf(road_tangent.dot(barrier_axis)) < 0.25, "拒栅长轴与道路方向保持垂直")
		_check(grid_system.get_cell(path_cell).get("type") == grid_system.CellType.PATH, "道路设施不会破坏路径类型")
		_check(not grid_system.get_cell(path_cell).get("building_id", "").is_empty(), "道路设施记录独立占位")

		var attacker: Node2D = enemy_system.spawn_enemy("Bear")
		attacker.is_moving = false
		attacker.global_position = wall.global_position + Vector2(-42, 0)
		var health_before: int = wall.health
		var engaged: bool = attacker._attack_road_blocker(0.1)
		_check(engaged, "敌人会停步锁定道路木栅")
		_check(wall.health < health_before, "敌人的拆障攻击会实际伤害木栅")

		wall.take_damage(9999)
		_check(grid_system.get_cell(path_cell).get("type") == grid_system.CellType.PATH, "拒栅摧毁后道路恢复")
		_check(grid_system.get_cell(path_cell).get("building_id", "").is_empty(), "拒栅摧毁后清理道路占位")

	var shaman: Node2D = enemy_system.spawn_enemy("Shaman")
	var ally: Node2D = enemy_system.spawn_enemy("Raider")
	shaman.is_moving = false
	ally.is_moving = false
	shaman.global_position = Vector2(600, 420)
	ally.global_position = Vector2(630, 420)
	shaman._update_aura(0.3)
	_check(shaman.traits.has("aura"), "萨满携带光环裁定印")
	_check(ally.speed_buff_multiplier > 1.0, "萨满速度光环会实际强化附近敌人")

	var brute: Node2D = enemy_system.spawn_enemy("ShieldBrute")
	_check(brute.traits.has("armored") and brute.traits.has("vital"), "重装敌人显示重甲与厚血裁定印")

	await process_frame
	if failures.is_empty():
		print("[PASS] road defense regression test completed")
		quit(0)
	else:
		quit(1)
