extends Node

var main_scene: PackedScene = preload("res://scenes/main/main.tscn")


func _ready() -> void:
	var main := main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	main.start_new_game("primitive", 20260729)
	await get_tree().process_frame
	await get_tree().process_frame

	var world = main.current_scene
	_place(world, "WoodWall", Vector2i(6, 5))
	_place(world, "WatchTower", Vector2i(8, 4))
	_place(world, "WatchTower", Vector2i(10, 7))
	GameFlow.start_wave()


func _place(world: Node, building_id: String, grid_pos: Vector2i) -> void:
	var building := BuildingSystem.place_building(building_id, grid_pos)
	if building != null:
		world.building_container.add_child(building)
