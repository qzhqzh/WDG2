extends Node2D

## Main scene script - manages scene transitions and game initialization

var game_world_scene: PackedScene = preload("res://scenes/game/game_world.tscn")
var current_scene: Node = null

@onready var menu_root: Control = $MenuLayer/MenuRoot
@onready var start_button: Button = $MenuLayer/MenuRoot/Buttons/StartButton
@onready var archive_button: Button = $MenuLayer/MenuRoot/Buttons/ArchiveButton
@onready var quit_button: Button = $MenuLayer/MenuRoot/Buttons/QuitButton
@onready var story_archive_panel: Control = $MenuLayer/StoryArchivePanel
@onready var menu_buttons: VBoxContainer = $MenuLayer/MenuRoot/Buttons
@onready var menu_backdrop: TextureRect = $MenuLayer/MenuRoot/Backdrop
@onready var menu_decor: TextureRect = $MenuLayer/MenuRoot/Decor
@onready var current_era_label: Label = $MenuLayer/MenuRoot/CurrentEra
@onready var version_label: Label = $MenuLayer/MenuRoot/Version

var scenario_select_button: Button
var scenario_select_panel: Control
var scenario_card_buttons: Dictionary = {}


func _ready() -> void:
	GameFlow.state_changed.connect(_on_game_state_changed)
	GameFlow.game_over.connect(_on_game_over)
	ScenarioSystem.scenario_changed.connect(_on_scenario_changed)
	start_button.pressed.connect(start_new_game)
	archive_button.pressed.connect(story_archive_panel.show_archive)
	quit_button.pressed.connect(get_tree().quit)
	_build_scenario_picker()
	_apply_menu_theme()
	_apply_selected_scenario(ScenarioSystem.get_current_scenario())
	menu_root.visible = true
	story_archive_panel.visible = false


func _on_game_state_changed(old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	match new_state:
		GameFlow.GameState.MENU:
			_unload_game_world()
			menu_root.visible = true
		GameFlow.GameState.PREPARING:
			menu_root.visible = false
			story_archive_panel.visible = false
			if current_scene == null:
				_load_game_world()


func _on_game_over(victory: bool) -> void:
	# Handle game over state - show results
	if victory:
		print("Victory! All waves cleared!")
	else:
		print("Game Over! Core destroyed!")


func _load_game_world() -> void:
	if current_scene != null:
		return
	current_scene = game_world_scene.instantiate()
	add_child(current_scene)


func _unload_game_world() -> void:
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if scenario_select_panel != null and scenario_select_panel.visible:
			scenario_select_panel.visible = false
			get_viewport().set_input_as_handled()
			return
		if story_archive_panel.visible:
			return
		if GameFlow.current_state == GameFlow.GameState.MENU:
			get_tree().quit()
		else:
			GameFlow.toggle_pause()


func start_new_game() -> void:
	if scenario_select_panel != null:
		scenario_select_panel.visible = false
	EnemySystem.clear_all_enemies()
	BuildingSystem.reset()
	GridMapSystem.initialize_grid(GridMapSystem.grid_size.x, GridMapSystem.grid_size.y)
	ResourceSystem.reset_resources()
	WaveSystem.reset()
	RogueChoiceSystem.reset()
	CivilizationStageSystem.reset()
	ScenarioSystem.apply_current_playtest_rule()
	GameFlow.start_game()


func _apply_menu_theme() -> void:
	_style_menu_button(scenario_select_button, false)
	_style_menu_button(start_button, true)
	_style_menu_button(archive_button, false)
	_style_menu_button(quit_button, false)


func _style_menu_button(button: Button, primary: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#8b3020") if primary else Color("#171d19e8")
	normal.border_color = Color("#d4a84e") if primary else Color("#676047")
	normal.set_border_width_all(2 if primary else 1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 24.0
	var hover := normal.duplicate()
	hover.bg_color = Color("#ad4026") if primary else Color("#2b352c")
	hover.border_color = Color("#f0cb72") if primary else Color("#b38a47")
	var pressed := hover.duplicate()
	pressed.bg_color = Color("#713021") if primary else Color("#3a3424")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color("#fff0c7") if primary else Color("#ded5bd"))
	button.add_theme_color_override("font_hover_color", Color("#fff5d6"))
	button.add_theme_font_size_override("font_size", 22 if primary else 19)


func _build_scenario_picker() -> void:
	scenario_select_button = Button.new()
	scenario_select_button.name = "ScenarioSelectButton"
	scenario_select_button.custom_minimum_size = Vector2(400, 58)
	scenario_select_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	scenario_select_button.pressed.connect(_show_scenario_picker)
	menu_buttons.add_child(scenario_select_button)
	menu_buttons.move_child(scenario_select_button, 0)

	scenario_select_panel = Control.new()
	scenario_select_panel.name = "ScenarioSelectPanel"
	scenario_select_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scenario_select_panel.visible = false
	$MenuLayer.add_child(scenario_select_panel)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.018, 0.024, 0.021, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	scenario_select_panel.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -820.0
	panel.offset_top = -405.0
	panel.offset_right = 820.0
	panel.offset_bottom = 405.0
	scenario_select_panel.add_child(panel)
	_style_scenario_panel(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	margin.add_child(root_vbox)

	var header := HBoxContainer.new()
	root_vbox.add_child(header)
	var heading_stack := VBoxContainer.new()
	heading_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading_stack)
	var heading := Label.new()
	heading.text = "选择开发试映时层"
	heading.add_theme_color_override("font_color", Color("#efc66e"))
	heading.add_theme_font_size_override("font_size", 34)
	heading_stack.add_child(heading)
	var intro := Label.new()
	intro.text = "三段纵向切片用于验证画风、叙事与玩法；不等于正式跳过文明谱解锁顺序。"
	intro.add_theme_color_override("font_color", Color("#9eb0a7"))
	intro.add_theme_font_size_override("font_size", 17)
	heading_stack.add_child(intro)
	var close_button := Button.new()
	close_button.custom_minimum_size = Vector2(116, 50)
	close_button.text = "返回  Esc"
	close_button.pressed.connect(func() -> void: scenario_select_panel.visible = false)
	_style_scenario_close_button(close_button)
	header.add_child(close_button)

	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 18)
	root_vbox.add_child(cards)
	for scenario in ScenarioSystem.get_scenarios():
		var card := _create_scenario_card(scenario)
		cards.add_child(card)
		scenario_card_buttons[scenario.get("id", "")] = card

	var footer := Label.new()
	footer.text = "选中后主界面与战场会立即切换；人物、工造和时潮档案可在战斗中随时打开。"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_color_override("font_color", Color("#777e76"))
	footer.add_theme_font_size_override("font_size", 15)
	root_vbox.add_child(footer)


func _create_scenario_card(scenario: Dictionary) -> Button:
	var card := Button.new()
	card.toggle_mode = true
	card.custom_minimum_size = Vector2(505, 610)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.text = ""
	card.tooltip_text = scenario.get("objective", "")
	card.pressed.connect(_select_scenario.bind(str(scenario.get("id", ""))))
	_style_scenario_card(card)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	card.add_child(margin)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 9)
	margin.add_child(content)
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(0, 275)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var environment_path := str(scenario.get("environment_texture", ""))
	preview.texture = load(environment_path) as Texture2D if ResourceLoader.exists(environment_path) else null
	content.add_child(preview)
	var status := Label.new()
	status.text = str(scenario.get("development_status", "开发试映"))
	status.add_theme_color_override("font_color", Color(str(scenario.get("secondary_color", "#75a89d"))))
	status.add_theme_font_size_override("font_size", 14)
	content.add_child(status)
	var title := Label.new()
	title.text = str(scenario.get("title", "未命名时层"))
	title.add_theme_color_override("font_color", Color(str(scenario.get("accent_color", "#e1b964"))))
	title.add_theme_font_size_override("font_size", 29)
	content.add_child(title)
	var meta := Label.new()
	meta.text = "%s\n%s" % [scenario.get("location", "坐标未知"), scenario.get("era", "年代未知")]
	meta.add_theme_color_override("font_color", Color("#c8c1ac"))
	meta.add_theme_font_size_override("font_size", 16)
	content.add_child(meta)
	var tagline := Label.new()
	tagline.text = str(scenario.get("tagline", ""))
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tagline.add_theme_color_override("font_color", Color("#aaa99e"))
	tagline.add_theme_font_size_override("font_size", 17)
	content.add_child(tagline)
	var action := Label.new()
	action.text = "点击选为当前时层"
	action.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	action.add_theme_color_override("font_color", Color("#d0a452"))
	action.add_theme_font_size_override("font_size", 15)
	content.add_child(action)
	return card


func _show_scenario_picker() -> void:
	scenario_select_panel.visible = true
	_update_scenario_card_states()


func _select_scenario(scenario_id: String) -> void:
	if ScenarioSystem.select_scenario(scenario_id):
		_apply_selected_scenario(ScenarioSystem.get_current_scenario())
		scenario_select_panel.visible = false


func _on_scenario_changed(_scenario_id: String, scenario: Dictionary) -> void:
	_apply_selected_scenario(scenario)


func _apply_selected_scenario(scenario: Dictionary) -> void:
	if scenario.is_empty():
		return
	var environment_path := str(scenario.get("environment_texture", ""))
	if ResourceLoader.exists(environment_path):
		menu_backdrop.texture = load(environment_path)
	menu_backdrop.modulate = Color(0.72, 0.69, 0.61, 1.0)
	menu_decor.visible = false
	start_button.text = "进入：%s" % scenario.get("title", "当前时层")
	scenario_select_button.text = "选择时层  ·  %s" % scenario.get("title", "未命名")
	current_era_label.text = "当前试映：%s  ·  %s" % [scenario.get("title", "未命名"), scenario.get("location", "坐标未知")]
	version_label.text = "探索版本 · 3个可玩纵向切片 · 正式文明谱仍按故事顺序解锁"
	_update_scenario_card_states()


func _update_scenario_card_states() -> void:
	for scenario_id in scenario_card_buttons.keys():
		(scenario_card_buttons[scenario_id] as Button).button_pressed = scenario_id == ScenarioSystem.current_scenario_id


func _style_scenario_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0e1410fa")
	style.border_color = Color("#9b7435")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.68)
	style.shadow_size = 26
	panel.add_theme_stylebox_override("panel", style)


func _style_scenario_card(card: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#171d19")
	normal.border_color = Color("#3e463d")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(7)
	var hover := normal.duplicate()
	hover.bg_color = Color("#232e27")
	hover.border_color = Color("#8e7544")
	var pressed := hover.duplicate()
	pressed.bg_color = Color("#342e21")
	pressed.border_color = Color("#d5a64d")
	pressed.set_border_width_all(2)
	card.add_theme_stylebox_override("normal", normal)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", pressed)


func _style_scenario_close_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#242b25")
	normal.border_color = Color("#5e5b48")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	var hover := normal.duplicate()
	hover.bg_color = Color("#384239")
	hover.border_color = Color("#c29548")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", Color("#ddd2b8"))
