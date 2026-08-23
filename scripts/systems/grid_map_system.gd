extends Node
class_name GridMapSystemClass

## GridMapSystem autoload - manages the 2D grid for building placement and pathfinding

signal cell_updated(grid_pos: Vector2i, cell_data: Dictionary)
signal grid_initialized(width: int, height: int)

enum CellType {
	EMPTY,
	OCCUPIED,
	PATH,
	BLOCKED,
	CORE
}

const DEFAULT_CELL_SIZE: int = 64

var grid_size: Vector2i = Vector2i(30, 17)
var cell_size: int = DEFAULT_CELL_SIZE
var grid_data: Dictionary = {}  # Dictionary[Vector2i, Dictionary]
var path_cells: Array[Vector2i] = []
var path_world_points: Array[Vector2] = []
var occupied_cells: Array[Vector2i] = []
var core_cells: Array[Vector2i] = []


func _ready() -> void:
	initialize_grid(grid_size.x, grid_size.y)


func initialize_grid(width: int, height: int) -> void:
	grid_size = Vector2i(width, height)
	grid_data.clear()
	path_cells.clear()
	path_world_points.clear()
	occupied_cells.clear()
	core_cells.clear()

	for x in range(width):
		for y in range(height):
			var pos := Vector2i(x, y)
			grid_data[pos] = {
				"type": CellType.EMPTY,
				"building_id": "",
				"entity_ref": null
			}

	grid_initialized.emit(width, height)


func is_cell_buildable(pos: Vector2i) -> bool:
	if not _is_valid_position(pos):
		return false
	var cell: Dictionary = grid_data.get(pos, {})
	return cell.get("type", CellType.BLOCKED) == CellType.EMPTY


func is_path_cell_available(pos: Vector2i) -> bool:
	if not _is_valid_position(pos):
		return false
	var cell: Dictionary = grid_data.get(pos, {})
	return cell.get("type", CellType.BLOCKED) == CellType.PATH and cell.get("building_id", "").is_empty()


func place_building(pos: Vector2i, building_id: String, allow_path: bool = false) -> bool:
	var valid_cell := is_path_cell_available(pos) if allow_path else is_cell_buildable(pos)
	if not valid_cell:
		return false
	# Road structures keep the PATH type so movement and route previews remain
	# intact. Occupancy is tracked by building_id for both terrain classes.
	if not allow_path:
		grid_data[pos]["type"] = CellType.OCCUPIED
	grid_data[pos]["building_id"] = building_id
	if pos not in occupied_cells:
		occupied_cells.append(pos)
	cell_updated.emit(pos, grid_data[pos])
	return true


func remove_building(pos: Vector2i) -> bool:
	if not _is_valid_position(pos):
		return false
	var cell: Dictionary = grid_data.get(pos, {})
	if cell.get("building_id", "").is_empty():
		return false
	grid_data[pos]["type"] = CellType.PATH if pos in path_cells else CellType.EMPTY
	grid_data[pos]["building_id"] = ""
	grid_data[pos]["entity_ref"] = null
	occupied_cells.erase(pos)
	cell_updated.emit(pos, grid_data[pos])
	return true


func get_cell(pos: Vector2i) -> Dictionary:
	if not _is_valid_position(pos):
		return {}
	return grid_data.get(pos, {})


func set_cell_type(pos: Vector2i, type: CellType) -> void:
	if not _is_valid_position(pos):
		return
	grid_data[pos]["type"] = type
	if type == CellType.PATH and pos not in path_cells:
		path_cells.append(pos)
	cell_updated.emit(pos, grid_data[pos])


func set_path_cells(cells: Array[Vector2i]) -> void:
	# Clear existing path cells
	for cell_pos in path_cells:
		if grid_data.has(cell_pos):
			grid_data[cell_pos]["type"] = CellType.EMPTY
	path_cells.clear()

	# Set new path cells
	for cell_pos in cells:
		if _is_valid_position(cell_pos):
			grid_data[cell_pos]["type"] = CellType.PATH
			path_cells.append(cell_pos)


func set_path_world_points(points: Array[Vector2]) -> void:
	## Keep the actual rendered curve as the orientation source. Grid cells are
	## intentionally coarse and can make furniture on a bend look a few degrees
	## wrong even when it is perpendicular to the cell-to-cell path.
	path_world_points.assign(points)


func set_core_cell(pos: Vector2i) -> void:
	set_core_cells([pos])


func set_core_cells(cells: Array[Vector2i]) -> void:
	for old_pos in core_cells:
		if grid_data.has(old_pos) and grid_data[old_pos].get("type") == CellType.CORE:
			grid_data[old_pos]["type"] = CellType.EMPTY
	core_cells.clear()
	for pos in cells:
		if _is_valid_position(pos):
			grid_data[pos]["type"] = CellType.CORE
			core_cells.append(pos)


func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(world_pos.x / cell_size),
		int(world_pos.y / cell_size)
	)


func grid_to_world(grid_pos: Vector2i) -> Vector2:
	return Vector2(
		grid_pos.x * cell_size + cell_size / 2.0,
		grid_pos.y * cell_size + cell_size / 2.0
	)


func get_buildable_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for pos in grid_data.keys():
		if grid_data[pos]["type"] == CellType.EMPTY:
			result.append(pos)
	return result


func get_neighbors(pos: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	var directions: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	for dir: Vector2i in directions:
		var neighbor: Vector2i = pos + dir
		if _is_valid_position(neighbor):
			neighbors.append(neighbor)
	return neighbors


func get_path_tangent(pos: Vector2i) -> Vector2:
	## Prefer the same smooth curve used by Line2D so road furniture agrees with
	## what the player sees, including on bends. Fall back to ordered grid cells
	## for isolated tests and tools that only initialize the logical path.
	if path_world_points.size() >= 2:
		var target := grid_to_world(pos)
		var closest_index := 0
		var closest_distance := INF
		for point_index in range(path_world_points.size()):
			var distance := target.distance_squared_to(path_world_points[point_index])
			if distance < closest_distance:
				closest_distance = distance
				closest_index = point_index
		var smooth_previous := maxi(closest_index - 1, 0)
		var smooth_next := mini(closest_index + 1, path_world_points.size() - 1)
		var smooth_direction := path_world_points[smooth_next] - path_world_points[smooth_previous]
		if smooth_direction.length_squared() > 0.001:
			return smooth_direction.normalized()
	var index := path_cells.find(pos)
	if index < 0 or path_cells.size() < 2:
		return Vector2.RIGHT
	var previous_index := maxi(index - 1, 0)
	var next_index := mini(index + 1, path_cells.size() - 1)
	var direction := Vector2(path_cells[next_index] - path_cells[previous_index])
	return direction.normalized() if direction.length_squared() > 0.001 else Vector2.RIGHT


func _is_valid_position(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < grid_size.x and pos.y >= 0 and pos.y < grid_size.y
