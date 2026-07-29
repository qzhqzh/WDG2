extends Control
class_name BuildMenu

## Build menu - shows available buildings for placement with resource costs

signal building_selected(building_id: String)

@onready var building_list: VBoxContainer = $PanelContainer/VBoxContainer/BuildingList
@onready var title_label: Label = $PanelContainer/VBoxContainer/TitleLabel
@onready var start_wave_button: Button = $PanelContainer/VBoxContainer/StartWaveButton

var building_buttons: Dictionary = {}  # building_id -> Button


func _ready() -> void:
	_apply_theme()
	start_wave_button.pressed.connect(_on_start_wave_pressed)
	_refresh_building_list()
	ResourceSystem.resource_changed.connect(_on_resource_changed)
	GameFlow.state_changed.connect(_on_state_changed)
	_on_state_changed(GameFlow.current_state, GameFlow.current_state)


func _refresh_building_list() -> void:
	# Clear existing buttons
	for child in building_list.get_children():
		child.queue_free()
	building_buttons.clear()

	# Add buttons for each unlocked building
	var unlocked: Array[String] = BuildingSystem.get_unlocked_buildings()
	for building_id in unlocked:
		_add_building_button(building_id)

	_update_button_states()


func _add_building_button(building_id: String) -> void:
	var config: Dictionary = ConfigSystem.get_building_config(building_id)
	if config.is_empty():
		return

	var button := Button.new()
	var cost: Dictionary = config.get("cost", {})
	var cost_text := _format_cost(cost)
	var placement_text := "拦截位" if config.get("placement", "GROUND") == "INTERCEPT" else "地面"
	button.text = ConfigSystem.get_content_name(config) + "  ·  " + cost_text + "  ·  " + placement_text
	button.tooltip_text = ConfigSystem.get_content_description(config)
	button.custom_minimum_size = Vector2(0, 48)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(_on_building_button_pressed.bind(building_id))
	building_list.add_child(button)
	building_buttons[building_id] = button


func _format_cost(cost: Dictionary) -> String:
	var parts: Array = []
	for resource_type in cost.keys():
		var names := {"gold": "金", "wood": "木", "stone": "石", "food": "食"}
		parts.append(names.get(resource_type, resource_type) + " " + str(cost[resource_type]))
	return " / ".join(parts) if not parts.is_empty() else "免费"


func _on_building_button_pressed(building_id: String) -> void:
	building_selected.emit(building_id)


func _on_start_wave_pressed() -> void:
	if GameFlow.current_state == GameFlow.GameState.PREPARING:
		# Find game_world parent to start wave
		var game_world := get_tree().get_first_node_in_group("game_world")
		if game_world != null and game_world.has_method("start_next_wave"):
			game_world.start_next_wave()
		else:
			GameFlow.start_wave()


func _update_button_states() -> void:
	for building_id in building_buttons.keys():
		var button: Button = building_buttons[building_id]
		var config: Dictionary = ConfigSystem.get_building_config(building_id)
		var cost: Dictionary = config.get("cost", {})
		button.disabled = not ResourceSystem.can_afford(cost)


func _on_resource_changed(_type: String, _new_amount: int) -> void:
	_update_button_states()


func _on_state_changed(old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	match new_state:
		GameFlow.GameState.PREPARING:
			visible = true
			start_wave_button.visible = true
			title_label.text = "建造目录  ·  第 %d 波整备" % (WaveSystem.current_wave + 1)
			start_wave_button.text = "开始第 %d 波" % (WaveSystem.current_wave + 1)
			_refresh_building_list()
		GameFlow.GameState.WAVE_ACTIVE, GameFlow.GameState.BOSS:
			visible = false
		GameFlow.GameState.WAVE_COMPLETE:
			visible = false
		_:
			visible = false


func _apply_theme() -> void:
	title_label.text = "建造目录"
	title_label.add_theme_color_override("font_color", Color("#F2E9DC"))
	title_label.add_theme_font_size_override("font_size", 21)
	var panel := $PanelContainer as PanelContainer
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.09, 0.07, 0.055, 0.96)
	panel_style.border_color = Color("#4F4033")
	panel_style.set_border_width_all(1)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 18
	panel_style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", panel_style)
	$PanelContainer/VBoxContainer.add_theme_constant_override("separation", 12)
	var accent_style := StyleBoxFlat.new()
	accent_style.bg_color = Color("#E9A83A")
	accent_style.corner_radius_top_left = 4
	accent_style.corner_radius_top_right = 4
	accent_style.corner_radius_bottom_left = 4
	accent_style.corner_radius_bottom_right = 4
	start_wave_button.add_theme_stylebox_override("normal", accent_style)
	start_wave_button.add_theme_color_override("font_color", Color("#110E0B"))
	start_wave_button.add_theme_font_size_override("font_size", 18)
