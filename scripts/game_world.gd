extends Node2D

## Game world controller - coordinates gameplay systems during active game

@onready var building_container: Node2D = $BuildingContainer
@onready var enemy_container: Node2D = $EnemyContainer
@onready var core: Node2D = $CivilizationCore
@onready var hud: Control = $UILayer/HUD
@onready var rogue_choice_panel: Control = $UILayer/RogueChoicePanel
@onready var build_menu: Control = $UILayer/BuildMenu
@onready var placement_hint: Label = $UILayer/HUD/PlacementHint
@onready var stage_banner: PanelContainer = $UILayer/StageBanner
@onready var stage_banner_label: Label = $UILayer/StageBanner/Label

var selected_building_id: String = ""
var is_placing_building: bool = false
var hover_grid_pos: Vector2i = Vector2i(-1, -1)
var stage_banner_remaining: float = 0.0

## Default enemy path through the map (grid coordinates converted to world)
var default_path_points: Array[Vector2] = []


func _ready() -> void:
	_setup_path()
	_connect_signals()
	_initialize_systems()
	_initialize_civilization()
	queue_redraw()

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

	# Mark every traversed grid cell, not only waypoints, so ground buildings
	# cannot overlap the visible route.
	GridMapSystem.set_path_cells(_rasterize_path_cells(path_grid_points))
	GridMapSystem.set_intercept_cells([
		Vector2i(6, 5), Vector2i(12, 8), Vector2i(18, 5), Vector2i(24, 8)
	])
	EnemySystem.setup_path(default_path_points)

	# Set core position at end of path
	var core_grid_pos := Vector2i(29, 8)
	GridMapSystem.set_core_cell(core_grid_pos)
	core.position = GridMapSystem.grid_to_world(core_grid_pos)


func _rasterize_path_cells(waypoints: Array[Vector2i]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for index in range(waypoints.size() - 1):
		var start := waypoints[index]
		var end := waypoints[index + 1]
		var steps := maxi(absi(end.x - start.x), absi(end.y - start.y))
		for step in range(steps + 1):
			var progress := float(step) / float(steps) if steps > 0 else 0.0
			var cell := Vector2i(
				roundi(lerpf(start.x, end.x, progress)),
				roundi(lerpf(start.y, end.y, progress))
			)
			if cell not in cells:
				cells.append(cell)
	return cells


func _connect_signals() -> void:
	GameFlow.state_changed.connect(_on_game_state_changed)
	GameFlow.wave_completed.connect(_on_wave_completed)
	WaveSystem.wave_completed.connect(_on_wave_system_completed)
	EnemySystem.enemy_reached_core.connect(_on_enemy_reached_core)
	EnemySystem.enemy_killed.connect(_on_enemy_killed)
	rogue_choice_panel.choice_selected.connect(_on_rogue_choice_selected)
	build_menu.building_selected.connect(_on_building_selected)
	hud.ability_requested.connect(_on_ability_requested)
	CombatSystem.damage_dealt.connect(_on_damage_dealt)
	CivilizationStageSystem.stage_changed.connect(_on_stage_changed)


func _initialize_systems() -> void:
	EnemySystem.set_enemy_container(enemy_container)
	CombatSystem.activate()
	_style_world_ui()


func _initialize_civilization() -> void:
	var civilization := RunSession.get_civilization()
	core.max_health = civilization.get("core_health", 500)
	core.current_health = core.max_health
	core.health_changed.emit(core.current_health, core.max_health)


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
	var reward: Dictionary = WaveSystem.get_current_wave_config().get("reward_resources", {})
	ResourceSystem.add_wave_reward(reward)
	GameFlow.complete_wave()


func _on_enemy_reached_core(enemy: Node2D, damage: int) -> void:
	core.take_damage(damage)


func _on_enemy_killed(enemy: Node2D, reward: Dictionary) -> void:
	RunSession.defeated_enemies += 1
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
	var config := ConfigSystem.get_building_config(building_id)
	var placement := "琥珀圆环" if config.get("placement", "GROUND") == "INTERCEPT" else "空地"
	placement_hint.text = "正在放置：%s  ·  点击%s  ·  右键取消" % [
		config.get("name", building_id), placement
	]
	placement_hint.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and is_placing_building:
			_try_place_building(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_placement()


func _process(delta: float) -> void:
	if stage_banner_remaining > 0.0:
		stage_banner_remaining -= delta
		if stage_banner_remaining <= 0.0:
			stage_banner.visible = false
	if not is_placing_building:
		return
	var next_hover := GridMapSystem.world_to_grid(get_global_mouse_position())
	if next_hover != hover_grid_pos:
		hover_grid_pos = next_hover
		queue_redraw()


func _try_place_building(world_pos: Vector2) -> void:
	var grid_pos := GridMapSystem.world_to_grid(world_pos)
	var building: Node2D = BuildingSystem.place_building(selected_building_id, grid_pos)
	if building != null:
		building_container.add_child(building)
		is_placing_building = false
		selected_building_id = ""
		placement_hint.visible = false
		queue_redraw()


func _cancel_placement() -> void:
	is_placing_building = false
	selected_building_id = ""
	placement_hint.visible = false
	queue_redraw()


func _show_rogue_choices() -> void:
	var choices := RogueChoiceSystem.generate_choices(
		WaveSystem.get_reward_choices_count()
	)
	if choices.is_empty():
		GameFlow.advance_to_preparing()
		return
	rogue_choice_panel.show_choices(choices)
	rogue_choice_panel.visible = true


func _on_ability_requested() -> void:
	if not GameFlow.is_gameplay_active() or not RunSession.consume_ability():
		return
	var ability: Dictionary = RunSession.get_civilization().get("ability", {})
	EffectSystem.apply_effects(ability.get("effects", []))
	hud.refresh_ability()


func _on_damage_dealt(source: Node2D, target: Node2D, _amount: int) -> void:
	if source == null or target == null or not is_instance_valid(target):
		return
	var tracer := Line2D.new()
	tracer.width = 3.0
	tracer.default_color = Color("#E9A83A")
	tracer.points = PackedVector2Array([source.global_position, target.global_position])
	add_child(tracer)
	if SettingsSystem.reduced_motion:
		await get_tree().create_timer(0.05).timeout
		tracer.queue_free()
		return
	var tween := create_tween()
	tween.tween_property(tracer, "modulate:a", 0.0, 0.16)
	tween.tween_callback(tracer.queue_free)


func _on_stage_changed(_new_stage: int, stage_name: String) -> void:
	var names := {"Town": "城镇", "City": "城市"}
	stage_banner_label.text = "文明跃迁  ·  %s阶段\n新的构筑已进入选择池" % names.get(stage_name, stage_name)
	stage_banner.modulate.a = 1.0
	stage_banner.visible = true
	if SettingsSystem.reduced_motion:
		stage_banner_remaining = 1.6
		return
	var tween := create_tween()
	tween.tween_interval(2.0)
	tween.tween_property(stage_banner, "modulate:a", 0.0, 0.35)
	tween.tween_callback(func(): stage_banner.visible = false)


func _style_world_ui() -> void:
	placement_hint.add_theme_color_override("font_color", Color("#F2E9DC"))
	placement_hint.add_theme_font_size_override("font_size", 16)
	var banner_style := StyleBoxFlat.new()
	banner_style.bg_color = Color(0.09, 0.07, 0.055, 0.98)
	banner_style.border_color = Color("#E9A83A")
	banner_style.set_border_width_all(1)
	banner_style.corner_radius_top_left = 4
	banner_style.corner_radius_top_right = 4
	banner_style.corner_radius_bottom_left = 4
	banner_style.corner_radius_bottom_right = 4
	stage_banner.add_theme_stylebox_override("panel", banner_style)
	stage_banner_label.add_theme_color_override("font_color", Color("#F2E9DC"))
	stage_banner_label.add_theme_font_size_override("font_size", 22)


func start_next_wave() -> void:
	GameFlow.start_wave()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1920, 1080)), Color("#110E0B"))
	for x in range(0, 1921, GridMapSystem.cell_size):
		draw_line(Vector2(x, 0), Vector2(x, 1080), Color(0.22, 0.19, 0.16, 0.22), 1.0)
	for y in range(0, 1081, GridMapSystem.cell_size):
		draw_line(Vector2(0, y), Vector2(1920, y), Color(0.22, 0.19, 0.16, 0.22), 1.0)
	if default_path_points.size() > 1:
		draw_polyline(PackedVector2Array(default_path_points), Color("#4A3B2D"), 44.0, true)
		draw_polyline(PackedVector2Array(default_path_points), Color("#8E6A38"), 3.0, true)
	for cell in GridMapSystem.intercept_cells:
		var position := GridMapSystem.grid_to_world(cell)
		draw_circle(position, 23.0, Color(0.91, 0.66, 0.23, 0.18))
		draw_arc(position, 25.0, 0.0, TAU, 24, Color("#E9A83A"), 2.0)
	draw_circle(core.position, 38.0, Color("#57B8C9"))
	draw_circle(core.position, 28.0, Color("#211B16"))
	if is_placing_building:
		var config := ConfigSystem.get_building_config(selected_building_id)
		var can_place := BuildingSystem.can_place_building(selected_building_id, hover_grid_pos)
		var position := GridMapSystem.grid_to_world(hover_grid_pos)
		var color := Color(0.4, 0.71, 0.47, 0.5) if can_place else Color(0.84, 0.36, 0.29, 0.5)
		if config.get("placement", "GROUND") == "INTERCEPT":
			draw_circle(position, 27.0, color)
		else:
			draw_rect(Rect2(position - Vector2(28, 28), Vector2(56, 56)), color)
