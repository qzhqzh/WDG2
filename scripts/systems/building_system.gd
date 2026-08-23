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
var unlocked_buildings: Array[String] = ["WoodWall", "WatchTower", "StoneThrower"]
var building_scene: PackedScene = null
var stat_bonuses: Dictionary = {}  # Accumulated stat upgrades: stat_name -> value
var _texture_cache: Dictionary = {}

const DEFAULT_UNLOCKED_BUILDINGS: Array[String] = ["WoodWall", "WatchTower", "StoneThrower"]
const ROAD_BUILDINGS: Array[String] = ["WoodWall", "HunterTrap", "Barricade"]
const ROAD_BLOCKERS: Array[String] = ["WoodWall", "Barricade"]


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
	var place_on_road := is_road_building(building_id)
	if not GridMapSystem.place_building(grid_pos, building_id, place_on_road):
		# This should only happen if another placement wins the same frame. Refund
		# the resources instead of silently charging the player.
		for resource_type in cost.keys():
			ResourceSystem.add_resource(resource_type, cost[resource_type])
		return null

	# Create building node
	var building_node := _create_building_node(building_id, config, grid_pos)
	active_buildings.append(building_node)
	building_placed.emit(building_node, grid_pos)

	return building_node


func can_place_building(building_id: String, grid_pos: Vector2i) -> bool:
	if not is_valid_placement_cell(building_id, grid_pos):
		return false
	if building_id not in unlocked_buildings:
		return false
	var config: Dictionary = ConfigSystem.get_building_config(building_id)
	if config.is_empty():
		return false
	var cost: Dictionary = config.get("cost", {})
	return ResourceSystem.can_afford(cost)


func is_valid_placement_cell(building_id: String, grid_pos: Vector2i) -> bool:
	if is_road_building(building_id):
		return GridMapSystem.is_path_cell_available(grid_pos)
	return GridMapSystem.is_cell_buildable(grid_pos)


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
	return unlocked_buildings.duplicate()


func set_unlocked_buildings(building_ids: Array) -> void:
	unlocked_buildings.clear()
	for building_id in building_ids:
		var id := str(building_id)
		if not id.is_empty() and not ConfigSystem.get_building_config(id).is_empty():
			unlocked_buildings.append(id)


func is_road_building(building_id: String) -> bool:
	var config := ConfigSystem.get_building_config(building_id)
	return str(config.get("placement", "")) == "road" or building_id in ROAD_BUILDINGS


func is_road_blocker(building_id: String) -> bool:
	var config := ConfigSystem.get_building_config(building_id)
	return bool(config.get("road_blocker", false)) or building_id in ROAD_BLOCKERS


func get_building_texture(building_id: String) -> Texture2D:
	if _texture_cache.has(building_id):
		return _texture_cache[building_id]
	var config := ConfigSystem.get_building_config(building_id)
	var visual: Dictionary = config.get("visual", {})
	var texture_path := str(visual.get("texture", config.get("icon", "")))
	if texture_path.is_empty() or not ResourceLoader.exists(texture_path):
		return null
	var source := load(texture_path) as Texture2D
	if source == null:
		return null
	var result: Texture2D = source
	var region: Array = visual.get("region", [])
	if region.size() >= 4:
		var atlas := AtlasTexture.new()
		atlas.atlas = source
		atlas.region = Rect2(float(region[0]), float(region[1]), float(region[2]), float(region[3]))
		atlas.filter_clip = true
		result = atlas
	_texture_cache[building_id] = result
	return result


func get_buildings_in_range(world_pos: Vector2, attack_range: float) -> Array[Node2D]:
	var result: Array[Node2D] = []
	for building in active_buildings:
		if building == null:
			continue
		var dist: float = world_pos.distance_to(building.global_position)
		if dist <= attack_range:
			result.append(building)
	return result


func get_nearest_road_blocker(world_pos: Vector2, search_radius: float) -> Node2D:
	var nearest: Node2D = null
	var nearest_distance := INF
	for building in active_buildings:
		if building == null or not is_instance_valid(building):
			continue
		if not building.has_method("is_road_blocker") or not building.is_road_blocker():
			continue
		if building.get("is_active") == false:
			continue
		var distance := world_pos.distance_to(building.global_position)
		if distance <= search_radius and distance < nearest_distance:
			nearest = building
			nearest_distance = distance
	return nearest


func clear_all_buildings() -> void:
	for building in active_buildings:
		if building != null:
			building.queue_free()
	active_buildings.clear()


func reset() -> void:
	clear_all_buildings()
	unlocked_buildings.assign(DEFAULT_UNLOCKED_BUILDINGS)
	stat_bonuses.clear()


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
	building.building_type = _parse_building_type(config.get("building_type", BuildingType.DEFENSIVE))
	building.projectile_kind = str(config.get("projectile_kind", {"WatchTower": "arrow", "StoneThrower": "stone"}.get(building_id, "")))
	building.armor_pierce = int(config.get("armor_pierce", 0))
	building.special = config.get("special", {}).duplicate(true)
	building.position = GridMapSystem.grid_to_world(grid_pos)
	building.name = building_id + "_" + str(grid_pos.x) + "_" + str(grid_pos.y)
	var visual: Dictionary = config.get("visual", {})
	if bool(visual.get("align_to_road", false)) and building.has_method("orient_to_road"):
		building.orient_to_road(GridMapSystem.get_path_tangent(grid_pos))

	# Apply accumulated stat bonuses from roguelike choices
	for stat in stat_bonuses.keys():
		_apply_single_stat_bonus(building, stat, stat_bonuses[stat])

	return building


func _parse_building_type(value) -> int:
	if value is int or value is float:
		return int(value)
	return {
		"OFFENSIVE": BuildingType.OFFENSIVE,
		"DEFENSIVE": BuildingType.DEFENSIVE,
		"RESOURCE": BuildingType.RESOURCE,
		"SUPPORT": BuildingType.SUPPORT,
	}.get(str(value), BuildingType.DEFENSIVE)
