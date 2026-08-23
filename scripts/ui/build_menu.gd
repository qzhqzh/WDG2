extends Control
class_name BuildMenu

## Build menu - shows available buildings for placement with resource costs

signal building_selected(building_id: String)

@onready var building_list: HBoxContainer = $PanelContainer/VBoxContainer/BuildScroll/BuildingList
@onready var build_scroll: ScrollContainer = $PanelContainer/VBoxContainer/BuildScroll
@onready var title_label: Label = $PanelContainer/VBoxContainer/Header/TitleLabel
@onready var threat_label: Label = $PanelContainer/VBoxContainer/Header/ThreatLabel
@onready var toggle_button: Button = $PanelContainer/VBoxContainer/Header/ToggleButton
@onready var start_wave_button: Button = $PanelContainer/VBoxContainer/Header/StartWaveButton

var building_buttons: Dictionary = {}  # building_id -> Button
var is_expanded: bool = true

const EXPANDED_TOP: float = -224.0
const COLLAPSED_TOP: float = -84.0

const BUILDING_NAMES := {
	"WoodWall": "拒马木栅",
	"WatchTower": "瞭望塔",
	"StoneThrower": "投石机",
	"HunterTrap": "猎人陷阱",
	"HealingHut": "疗愈小屋",
	"FoodGatherer": "采集营地",
	"LumberMill": "伐木场",
	"Barricade": "石垒",
}
const RESOURCE_NAMES := {"gold": "金", "wood": "木", "stone": "石", "food": "粮"}
const BUILDING_DESCRIPTIONS := {
	"WoodWall": "道路阻挡设施。敌人会停下拆除，为火力争取时间。",
	"WatchTower": "稳定的远程防御塔，射速快、覆盖范围广。",
	"StoneThrower": "射速较慢，但能造成高额远程伤害。",
	"HunterTrap": "道路陷阱。伤害经过的敌人，并施加短暂减速。",
	"HealingHut": "持续修复附近受损的建筑。",
	"FoodGatherer": "每波结束后产出粮食。",
	"LumberMill": "每波结束后产出木材。",
	"Barricade": "比木栅更坚固的石质阻挡设施。",
}
const BUILDING_ICONS := {
	"WoodWall": preload("res://assets/sprites/buildings/wood-wall-v1.png"),
	"WatchTower": preload("res://assets/sprites/buildings/watchtower-v1.png"),
	"StoneThrower": preload("res://assets/sprites/buildings/stone-thrower-v1.png"),
}


func _ready() -> void:
	apply_scenario(ScenarioSystem.get_current_scenario())
	start_wave_button.text = "迎击第 %d 波" % (WaveSystem.current_wave + 1)
	_apply_visual_theme()
	start_wave_button.pressed.connect(_on_start_wave_pressed)
	toggle_button.pressed.connect(_on_toggle_pressed)
	_refresh_building_list()
	_refresh_threat_preview()
	_set_expanded(true, false)
	ResourceSystem.resource_changed.connect(_on_resource_changed)
	GameFlow.state_changed.connect(_on_state_changed)


func apply_scenario(scenario: Dictionary) -> void:
	title_label.text = "%s · 工造谱" % scenario.get("title", "文明")
	if is_node_ready():
		_refresh_building_list()
		_refresh_threat_preview()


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
	var config: Dictionary = ScenarioSystem.get_building_profile(building_id)
	if config.is_empty():
		return

	var button := Button.new()
	var cost: Dictionary = config.get("cost", {})
	var cost_text := _format_cost(cost)
	button.text = "%s\n%s" % [config.get("name", BUILDING_NAMES.get(building_id, building_id)), cost_text]
	button.custom_minimum_size = Vector2(280, 105)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.icon = BuildingSystem.get_building_texture(building_id)
	if button.icon == null:
		button.icon = BUILDING_ICONS.get(building_id)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 68)
	button.tooltip_text = "%s\n\n史实边界：%s" % [
		config.get("description", BUILDING_DESCRIPTIONS.get(building_id, "")),
		config.get("evidence_boundary", config.get("archive", {}).get("evidence_boundary", "当前为玩法原型")),
	]
	_style_building_button(button)
	button.pressed.connect(_on_building_button_pressed.bind(building_id))
	building_list.add_child(button)
	building_buttons[building_id] = button


func _format_cost(cost: Dictionary) -> String:
	var parts: Array = []
	for resource_type in cost.keys():
		var amount: float = float(cost[resource_type])
		var amount_text := str(int(amount)) if is_equal_approx(amount, roundf(amount)) else str(amount)
		parts.append(RESOURCE_NAMES.get(resource_type, resource_type) + " " + amount_text)
	return " · ".join(parts) if not parts.is_empty() else "免费"


func _on_building_button_pressed(building_id: String) -> void:
	building_selected.emit(building_id)


func get_building_display_name(building_id: String) -> String:
	return ScenarioSystem.get_building_profile(building_id).get("name", BUILDING_NAMES.get(building_id, building_id))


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
			start_wave_button.text = "迎击第 %d 波" % (WaveSystem.current_wave + 1)
			_refresh_building_list()
			_refresh_threat_preview()
		GameFlow.GameState.WAVE_ACTIVE, GameFlow.GameState.BOSS:
			visible = false
		GameFlow.GameState.WAVE_COMPLETE:
			visible = false
		_:
			visible = false


func _on_toggle_pressed() -> void:
	_set_expanded(not is_expanded)


func _set_expanded(expanded: bool, animate: bool = true) -> void:
	is_expanded = expanded
	build_scroll.visible = expanded
	toggle_button.text = "收卷  ▼" if expanded else "展卷  ▲"
	var target_top := EXPANDED_TOP if expanded else COLLAPSED_TOP
	if animate:
		var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "offset_top", target_top, 0.18)
	else:
		offset_top = target_top


func _refresh_threat_preview() -> void:
	var next_wave := WaveSystem.current_wave + 1
	var wave_config: Dictionary = WaveSystem.get_wave_config(next_wave)
	if wave_config.is_empty():
		threat_label.text = "时潮已尽 · 守住纪元锚"
		return
	var trait_counts: Dictionary = {}
	var total_count := 0
	var enemy_names := PackedStringArray()
	for group in wave_config.get("enemies", []):
		var count := int(group.get("count", 0))
		total_count += count
		var enemy_config: Dictionary = ScenarioSystem.get_enemy_profile(group.get("enemy_id", ""))
		if enemy_names.size() < 2:
			enemy_names.append("%s×%d" % [enemy_config.get("name", group.get("enemy_id", "时潮")), count])
		for marker_id in enemy_config.get("traits", []):
			trait_counts[marker_id] = int(trait_counts.get(marker_id, 0)) + count
	var marks: Array[String] = []
	var labels := {"swift": "疾", "vital": "韧", "armored": "甲", "aura": "令", "elite": "首"}
	for marker_id in ["swift", "vital", "armored", "aura", "elite"]:
		if trait_counts.has(marker_id):
			marks.append("%s×%d" % [labels[marker_id], trait_counts[marker_id]])
	var detail := " · ".join(marks) if not marks.is_empty() else "常规印记"
	threat_label.text = "下一潮  %d 敌 · %s · %s" % [total_count, " / ".join(enemy_names), detail]


func _apply_visual_theme() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#111612ee")
	panel_style.border_color = Color("#8d6b2e")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 14.0
	panel_style.content_margin_right = 14.0
	panel_style.content_margin_top = 12.0
	panel_style.content_margin_bottom = 14.0
	$PanelContainer.add_theme_stylebox_override("panel", panel_style)
	title_label.add_theme_color_override("font_color", Color("#e6bd66"))
	threat_label.add_theme_color_override("font_color", Color("#aeb49f"))

	var toggle_normal := StyleBoxFlat.new()
	toggle_normal.bg_color = Color("#242b24")
	toggle_normal.border_color = Color("#69634a")
	toggle_normal.set_border_width_all(1)
	toggle_normal.set_corner_radius_all(6)
	var toggle_hover := toggle_normal.duplicate()
	toggle_hover.bg_color = Color("#343d32")
	toggle_hover.border_color = Color("#c69b48")
	toggle_button.add_theme_stylebox_override("normal", toggle_normal)
	toggle_button.add_theme_stylebox_override("hover", toggle_hover)
	toggle_button.add_theme_stylebox_override("pressed", toggle_hover)
	toggle_button.add_theme_color_override("font_color", Color("#d9cfb4"))
	toggle_button.add_theme_font_size_override("font_size", 17)

	var action_normal := StyleBoxFlat.new()
	action_normal.bg_color = Color("#8f2f20")
	action_normal.border_color = Color("#d9a94b")
	action_normal.set_border_width_all(2)
	action_normal.set_corner_radius_all(6)
	var action_hover := action_normal.duplicate()
	action_hover.bg_color = Color("#b44427")
	action_hover.border_color = Color("#f0ca72")
	start_wave_button.add_theme_stylebox_override("normal", action_normal)
	start_wave_button.add_theme_stylebox_override("hover", action_hover)
	start_wave_button.add_theme_stylebox_override("pressed", action_hover)
	start_wave_button.add_theme_color_override("font_color", Color("#fff0c8"))
	start_wave_button.add_theme_font_size_override("font_size", 22)


func _style_building_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#20251f")
	normal.border_color = Color("#4b4939")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 14.0
	var hover := normal.duplicate()
	hover.bg_color = Color("#313b31")
	hover.border_color = Color("#c69b48")
	var pressed := hover.duplicate()
	pressed.bg_color = Color("#423b27")
	var disabled := normal.duplicate()
	disabled.bg_color = Color("#171a17")
	disabled.border_color = Color("#34352f")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", Color("#e9dfc4"))
	button.add_theme_color_override("font_hover_color", Color("#ffd989"))
	button.add_theme_color_override("font_disabled_color", Color("#716e62"))
	button.add_theme_font_size_override("font_size", 18)
