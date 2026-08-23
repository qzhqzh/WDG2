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
	var config_system: Node = root.get_node("ConfigSystem")
	var building_scene: PackedScene = load("res://scenes/entities/building.tscn")
	var enemy_scene: PackedScene = load("res://scenes/entities/enemy.tscn")
	var projectile_cases := {
		"CanopyHuntingStand": "arrow",
		"SlingStoneRig": "stone",
		"EmberWatchpost": "ember",
		"TangCrossbowTerrace": "bolt",
		"MingFireLanceBattery": "fire_lance",
	}
	for building_id in projectile_cases.keys():
		var config: Dictionary = config_system.get_building_config(building_id)
		var building: Node2D = building_scene.instantiate()
		building.building_id = building_id
		building.attack_damage = int(config.get("attack_damage", 12))
		building.projectile_kind = str(config.get("projectile_kind", ""))
		building.armor_pierce = int(config.get("armor_pierce", 0))
		building.special = config.get("special", {}).duplicate(true)
		building.position = Vector2(320, 420)
		world.building_container.add_child(building)
		var enemy: Node2D = enemy_scene.instantiate()
		enemy.enemy_id = "Raider"
		enemy.health = 100
		enemy.max_health = 100
		enemy.is_moving = false
		enemy.position = Vector2(620, 420)
		world.enemy_container.add_child(enemy)
		var health_before: int = enemy.health
		world.get_node("/root/CombatSystem")._perform_attack(building, enemy)
		_check(enemy.health == health_before, building_id + " 的伤害等待弹体命中")
		await process_frame
		var active_projectiles := get_nodes_in_group("attack_projectiles")
		_check(not active_projectiles.is_empty(), building_id + " 生成专用弹体")
		if not active_projectiles.is_empty():
			_check(active_projectiles[0].projectile_kind == projectile_cases[building_id], building_id + " 弹体类型正确")
		await create_timer(0.9).timeout
		_check(enemy.health < health_before, building_id + " 弹体命中后结算伤害")
		building.queue_free()
		enemy.queue_free()
		await process_frame

	if failures.is_empty():
		print("[PASS] projectile regression test completed")
		quit(0)
	else:
		quit(1)
