extends Node
class_name EnemySystemClass

## EnemySystem autoload - manages enemy spawning, movement, and lifecycle

signal enemy_spawned(enemy: Node2D)
signal enemy_killed(enemy: Node2D, reward: Dictionary)
signal enemy_reached_core(enemy: Node2D, damage: int)

var active_enemies: Array[Node2D] = []
var path_points: Array[Vector2] = []
var astar: AStar2D = AStar2D.new()
var enemy_container: Node2D = null


func _ready() -> void:
	pass


func setup_path(points: Array[Vector2]) -> void:
	path_points = points
	_build_astar_graph()


func _build_astar_graph() -> void:
	astar.clear()
	for i in range(path_points.size()):
		astar.add_point(i, path_points[i])
		if i > 0:
			astar.connect_points(i - 1, i)


func spawn_enemy(enemy_id: String) -> Node2D:
	var config: Dictionary = ConfigSystem.get_enemy_config(enemy_id)
	if config.is_empty():
		return null

	var enemy_node := _create_enemy_node(enemy_id, config)
	active_enemies.append(enemy_node)

	if enemy_container != null:
		enemy_container.add_child(enemy_node)

	enemy_spawned.emit(enemy_node)
	return enemy_node


func spawn_enemy_at(enemy_id: String, spawn_position: Vector2) -> Node2D:
	var enemy := spawn_enemy(enemy_id)
	if enemy != null:
		enemy.position = spawn_position
	return enemy


func remove_enemy(enemy: Node2D) -> void:
	if enemy == null:
		return
	active_enemies.erase(enemy)
	enemy.queue_free()


func on_enemy_killed(enemy: Node2D) -> void:
	if enemy == null:
		return
	var reward: Dictionary = {
		"gold": enemy.get("reward_gold") if enemy.get("reward_gold") != null else 10
	}
	active_enemies.erase(enemy)
	enemy_killed.emit(enemy, reward)
	enemy.queue_free()


func on_enemy_reached_core(enemy: Node2D) -> void:
	if enemy == null:
		return
	var damage: int = enemy.get("damage") if enemy.get("damage") != null else 10
	active_enemies.erase(enemy)
	enemy_reached_core.emit(enemy, damage)
	enemy.queue_free()


func get_enemies_in_range(world_pos: Vector2, attack_range: float) -> Array[Node2D]:
	var result: Array[Node2D] = []
	for enemy in active_enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var dist: float = world_pos.distance_to(enemy.global_position)
		if dist <= attack_range:
			result.append(enemy)
	return result


func get_nearest_enemy(world_pos: Vector2) -> Node2D:
	var nearest: Node2D = null
	var nearest_dist: float = INF
	for enemy in active_enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var dist: float = world_pos.distance_to(enemy.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = enemy
	return nearest


func get_enemy_count() -> int:
	return active_enemies.size()


func are_all_enemies_dead() -> bool:
	return active_enemies.is_empty()


func clear_all_enemies() -> void:
	for enemy in active_enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.queue_free()
	active_enemies.clear()


func reset() -> void:
	clear_all_enemies()
	path_points.clear()
	astar.clear()
	enemy_container = null


func set_enemy_container(container: Node2D) -> void:
	enemy_container = container


func get_path_points() -> Array[Vector2]:
	return path_points


func get_spawn_position() -> Vector2:
	if path_points.is_empty():
		return Vector2.ZERO
	return path_points[0]


func _create_enemy_node(enemy_id: String, config: Dictionary) -> Node2D:
	var enemy_scene: PackedScene = preload("res://scenes/entities/enemy.tscn")
	var enemy: Node2D = enemy_scene.instantiate()
	enemy.enemy_id = enemy_id
	enemy.max_health = config.get("health", 50)
	enemy.health = enemy.max_health
	enemy.speed = config.get("speed", 100.0)
	enemy.damage = config.get("damage", 10)
	enemy.armor = config.get("armor", 0)
	enemy.reward_gold = config.get("reward", {}).get("gold", 10)
	enemy.special = config.get("special", {}).duplicate(true)
	enemy.is_boss = config.get("is_boss", false)
	enemy.path_points = path_points.duplicate()
	enemy.current_path_index = 0
	enemy.name = enemy_id + "_" + str(active_enemies.size())

	if not path_points.is_empty():
		enemy.position = path_points[0]

	return enemy
