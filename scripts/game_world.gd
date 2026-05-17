extends Node2D

## Game world controller - coordinates gameplay systems during active game

@onready var building_container: Node2D = $BuildingContainer
@onready var enemy_container: Node2D = $EnemyContainer
@onready var core: Node2D = $CivilizationCore
@onready var hud: Control = $UILayer/HUD
@onready var rogue_choice_panel: Control = $UILayer/RogueChoicePanel
@onready var build_menu: Control = $UILayer/BuildMenu

var selected_building_id: String = ""
var is_placing_building: bool = false

## Default enemy path through the map (grid coordinates converted to world)
var default_path_points: Array[Vector2] = []


func _ready() -> void:
	_setup_path()
	_connect_signals()
	_initialize_systems()

	# Hide choice panel initially
	rogue_choice_panel.visible = false
	build_menu.visible = true

	# Start first wave preparation
	GameFlow.change_state(GameFlow.GameState.PREPARING)


func _setup_path() -> void:
	# Define a default enemy path from left to right across the map
	var path_grid_points: Array[Vector2i] = [
		Vector2i(0, 8), Vector2i(3, 8), Vector2i(6, 5),
		Vector2i(9, 5), Vector2i(12, 8), Vector2i(15, 8),
		Vector2i(18, 5), Vector2i(21, 5), Vector2i(24, 8),
		Vector2i(27, 8), Vector2i(29, 8)
	]

	# Convert to world positions and set path
	default_path_points.clear()
	for grid_pos in path_grid_points:
		default_path_points.append(GridMapSystem.grid_to_world(grid_pos))

	# Mark path cells on the grid
	GridMapSystem.set_path_cells(path_grid_points)
	EnemySystem.setup_path(default_path_points)

	# Set core position at end of path
	var core_grid_pos := Vector2i(29, 8)
	GridMapSystem.set_core_cell(core_grid_pos)
	core.position = GridMapSystem.grid_to_world(core_grid_pos)


func _connect_signals() -> void:
	GameFlow.state_changed.connect(_on_game_state_changed)
	GameFlow.wave_completed.connect(_on_wave_completed)
	WaveSystem.wave_completed.connect(_on_wave_system_completed)
	EnemySystem.enemy_reached_core.connect(_on_enemy_reached_core)
	EnemySystem.enemy_killed.connect(_on_enemy_killed)
	rogue_choice_panel.choice_selected.connect(_on_rogue_choice_selected)
	build_menu.building_selected.connect(_on_building_selected)


func _initialize_systems() -> void:
	EnemySystem.set_enemy_container(enemy_container)
	CombatSystem.activate()


func _on_game_state_changed(old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	match new_state:
		GameFlow.GameState.PREPARING:
			build_menu.visible = true
			rogue_choice_panel.visible = false
		GameFlow.GameState.WAVE_ACTIVE, GameFlow.GameState.BOSS:
			build_menu.visible = false
			rogue_choice_panel.visible = false
		GameFlow.GameState.WAVE_COMPLETE:
			_show_rogue_choices()


func _on_wave_completed(wave_num: int) -> void:
	CivilizationStageSystem.check_stage_upgrade(wave_num)


func _on_wave_system_completed(wave_num: int) -> void:
	GameFlow.complete_wave()


func _on_enemy_reached_core(enemy: Node2D, damage: int) -> void:
	core.take_damage(damage)


func _on_enemy_killed(enemy: Node2D, reward: Dictionary) -> void:
	# Give kill rewards
	for resource_type in reward.keys():
		ResourceSystem.add_resource(resource_type, reward[resource_type])


func _on_rogue_choice_selected(choice: Dictionary) -> void:
	RogueChoiceSystem.apply_choice(choice)
	rogue_choice_panel.visible = false
	GameFlow.advance_to_preparing()


func _on_building_selected(building_id: String) -> void:
	selected_building_id = building_id
	is_placing_building = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and is_placing_building:
			_try_place_building(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_placement()


func _try_place_building(world_pos: Vector2) -> void:
	var grid_pos := GridMapSystem.world_to_grid(world_pos)
	var building := BuildingSystem.place_building(selected_building_id, grid_pos)
	if building != null:
		building_container.add_child(building)
		is_placing_building = false
		selected_building_id = ""


func _cancel_placement() -> void:
	is_placing_building = false
	selected_building_id = ""


func _show_rogue_choices() -> void:
	var choices := RogueChoiceSystem.generate_choices(3)
	if choices.is_empty():
		GameFlow.advance_to_preparing()
		return
	rogue_choice_panel.show_choices(choices)
	rogue_choice_panel.visible = true


func start_next_wave() -> void:
	GameFlow.start_wave()
	WaveSystem.start_wave()
