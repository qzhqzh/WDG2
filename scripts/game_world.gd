extends Node2D

## Game world controller - coordinates gameplay systems during active game

const TERRAIN_TEXTURE: Texture2D = preload("res://assets/textures/terrain/scroll-earth-v1.png")
const ROAD_TEXTURE: Texture2D = preload("res://assets/textures/terrain/scroll-road-rammed-earth-v1.png")
const PROJECTILE_SCRIPT: Script = preload("res://scripts/entities/attack_projectile.gd")
const SPAWN_RIFT_SCRIPT: Script = preload("res://scripts/entities/spawn_rift.gd")

const CORE_FOOTPRINT: Array[Vector2i] = [
	Vector2i(27, 7), Vector2i(28, 7),
	Vector2i(27, 8), Vector2i(28, 8),
]

@onready var building_container: Node2D = $BuildingContainer
@onready var enemy_container: Node2D = $EnemyContainer
@onready var core: Node2D = $CivilizationCore
@onready var hud: Control = $UILayer/HUD
@onready var rogue_choice_panel: Control = $UILayer/RogueChoicePanel
@onready var build_menu: Control = $UILayer/BuildMenu
@onready var placement_label: Label = $UILayer/PlacementLabel
@onready var tutorial_label: Label = $UILayer/TutorialLabel
@onready var result_overlay: Control = $UILayer/ResultOverlay
@onready var result_title: Label = $UILayer/ResultOverlay/CenterContainer/PanelContainer/VBoxContainer/Title
@onready var result_summary: Label = $UILayer/ResultOverlay/CenterContainer/PanelContainer/VBoxContainer/Summary
@onready var restart_button: Button = $UILayer/ResultOverlay/CenterContainer/PanelContainer/VBoxContainer/RestartButton
@onready var environment_decor: Node2D = $EnvironmentDecor
@onready var entity_dossier_panel: Control = $UILayer/EntityDossierPanel

var selected_building_id: String = ""
var is_placing_building: bool = false
var hover_grid_pos: Vector2i = Vector2i(-1, -1)
var scenario: Dictionary = {}
var environment_texture: Texture2D
var road_width: float = 112.0
var road_tint: Color = Color(0.88, 0.82, 0.68, 0.98)
var spawn_rift: Node2D

## Default enemy path through the map (grid coordinates converted to world)
var default_path_points: Array[Vector2] = []


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	_load_scenario_profile()
	_setup_path()
	_setup_road_visual()
	_setup_spawn_rift()
	_connect_signals()
	_initialize_systems()
	restart_button.pressed.connect(_on_restart_pressed)
	if hud.has_signal("dossier_requested"):
		hud.dossier_requested.connect(entity_dossier_panel.show_archive)

	# Hide choice panel initially
	rogue_choice_panel.visible = false
	build_menu.visible = true
	result_overlay.visible = false
	placement_label.visible = false

	# Start first wave preparation
	GameFlow.change_state(GameFlow.GameState.PREPARING)


func _load_scenario_profile() -> void:
	scenario = ScenarioSystem.get_current_scenario()
	var environment_path := str(scenario.get("environment_texture", ""))
	environment_texture = load(environment_path) as Texture2D if ResourceLoader.exists(environment_path) else TERRAIN_TEXTURE
	road_width = float(scenario.get("road_width", 112.0))
	road_tint = Color(str(scenario.get("road_tint", "#c8b081")))
	environment_decor.visible = bool(scenario.get("use_legacy_decor", false))
	_apply_core_visual()
	_configure_tutorial_card()
	if hud.has_method("apply_scenario"):
		hud.apply_scenario(scenario)
	if build_menu.has_method("apply_scenario"):
		build_menu.apply_scenario(scenario)


func _apply_core_visual() -> void:
	var core_sprite := core.get_node_or_null("Sprite") as Sprite2D
	if core_sprite == null:
		return
	var texture_path := str(scenario.get("core_texture", ""))
	if not texture_path.is_empty() and ResourceLoader.exists(texture_path):
		core_sprite.texture = load(texture_path) as Texture2D
	var visual_scale := float(scenario.get("core_scale", 0.18))
	core_sprite.scale = Vector2.ONE * visual_scale


func _configure_tutorial_card() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.055, 0.05, 0.9)
	style.border_color = Color(road_tint, 0.58)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	tutorial_label.add_theme_stylebox_override("normal", style)
	tutorial_label.text = "卷首提示｜%s\n左键选择工造并放置；点击场上单位或“卷内档案”可查阅实时数据与史实边界" % str(scenario.get("tagline", "先建立防线，再迎击时潮"))


func _setup_path() -> void:
	var path_waypoints: Array[Vector2] = []
	for point in scenario.get("path_waypoints", []):
		if point is Array and point.size() >= 2:
			path_waypoints.append(Vector2(float(point[0]), float(point[1])))
	if path_waypoints.size() < 2:
		path_waypoints.assign([
			Vector2(-0.4, 8.7), Vector2(2.7, 8.2), Vector2(5.7, 5.4),
			Vector2(8.9, 5.1), Vector2(11.7, 7.6), Vector2(14.6, 7.8),
			Vector2(17.1, 5.6), Vector2(20.4, 5.9), Vector2(23.9, 6.4),
			Vector2(27.6, 7.4),
		])

	var control_points: Array[Vector2] = []
	for grid_pos in path_waypoints:
		control_points.append(grid_pos * GridMapSystem.cell_size + Vector2.ONE * GridMapSystem.cell_size * 0.5)
	var core_position := Vector2(28.0 * GridMapSystem.cell_size, 8.0 * GridMapSystem.cell_size)
	control_points[-1] = core_position
	default_path_points = _build_smooth_path(control_points, 12)

	GridMapSystem.set_path_cells(_path_cells_from_world_points(default_path_points))
	GridMapSystem.set_path_world_points(default_path_points)
	GridMapSystem.set_core_cells(CORE_FOOTPRINT)
	EnemySystem.setup_path(default_path_points)

	core.position = core_position
	queue_redraw()


func _build_smooth_path(control_points: Array[Vector2], samples_per_segment: int) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for index in range(control_points.size() - 1):
		var p0 := control_points[maxi(index - 1, 0)]
		var p1 := control_points[index]
		var p2 := control_points[index + 1]
		var p3 := control_points[mini(index + 2, control_points.size() - 1)]
		for sample in range(samples_per_segment):
			var t := float(sample) / float(samples_per_segment)
			var t2 := t * t
			var t3 := t2 * t
			result.append(0.5 * (
				2.0 * p1 + (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			))
	result.append(control_points[-1])
	return result


func _path_cells_from_world_points(world_points: Array[Vector2]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for world_point in world_points:
		var cell := GridMapSystem.world_to_grid(world_point)
		if cell not in result:
			result.append(cell)
	return result


func _setup_road_visual() -> void:
	var road_shadow := Line2D.new()
	road_shadow.name = "RoadBedShadow"
	road_shadow.points = PackedVector2Array(default_path_points)
	road_shadow.width = road_width + 6.0
	road_shadow.default_color = Color(0.16, 0.13, 0.09, 0.16)
	road_shadow.joint_mode = Line2D.LINE_JOINT_ROUND
	road_shadow.begin_cap_mode = Line2D.LINE_CAP_ROUND
	road_shadow.end_cap_mode = Line2D.LINE_CAP_ROUND
	road_shadow.antialiased = true
	add_child(road_shadow)
	move_child(road_shadow, 0)

	var road_surface := Line2D.new()
	road_surface.name = "RammedEarthRoad"
	road_surface.points = PackedVector2Array(default_path_points)
	road_surface.width = road_width
	road_surface.texture = ROAD_TEXTURE
	road_surface.texture_mode = Line2D.LINE_TEXTURE_TILE
	road_surface.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# Some generated transparent previews contain a baked light checker matte.
	# Key only near-white, near-neutral pixels at render time so the painted
	# vegetation and ochre road remain intact without a pale rectangular halo.
	var matte_shader := Shader.new()
	matte_shader.code = """
		shader_type canvas_item;
		uniform vec4 road_tint : source_color = vec4(1.0);
		void fragment() {
			vec4 tex = texture(TEXTURE, UV);
			float high_channel = max(tex.r, max(tex.g, tex.b));
			float low_channel = min(tex.r, min(tex.g, tex.b));
			float neutral = 1.0 - smoothstep(0.02, 0.09, high_channel - low_channel);
			float bright = smoothstep(0.83, 0.91, dot(tex.rgb, vec3(0.299, 0.587, 0.114)));
			tex.a *= 1.0 - neutral * bright;
			// Lift the hand-painted earth texture before tinting. Previously the
			// CanvasItem color path effectively crushed the mid-tones on bright maps.
			tex.rgb = pow(tex.rgb, vec3(0.78));
			COLOR = vec4(tex.rgb * road_tint.rgb, tex.a * road_tint.a);
		}
	"""
	var matte_material := ShaderMaterial.new()
	matte_material.shader = matte_shader
	matte_material.set_shader_parameter("road_tint", road_tint)
	road_surface.material = matte_material
	road_surface.joint_mode = Line2D.LINE_JOINT_ROUND
	road_surface.begin_cap_mode = Line2D.LINE_CAP_ROUND
	road_surface.end_cap_mode = Line2D.LINE_CAP_ROUND
	road_surface.antialiased = true
	add_child(road_surface)
	move_child(road_surface, 1)


func _setup_spawn_rift() -> void:
	var rift_profile := ScenarioSystem.get_rift_profile()
	if rift_profile.is_empty() or default_path_points.is_empty():
		return
	spawn_rift = SPAWN_RIFT_SCRIPT.new()
	spawn_rift.name = "SpawnRift"
	add_child(spawn_rift)
	# Draw after the road but before enemies so units visibly emerge through the
	# aperture instead of sliding on top of a background decal.
	move_child(spawn_rift, enemy_container.get_index())
	spawn_rift.configure(rift_profile, default_path_points[0])


func _connect_signals() -> void:
	GameFlow.state_changed.connect(_on_game_state_changed)
	GameFlow.wave_completed.connect(_on_wave_completed)
	WaveSystem.wave_completed.connect(_on_wave_system_completed)
	WaveSystem.enemy_spawn_requested.connect(_on_enemy_spawn_requested)
	EnemySystem.enemy_reached_core.connect(_on_enemy_reached_core)
	EnemySystem.enemy_killed.connect(_on_enemy_killed)
	EnemySystem.enemy_spawned.connect(_on_enemy_spawned)
	rogue_choice_panel.choice_selected.connect(_on_rogue_choice_selected)
	build_menu.building_selected.connect(_on_building_selected)


func _initialize_systems() -> void:
	EnemySystem.set_enemy_container(enemy_container)
	CombatSystem.activate()
	CombatSystem.damage_dealt.connect(_on_damage_dealt)
	CombatSystem.projectile_requested.connect(_on_projectile_requested)


func _process(_delta: float) -> void:
	if not is_placing_building:
		return
	var new_hover: Vector2i = GridMapSystem.world_to_grid(get_global_mouse_position())
	if new_hover != hover_grid_pos:
		hover_grid_pos = new_hover
		queue_redraw()


func _draw() -> void:
	var map_rect := Rect2(Vector2.ZERO, Vector2(GridMapSystem.grid_size) * GridMapSystem.cell_size)
	var viewport_size := get_viewport_rect().size
	var fill_size := Vector2(
		maxf(map_rect.size.x, viewport_size.x + 128.0),
		maxf(map_rect.size.y, viewport_size.y + 96.0)
	)
	var fill_rect := Rect2(Vector2.ZERO, fill_size)
	draw_rect(fill_rect, Color("#554c36"), true)
	if environment_texture != null:
		draw_texture_rect(environment_texture, fill_rect, false, Color.WHITE)
	else:
		draw_texture_rect(TERRAIN_TEXTURE, fill_rect, true, Color(0.76, 0.72, 0.57, 1.0))

	# Ink-wash edge treatment turns the rectangular board into a scroll-world stage.
	draw_rect(Rect2(0, 0, fill_rect.size.x, 54), Color(0.06, 0.065, 0.055, 0.34), true)
	draw_rect(Rect2(0, fill_rect.size.y - 70, fill_rect.size.x, 70), Color(0.06, 0.065, 0.055, 0.42), true)
	draw_rect(Rect2(0, 0, 34, fill_rect.size.y), Color(0.06, 0.065, 0.055, 0.3), true)
	draw_rect(Rect2(fill_rect.size.x - 34, 0, 34, fill_rect.size.y), Color(0.06, 0.065, 0.055, 0.3), true)

	if default_path_points.size() > 1:
		_draw_roadside_details()

	# Civilization aura marks the objective and the end of the enemy route.
	draw_circle(core.position, 96.0, Color(0.89, 0.66, 0.23, 0.12))
	draw_arc(core.position, 96.0, 0.0, TAU, 64, Color(0.89, 0.66, 0.23, 0.55), 2.0, true)

	if is_placing_building and hover_grid_pos.x >= 0:
		var valid: bool = BuildingSystem.is_valid_placement_cell(selected_building_id, hover_grid_pos)
		var hover_rect := Rect2(
			Vector2(hover_grid_pos) * GridMapSystem.cell_size + Vector2.ONE * 3.0,
			Vector2.ONE * (GridMapSystem.cell_size - 6.0)
		)
		var hover_color := Color(0.9, 0.66, 0.23, 0.46) if valid else Color(0.72, 0.18, 0.16, 0.46)
		draw_rect(hover_rect, hover_color, true)
		draw_rect(hover_rect, hover_color.lightened(0.25), false, 2.0)


func _draw_roadside_details() -> void:
	# Sparse stones and grass strokes visually stitch the road into the terrain.
	for index in range(6, default_path_points.size() - 4, 9):
		var previous := default_path_points[index - 1]
		var next := default_path_points[index + 1]
		var direction := (next - previous).normalized()
		var normal := Vector2(-direction.y, direction.x)
		var side := -1.0 if index % 2 == 0 else 1.0
		var anchor := default_path_points[index] + normal * side * (46.0 + float(index % 3) * 5.0)
		draw_circle(anchor, 4.0 + float(index % 4), Color(0.24, 0.22, 0.14, 0.62))
		draw_circle(anchor + direction * 9.0, 2.5, Color(0.42, 0.38, 0.22, 0.52))
		for blade in range(3):
			var root := anchor + direction * float(blade * 4 - 4)
			draw_line(root, root - normal * side * (8.0 + blade * 2.0), Color(0.32, 0.34, 0.18, 0.62), 1.5, true)


func _on_game_state_changed(old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	match new_state:
		GameFlow.GameState.PREPARING:
			build_menu.visible = true
			tutorial_label.visible = true
			rogue_choice_panel.visible = false
			result_overlay.visible = false
			if spawn_rift != null:
				spawn_rift.settle()
		GameFlow.GameState.WAVE_ACTIVE, GameFlow.GameState.BOSS:
			build_menu.visible = false
			tutorial_label.visible = false
			rogue_choice_panel.visible = false
			_cancel_placement()
			if spawn_rift != null:
				spawn_rift.play_wave_charge()
		GameFlow.GameState.WAVE_COMPLETE:
			tutorial_label.visible = false
			if spawn_rift != null:
				spawn_rift.settle()
			_show_rogue_choices()
		GameFlow.GameState.GAME_OVER:
			tutorial_label.visible = false
			if spawn_rift != null:
				spawn_rift.settle()
			_show_result(false)
		GameFlow.GameState.VICTORY:
			tutorial_label.visible = false
			if spawn_rift != null:
				spawn_rift.settle()
			_show_result(true)


func _on_wave_completed(wave_num: int) -> void:
	CivilizationStageSystem.check_stage_upgrade(wave_num)


func _on_wave_system_completed(wave_num: int) -> void:
	if spawn_rift != null:
		spawn_rift.settle()
	var wave_config: Dictionary = WaveSystem.get_wave_config(wave_num)
	ResourceSystem.add_wave_reward(wave_config.get("reward_resources", {}))
	GameFlow.complete_wave()


func _on_enemy_reached_core(enemy: Node2D, damage: int) -> void:
	core.take_damage(damage)


func _on_enemy_killed(enemy: Node2D, reward: Dictionary) -> void:
	# Give kill rewards
	for resource_type in reward.keys():
		ResourceSystem.add_resource(resource_type, reward[resource_type])


func _on_enemy_spawn_requested(enemy_id: String) -> void:
	if spawn_rift != null:
		spawn_rift.play_spawn_pulse(enemy_id)


func _on_enemy_spawned(enemy: Node2D) -> void:
	if enemy != null and enemy.has_method("play_spawn_reveal"):
		enemy.play_spawn_reveal()


func _on_rogue_choice_selected(choice: Dictionary) -> void:
	RogueChoiceSystem.apply_choice(choice)
	rogue_choice_panel.visible = false
	GameFlow.advance_to_preparing()


func _on_building_selected(building_id: String) -> void:
	selected_building_id = building_id
	is_placing_building = true
	var terrain_hint := "仅道路" if BuildingSystem.is_road_building(building_id) else "道路外"
	placement_label.text = "放置：%s  ·  %s  ·  左键确认  ·  右键取消" % [build_menu.get_building_display_name(building_id), terrain_hint]
	placement_label.visible = true
	tutorial_label.visible = false
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and is_placing_building:
			_try_place_building(get_global_mouse_position())
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_inspect_at(get_global_mouse_position())
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_placement()


func _inspect_at(world_position: Vector2) -> void:
	var nearest_enemy: Node2D = null
	var nearest_enemy_distance := 46.0
	for enemy in EnemySystem.active_enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var distance := world_position.distance_to(enemy.global_position)
		if distance < nearest_enemy_distance:
			nearest_enemy = enemy
			nearest_enemy_distance = distance
	if nearest_enemy != null:
		entity_dossier_panel.show_enemy(nearest_enemy)
		return

	var nearest_building: Node2D = null
	var nearest_building_distance := 56.0
	for building in BuildingSystem.active_buildings:
		if building == null or not is_instance_valid(building):
			continue
		var distance := world_position.distance_to(building.global_position)
		if distance < nearest_building_distance:
			nearest_building = building
			nearest_building_distance = distance
	if nearest_building != null:
		entity_dossier_panel.show_building(nearest_building)
		return

	if world_position.distance_to(core.global_position) <= 112.0:
		entity_dossier_panel.show_core(core)
		return

	if spawn_rift != null:
		var inspection_center: Vector2 = spawn_rift.get_inspection_center()
		var inspection_radius: float = spawn_rift.get_inspection_radius()
		if world_position.distance_to(inspection_center) <= inspection_radius:
			entity_dossier_panel.show_rift(spawn_rift)


func _try_place_building(world_pos: Vector2) -> void:
	var grid_pos := GridMapSystem.world_to_grid(world_pos)
	var building := BuildingSystem.place_building(selected_building_id, grid_pos)
	if building != null:
		building_container.add_child(building)
		is_placing_building = false
		selected_building_id = ""
		placement_label.visible = false
		tutorial_label.visible = GameFlow.current_state == GameFlow.GameState.PREPARING
		queue_redraw()


func _cancel_placement() -> void:
	is_placing_building = false
	selected_building_id = ""
	hover_grid_pos = Vector2i(-1, -1)
	placement_label.visible = false
	tutorial_label.visible = GameFlow.current_state == GameFlow.GameState.PREPARING
	queue_redraw()


func _show_rogue_choices() -> void:
	var choices := RogueChoiceSystem.generate_choices(3)
	if choices.is_empty():
		GameFlow.advance_to_preparing()
		return
	rogue_choice_panel.show_choices(choices)
	rogue_choice_panel.visible = true


func start_next_wave() -> void:
	GameFlow.start_wave()


func _on_damage_dealt(source: Node2D, target: Node2D, _amount: int) -> void:
	if target == null or not is_instance_valid(target):
		return
	AudioDirector.play_world_sfx(&"enemy_hit", target.global_position, -7.0)
	_spawn_hit_feedback(target.global_position, _amount)


func _on_projectile_requested(source: Node2D, target: Node2D, amount: int, projectile_kind: String) -> void:
	if source == null or target == null or not is_instance_valid(source) or not is_instance_valid(target):
		return
	var launch_cue: StringName = &"stone_launch" if projectile_kind == "stone" else &"arrow_release"
	AudioDirector.play_world_sfx(launch_cue, source.global_position, -4.0 if projectile_kind == "arrow" else -1.5)
	var projectile: Node2D = PROJECTILE_SCRIPT.new()
	projectile.setup(source, target, amount, projectile_kind)
	add_child(projectile)


func _spawn_hit_feedback(hit_position: Vector2, amount: int) -> void:
	var damage_label := Label.new()
	damage_label.text = "-%d" % amount
	damage_label.position = hit_position + Vector2(-18, -66)
	damage_label.z_index = 30
	damage_label.add_theme_color_override("font_color", Color("#fff4bd"))
	damage_label.add_theme_color_override("font_outline_color", Color("#5d160e"))
	damage_label.add_theme_constant_override("outline_size", 6)
	damage_label.add_theme_font_size_override("font_size", 24)
	add_child(damage_label)
	var label_tween := create_tween().set_parallel(true)
	label_tween.tween_property(damage_label, "position:y", damage_label.position.y - 32.0, 0.72)
	label_tween.tween_property(damage_label, "modulate:a", 0.0, 0.42).set_delay(0.34)
	label_tween.chain().tween_callback(damage_label.queue_free)

	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var spark := Line2D.new()
		var direction := Vector2.from_angle(angle)
		spark.width = 3.0
		spark.default_color = Color("#f2c35d")
		spark.points = PackedVector2Array([hit_position + direction * 5.0, hit_position + direction * 16.0])
		spark.z_index = 29
		add_child(spark)
		var spark_tween := create_tween()
		spark_tween.tween_property(spark, "modulate:a", 0.0, 0.28)
		spark_tween.tween_callback(spark.queue_free)


func _show_result(victory: bool) -> void:
	_cancel_placement()
	build_menu.visible = false
	rogue_choice_panel.visible = false
	result_title.text = "文明延续" if victory else "文明核心失守"
	result_summary.text = (
		"《%s》已通过全部 %d 次时潮校验。\n%s" % [scenario.get("title", "本时层"), WaveSystem.max_waves, scenario.get("tagline", "")]
		if victory
		else "《%s》的防线坚持到第 %d 波。调整建筑位置与构筑后再试一次。" % [scenario.get("title", "本时层"), WaveSystem.current_wave]
	)
	result_overlay.visible = true


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
