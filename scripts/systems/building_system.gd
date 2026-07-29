extends Node
class_name BuildingSystemClass

## BuildingSystem autoload - manages building placement, lifecycle, and upgrades

signal building_placed(building: Node2D, grid_pos: Vector2i)
signal building_destroyed(building: Node2D, grid_pos: Vector2i)
signal building_upgraded(building: Node2D, new_level: int)

enum BuildingType {
	OFFENSIVE,
	DEFENSIVE,
	RESOURCE,
	SUPPORT
}

var active_buildings: Array[Node2D] = []
var unlocked_buildings: Array[String] = ["WoodWall", "WatchTower"]
var building_scene: PackedScene = null
var stat_bonuses: Dictionary = {}  # Accumulated stat upgrades: stat_name -> value


func _ready() -> void:
	pass


func place_building(building_id: String, grid_pos: Vector2i) -> Node2D:
	# Validate placement
	if not can_place_building(building_id, grid_pos):
		return null

	# Get building config
	var config: Dictionary = ConfigSystem.get_building_config(building_id)
	if config.is_empty():
		return null

	# Check resources
	var cost: Dictionary = config.get("cost", {})
	if not ResourceSystem.can_afford(cost):
		return null

	# Spend resources
	for resource_type in cost.keys():
		ResourceSystem.spend_resource(resource_type, cost[resource_type])

	# Place on grid
	var allow_intercept: bool = config.get("placement", "GROUND") == "INTERCEPT"
	GridMapSystem.place_building(grid_pos, building_id, allow_intercept)

	# Create building node
	var building_node := _create_building_node(building_id, config, grid_pos)
	GridMapSystem.set_entity_ref(grid_pos, building_node)
	active_buildings.append(building_node)
	building_placed.emit(building_node, grid_pos)

	return building_node


func can_place_building(building_id: String, grid_pos: Vector2i) -> bool:
	if building_id not in unlocked_buildings:
		return false
	var config: Dictionary = ConfigSystem.get_building_config(building_id)
	if config.is_empty():
		return false
	var allow_intercept: bool = config.get("placement", "GROUND") == "INTERCEPT"
	if not GridMapSystem.is_cell_buildable(grid_pos, allow_intercept):
		return false
	var cost: Dictionary = config.get("cost", {})
	return ResourceSystem.can_afford(cost)


func remove_building(building: Node2D) -> void:
	if building == null:
		return
	var grid_pos: Vector2i = building.get("grid_pos")
	GridMapSystem.remove_building(grid_pos)
	active_buildings.erase(building)
	building_destroyed.emit(building, grid_pos)
	building.queue_free()


func destroy_building(building: Node2D) -> void:
	if building == null:
		return
	var grid_pos: Vector2i = building.get("grid_pos")
	GridMapSystem.remove_building(grid_pos)
	active_buildings.erase(building)
	building_destroyed.emit(building, grid_pos)
	building.queue_free()


func unlock_building(building_id: String) -> void:
	if building_id not in unlocked_buildings:
		unlocked_buildings.append(building_id)


func get_unlocked_buildings() -> Array[String]:
	return unlocked_buildings


func get_buildings_in_range(world_pos: Vector2, attack_range: float) -> Array[Node2D]:
	var result: Array[Node2D] = []
	for building in active_buildings:
		if building == null:
			continue
		var dist: float = world_pos.distance_to(building.global_position)
		if dist <= attack_range:
			result.append(building)
	return result


func clear_all_buildings() -> void:
	for building in active_buildings:
		if building != null:
			building.queue_free()
	active_buildings.clear()


func reset(starting_buildings: Array = []) -> void:
	clear_all_buildings()
	stat_bonuses.clear()
	unlocked_buildings.clear()
	for building_id in starting_buildings:
		unlocked_buildings.append(str(building_id))


func get_building_at_grid(grid_pos: Vector2i) -> Node2D:
	var cell := GridMapSystem.get_cell(grid_pos)
	var entity = cell.get("entity_ref")
	if entity != null and is_instance_valid(entity):
		return entity
	return null


## Store an accumulated stat bonus and apply it to all existing buildings
func add_stat_bonus(stat: String, value) -> void:
	if not stat_bonuses.has(stat):
		stat_bonuses[stat] = 0
	stat_bonuses[stat] += value

	# Apply to existing buildings
	for building in active_buildings:
		if building == null or not is_instance_valid(building):
			continue
		_apply_single_stat_bonus(building, stat, value)


func _apply_single_stat_bonus(building: Node2D, stat: String, value) -> void:
	match stat:
		"attack_damage":
			building.attack_damage += value
		"attack_range":
			building.attack_range += value
		"attack_speed":
			building.attack_speed += value
		"health":
			building.max_health += value
			building.health += value


func _create_building_node(building_id: String, config: Dictionary, grid_pos: Vector2i) -> Node2D:
	var building_scene: PackedScene = preload("res://scenes/entities/building.tscn")
	var building: Node2D = building_scene.instantiate()
	building.building_id = building_id
	building.grid_pos = grid_pos
	building.max_health = config.get("health", 100)
	building.health = building.max_health
	building.attack_damage = config.get("attack_damage", 0)
	building.attack_range = config.get("attack_range", 0.0)
	building.attack_speed = config.get("attack_speed", 0.0)
	building.building_type = _building_type_from_config(
		config.get("building_type", "DEFENSIVE")
	)
	building.special = config.get("special", {}).duplicate(true)
	building.position = GridMapSystem.grid_to_world(grid_pos)
	building.name = building_id + "_" + str(grid_pos.x) + "_" + str(grid_pos.y)

	# Apply accumulated stat bonuses from roguelike choices
	for stat in stat_bonuses.keys():
		_apply_single_stat_bonus(building, stat, stat_bonuses[stat])

	return building


func _building_type_from_config(value) -> BuildingType:
	if value is int:
		return value as BuildingType
	match str(value):
		"OFFENSIVE":
			return BuildingType.OFFENSIVE
		"RESOURCE":
			return BuildingType.RESOURCE
		"SUPPORT":
			return BuildingType.SUPPORT
		_:
			return BuildingType.DEFENSIVE
