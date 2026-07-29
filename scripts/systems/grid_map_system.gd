extends Node
class_name GridMapSystemClass

## GridMapSystem autoload - manages the 2D grid for building placement and pathfinding

signal cell_updated(grid_pos: Vector2i, cell_data: Dictionary)
signal grid_initialized(width: int, height: int)

enum CellType {
	EMPTY,
	OCCUPIED,
	PATH,
	INTERCEPT,
	BLOCKED,
	CORE
}

const DEFAULT_CELL_SIZE: int = 64

var grid_size: Vector2i = Vector2i(30, 17)
var cell_size: int = DEFAULT_CELL_SIZE
var grid_data: Dictionary = {}  # Dictionary[Vector2i, Dictionary]
var path_cells: Array[Vector2i] = []
var intercept_cells: Array[Vector2i] = []
var occupied_cells: Array[Vector2i] = []


func _ready() -> void:
	initialize_grid(grid_size.x, grid_size.y)


func initialize_grid(width: int, height: int) -> void:
	grid_size = Vector2i(width, height)
	grid_data.clear()
	path_cells.clear()
	intercept_cells.clear()
	occupied_cells.clear()

	for x in range(width):
		for y in range(height):
			var pos := Vector2i(x, y)
			grid_data[pos] = {
				"type": CellType.EMPTY,
				"building_id": "",
				"entity_ref": null
			}

	grid_initialized.emit(width, height)


func is_cell_buildable(pos: Vector2i, allow_intercept: bool = false) -> bool:
	if not _is_valid_position(pos):
		return false
	var cell: Dictionary = grid_data.get(pos, {})
	var cell_type: CellType = cell.get("type", CellType.BLOCKED)
	return cell_type == CellType.EMPTY or (allow_intercept and cell_type == CellType.INTERCEPT)


func place_building(pos: Vector2i, building_id: String, allow_intercept: bool = false) -> bool:
	if not is_cell_buildable(pos, allow_intercept):
		return false
	grid_data[pos]["type"] = CellType.OCCUPIED
	grid_data[pos]["building_id"] = building_id
	occupied_cells.append(pos)
	cell_updated.emit(pos, grid_data[pos])
	return true


func set_entity_ref(pos: Vector2i, entity: Node2D) -> void:
	if _is_valid_position(pos):
		grid_data[pos]["entity_ref"] = entity


func remove_building(pos: Vector2i) -> bool:
	if not _is_valid_position(pos):
		return false
	var cell: Dictionary = grid_data.get(pos, {})
	if cell.get("type") != CellType.OCCUPIED:
		return false
	grid_data[pos]["type"] = CellType.INTERCEPT if pos in intercept_cells else CellType.EMPTY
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


func set_intercept_cells(cells: Array[Vector2i]) -> void:
	for cell_pos in intercept_cells:
		if grid_data.has(cell_pos) and grid_data[cell_pos]["type"] == CellType.INTERCEPT:
			grid_data[cell_pos]["type"] = CellType.PATH
	intercept_cells.clear()
	for cell_pos in cells:
		if _is_valid_position(cell_pos):
			grid_data[cell_pos]["type"] = CellType.INTERCEPT
			intercept_cells.append(cell_pos)


func is_intercept_cell(pos: Vector2i) -> bool:
	return pos in intercept_cells


func set_core_cell(pos: Vector2i) -> void:
	if _is_valid_position(pos):
		grid_data[pos]["type"] = CellType.CORE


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
	var directions: Array[Vector2i] = [
		Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT
	]
	for direction: Vector2i in directions:
		var neighbor: Vector2i = pos + direction
		if _is_valid_position(neighbor):
			neighbors.append(neighbor)
	return neighbors


func _is_valid_position(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < grid_size.x and pos.y >= 0 and pos.y < grid_size.y
