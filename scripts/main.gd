extends Node2D

## Root shell: owns product-level screens and loads/unloads the gameplay world.

const COLOR_BG := Color("#110E0B")
const COLOR_SURFACE := Color("#211B16")
const COLOR_SURFACE_ALT := Color("#302720")
const COLOR_ACCENT := Color("#E9A83A")
const COLOR_INFO := Color("#57B8C9")
const COLOR_SUCCESS := Color("#66B477")
const COLOR_DANGER := Color("#D65D4A")
const COLOR_TEXT := Color("#F2E9DC")
const COLOR_MUTED := Color("#B6A898")

var game_world_scene: PackedScene = preload("res://scenes/game/game_world.tscn")
var current_scene: Node = null
var ui_root: Control
var shell_background: ColorRect
var screens: Dictionary = {}
var result_title: Label
var result_summary: Label
var settings_panel: Control
var _last_result: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_product_shell()
	GameFlow.state_changed.connect(_on_game_state_changed)
	GameFlow.game_over.connect(_on_game_over)
	GameFlow.pause_changed.connect(_on_pause_changed)
	GameFlow.change_state(GameFlow.GameState.MENU)
	_show_screen("menu")


func _build_product_shell() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)

	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.theme = _create_theme()
	layer.add_child(ui_root)

	shell_background = ColorRect.new()
	shell_background.color = COLOR_BG
	shell_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(shell_background)

	_build_menu_screen()
	_build_civilization_screen()
	_build_result_screen()
	_build_pause_screen()
	_build_settings_panel()


func _build_menu_screen() -> void:
	var screen := _make_screen("menu")

	var accent_bar := ColorRect.new()
	accent_bar.color = COLOR_ACCENT
	accent_bar.anchor_left = 0.0
	accent_bar.anchor_top = 0.0
	accent_bar.anchor_right = 0.012
	accent_bar.anchor_bottom = 1.0
	screen.add_child(accent_bar)

	var panel := _make_panel(screen, 0.075, 0.13, 0.46, 0.88)
	var content := _make_vbox(panel, 38)

	var kicker := _make_label("万代城试炼  /  SINGLE-PLAYER ROGUELITE", 15, COLOR_ACCENT)
	content.add_child(kicker)
	var title := _make_label(ConfigSystem.get_text("game.title", "万代城：文明防线"), 46, COLOR_TEXT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(title)
	var rule := HSeparator.new()
	content.add_child(rule)
	var description := _make_label(
		"用有限资源建立防线，在十波试炼中完成一次文明跃迁。\n每个选择都会改变接下来的防守方式。",
		20,
		COLOR_MUTED
	)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(description)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)

	var start_button := _make_button("进入试炼", true)
	start_button.pressed.connect(
		func(): GameFlow.change_state(GameFlow.GameState.CIVILIZATION_SELECT)
	)
	content.add_child(start_button)
	var settings_button := _make_button("设置", false)
	settings_button.pressed.connect(func(): settings_panel.visible = true)
	content.add_child(settings_button)
	var exit_button := _make_button("退出", false)
	exit_button.pressed.connect(func(): get_tree().quit())
	content.add_child(exit_button)

	if ConfigSystem.has_blocking_errors():
		start_button.disabled = true
		var error_label := _make_label(
			"内容配置存在阻断错误：\n" + "\n".join(ConfigSystem.validation_errors),
			15,
			COLOR_DANGER
		)
		error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(error_label)

	var insight := _make_panel(screen, 0.55, 0.2, 0.91, 0.8, COLOR_SURFACE_ALT)
	var insight_content := _make_vbox(insight, 34)
	insight_content.add_child(_make_label("一次完整试炼", 16, COLOR_INFO))
	insight_content.add_child(_make_label("10 波", 44, COLOR_TEXT))
	insight_content.add_child(
		_make_label("4 个离散拦截位\n2 次 Boss 检验\n1 次文明跃迁", 23, COLOR_MUTED)
	)
	var note := _make_label(
		"占位素材版本\n规则、路径与内容接口可完整验收", 16, COLOR_ACCENT
	)
	note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	insight_content.add_child(note)


func _build_civilization_screen() -> void:
	var screen := _make_screen("civilization")
	var header := _make_panel(screen, 0.06, 0.07, 0.94, 0.2)
	var header_box := _make_hbox(header, 28)
	var back_button := _make_button("← 返回", false)
	back_button.custom_minimum_size = Vector2(150, 52)
	back_button.pressed.connect(func(): GameFlow.change_state(GameFlow.GameState.MENU))
	header_box.add_child(back_button)
	var title := _make_label("选择文明火种", 36, COLOR_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_box.add_child(title)
	var hint := _make_label("不同起点 · 相同十波考验", 16, COLOR_MUTED)
	hint.custom_minimum_size = Vector2(220, 0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header_box.add_child(hint)

	var cards := HBoxContainer.new()
	cards.anchor_left = 0.1
	cards.anchor_top = 0.27
	cards.anchor_right = 0.9
	cards.anchor_bottom = 0.82
	cards.add_theme_constant_override("separation", 32)
	screen.add_child(cards)

	for civilization in ConfigSystem.get_civilizations():
		var card := _make_civilization_card(civilization)
		cards.add_child(card)

	var footer := _make_label(
		"首版纵切：文明差异体现在初始经济、建筑套组、核心耐久和主动能力。",
		16,
		COLOR_MUTED
	)
	footer.anchor_left = 0.1
	footer.anchor_top = 0.87
	footer.anchor_right = 0.9
	footer.anchor_bottom = 0.93
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.add_child(footer)


func _make_civilization_card(civilization: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel", _make_style(COLOR_SURFACE, COLOR_INFO if civilization.get("id") == "industrial" else COLOR_ACCENT, 2)
	)
	var content := _make_vbox(card, 30)
	var portrait_path: String = civilization.get("visual", {}).get("portrait", "")
	if not portrait_path.is_empty() and ResourceLoader.exists(portrait_path):
		var portrait := TextureRect.new()
		portrait.texture = load(portrait_path) as Texture2D
		portrait.custom_minimum_size = Vector2(0, 120)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		content.add_child(portrait)
	var tags: Array = civilization.get("tags", [])
	content.add_child(_make_label(" / ".join(tags).to_upper(), 14, COLOR_ACCENT))
	var name_text := ConfigSystem.get_text(
		civilization.get("name_key", ""), civilization.get("fallback_name", civilization.get("id", ""))
	)
	content.add_child(_make_label(name_text, 34, COLOR_TEXT))
	var description := _make_label(
		ConfigSystem.get_text(
			civilization.get("description_key", ""),
			civilization.get("fallback_description", "")
		),
		19,
		COLOR_MUTED
	)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(description)
	var resources: Dictionary = civilization.get("starting_resources", {})
	content.add_child(
		_make_label(
			"初始资源  金 %d · 木 %d · 石 %d · 食 %d"
			% [
				resources.get("gold", 0),
				resources.get("wood", 0),
				resources.get("stone", 0),
				resources.get("food", 0)
			],
			16,
			COLOR_TEXT
		)
	)
	var ability: Dictionary = civilization.get("ability", {})
	content.add_child(
		_make_label(
			"主动能力  " + ConfigSystem.get_text(
				ability.get("name_key", ""), ability.get("fallback_name", "")
			),
			17,
			COLOR_INFO
		)
	)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)
	var choose := _make_button("以此文明开始", true)
	choose.pressed.connect(start_new_game.bind(civilization.get("id", "primitive"), 0))
	content.add_child(choose)
	return card


func _build_result_screen() -> void:
	var screen := _make_screen("result")
	var panel := _make_panel(screen, 0.25, 0.18, 0.75, 0.84)
	var content := _make_vbox(panel, 42)
	var kicker := _make_label("试炼记录", 16, COLOR_ACCENT)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(kicker)
	result_title = _make_label("试炼结束", 44, COLOR_TEXT)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(result_title)
	result_summary = _make_label("", 19, COLOR_MUTED)
	result_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(result_summary)

	var same_seed := _make_button("同种子重开", true)
	same_seed.pressed.connect(_restart_same_seed)
	content.add_child(same_seed)
	var new_seed := _make_button("新种子重开", false)
	new_seed.pressed.connect(_restart_new_seed)
	content.add_child(new_seed)
	var menu_button := _make_button("返回主菜单", false)
	menu_button.pressed.connect(func(): GameFlow.return_to_menu())
	content.add_child(menu_button)


func _build_pause_screen() -> void:
	var screen := _make_screen("pause")
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(shade)
	var panel := _make_panel(screen, 0.36, 0.22, 0.64, 0.78)
	var content := _make_vbox(panel, 36)
	var kicker := _make_label("试炼暂停", 15, COLOR_ACCENT)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(kicker)
	var title := _make_label("时间暂止", 38, COLOR_TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)
	var resume := _make_button("继续试炼", true)
	resume.pressed.connect(func(): GameFlow.toggle_pause())
	content.add_child(resume)
	var settings := _make_button("设置", false)
	settings.pressed.connect(func(): settings_panel.visible = true)
	content.add_child(settings)
	var menu := _make_button("结束本局并返回菜单", false)
	menu.pressed.connect(func(): GameFlow.return_to_menu())
	content.add_child(menu)


func _build_settings_panel() -> void:
	settings_panel = Control.new()
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_panel.visible = false
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(settings_panel)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_panel.add_child(shade)
	var panel := _make_panel(settings_panel, 0.34, 0.25, 0.66, 0.75)
	var content := _make_vbox(panel, 32)
	content.add_child(_make_label("设置", 34, COLOR_TEXT))
	var reduced_motion := CheckButton.new()
	reduced_motion.text = "减少闪烁与屏幕震动"
	reduced_motion.button_pressed = SettingsSystem.reduced_motion
	reduced_motion.toggled.connect(SettingsSystem.set_reduced_motion)
	content.add_child(reduced_motion)
	var scale_hint := _make_label("界面缩放：跟随窗口\n操作：鼠标左键建造，右键取消，Esc 暂停", 16, COLOR_MUTED)
	content.add_child(scale_hint)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)
	var close_button := _make_button("完成", true)
	close_button.pressed.connect(func(): settings_panel.visible = false)
	content.add_child(close_button)


func _on_game_state_changed(_old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	match new_state:
		GameFlow.GameState.MENU:
			_unload_game_world()
			_show_screen("menu")
		GameFlow.GameState.CIVILIZATION_SELECT:
			_unload_game_world()
			_show_screen("civilization")
		GameFlow.GameState.PREPARING:
			if current_scene == null:
				_load_game_world()
			_show_screen("")
		GameFlow.GameState.GAME_OVER, GameFlow.GameState.VICTORY:
			_show_screen("result")
		_:
			_show_screen("")


func _on_game_over(victory: bool) -> void:
	_last_result = RunSession.result.duplicate(true)
	result_title.text = "文明延续" if victory else "防线失守"
	result_title.add_theme_color_override("font_color", COLOR_SUCCESS if victory else COLOR_DANGER)
	var civilization := ConfigSystem.get_civilization_config(
		_last_result.get("civilization_id", "")
	)
	var civilization_name := ConfigSystem.get_text(
		civilization.get("name_key", ""), civilization.get("fallback_name", "未知文明")
	)
	result_summary.text = (
		"%s\n抵达第 %d / %d 波 · 击败 %d 个敌人 · 完成 %d 次构筑\n种子  %d"
		% [
			civilization_name,
			_last_result.get("wave", 0),
			WaveSystem.max_waves,
			_last_result.get("defeated_enemies", 0),
			_last_result.get("choices", 0),
			_last_result.get("seed", 0)
		]
	)


func _on_pause_changed(paused: bool) -> void:
	if paused:
		_show_screen("pause")
	elif GameFlow.current_state in [GameFlow.GameState.GAME_OVER, GameFlow.GameState.VICTORY]:
		_show_screen("result")
	else:
		_show_screen("")


func _load_game_world() -> void:
	if current_scene != null:
		return
	current_scene = game_world_scene.instantiate()
	current_scene.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(current_scene)


func _unload_game_world() -> void:
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if settings_panel.visible:
			settings_panel.visible = false
		elif GameFlow.current_state == GameFlow.GameState.MENU:
			get_tree().quit()
		elif GameFlow.current_state == GameFlow.GameState.CIVILIZATION_SELECT:
			GameFlow.change_state(GameFlow.GameState.MENU)
		elif GameFlow.current_state in [GameFlow.GameState.GAME_OVER, GameFlow.GameState.VICTORY]:
			GameFlow.return_to_menu()
		else:
			GameFlow.toggle_pause()


func start_new_game(civilization_id: String = "primitive", seed_value: int = 0) -> void:
	_unload_game_world()
	GameFlow.start_game_with_civilization(civilization_id, seed_value)


func _restart_same_seed() -> void:
	start_new_game(
		_last_result.get("civilization_id", "primitive"),
		int(_last_result.get("seed", 0))
	)


func _restart_new_seed() -> void:
	start_new_game(_last_result.get("civilization_id", "primitive"), 0)


func _show_screen(screen_name: String) -> void:
	shell_background.visible = not screen_name.is_empty() and screen_name != "pause"
	for key in screens:
		screens[key].visible = key == screen_name
	if settings_panel != null:
		settings_panel.move_to_front()


func _make_screen(screen_name: String) -> Control:
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.visible = false
	ui_root.add_child(screen)
	screens[screen_name] = screen
	return screen


func _make_panel(
	parent: Control,
	left: float,
	top: float,
	right: float,
	bottom: float,
	color: Color = COLOR_SURFACE
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.anchor_left = left
	panel.anchor_top = top
	panel.anchor_right = right
	panel.anchor_bottom = bottom
	panel.add_theme_stylebox_override("panel", _make_style(color, COLOR_SURFACE_ALT, 1))
	parent.add_child(panel)
	return panel


func _make_vbox(panel: PanelContainer, margin: int) -> VBoxContainer:
	var margin_container := MarginContainer.new()
	margin_container.add_theme_constant_override("margin_left", margin)
	margin_container.add_theme_constant_override("margin_top", margin)
	margin_container.add_theme_constant_override("margin_right", margin)
	margin_container.add_theme_constant_override("margin_bottom", margin)
	panel.add_child(margin_container)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	margin_container.add_child(box)
	return box


func _make_hbox(panel: PanelContainer, margin: int) -> HBoxContainer:
	var margin_container := MarginContainer.new()
	margin_container.add_theme_constant_override("margin_left", margin)
	margin_container.add_theme_constant_override("margin_top", margin)
	margin_container.add_theme_constant_override("margin_right", margin)
	margin_container.add_theme_constant_override("margin_bottom", margin)
	panel.add_child(margin_container)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	margin_container.add_child(box)
	return box


func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text_value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 58)
	button.add_theme_font_size_override("font_size", 18)
	if primary:
		button.add_theme_stylebox_override("normal", _make_style(COLOR_ACCENT, COLOR_ACCENT, 1))
		button.add_theme_stylebox_override("hover", _make_style(Color("#F2B84F"), Color("#F2B84F"), 1))
		button.add_theme_stylebox_override("pressed", _make_style(Color("#C98C2B"), COLOR_ACCENT, 1))
		button.add_theme_color_override("font_color", COLOR_BG)
		button.add_theme_color_override("font_hover_color", COLOR_BG)
	return button


func _create_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", COLOR_TEXT)
	theme.set_color("font_color", "Button", COLOR_TEXT)
	theme.set_color("font_hover_color", "Button", COLOR_TEXT)
	theme.set_stylebox("normal", "Button", _make_style(COLOR_SURFACE_ALT, Color("#5B493A"), 1))
	theme.set_stylebox("hover", "Button", _make_style(Color("#3B3027"), COLOR_ACCENT, 1))
	theme.set_stylebox("pressed", "Button", _make_style(Color("#18130F"), COLOR_ACCENT, 1))
	theme.set_stylebox("disabled", "Button", _make_style(Color("#24201D"), Color("#3A342F"), 1))
	theme.set_color("font_disabled_color", "Button", Color("#71675D"))
	return theme


func _make_style(fill: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style
