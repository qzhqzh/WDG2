extends Control
class_name HUD

## HUD - displays wave counter, resources, core health, and civilization stage

signal dossier_requested(category: String, entry_id: String)

@onready var wave_label: Label = $WaveLabel
@onready var gold_label: Label = $ResourcesContainer/GoldLabel
@onready var wood_label: Label = $ResourcesContainer/WoodLabel
@onready var stone_label: Label = $ResourcesContainer/StoneLabel
@onready var food_label: Label = $ResourcesContainer/FoodLabel
@onready var health_bar: ProgressBar = $HealthBar
@onready var health_label: Label = $HealthLabel
@onready var stage_label: Label = $StageLabel
@onready var state_label: Label = $StateLabel
@onready var speed_button: Button = $SpeedButton
@onready var scene_title_label: Label = $SceneTitleLabel
@onready var scene_meta_label: Label = $SceneMetaLabel
@onready var dossier_button: Button = $DossierButton

const STAGE_NAMES := {
	"Village": "聚落时代",
	"Town": "城镇时代",
	"City": "都城时代",
	"Territory": "领地时代",
	"Nation": "邦国时代",
	"Planet": "星海时代",
}

var scenario_stage_names: Dictionary = {}


func _ready() -> void:
	Engine.time_scale = 1.0
	_apply_visual_theme()
	speed_button.pressed.connect(_on_speed_button_pressed)
	dossier_button.pressed.connect(func() -> void: dossier_requested.emit("scene", ""))
	_connect_signals()
	_update_all()
	apply_scenario(ScenarioSystem.get_current_scenario())


func apply_scenario(scenario: Dictionary) -> void:
	scenario_stage_names = scenario.get("stage_names", {}).duplicate(true)
	scene_title_label.text = str(scenario.get("title", "未命名时层"))
	var rule_name := str(scenario.get("playtest_rule", {}).get("name", "基础规则"))
	scene_meta_label.text = "%s  ·  %s  ·  %s" % [scenario.get("location", "坐标未知"), scenario.get("development_status", "开发试映"), rule_name]
	dossier_button.text = "卷内档案  ▣"
	_update_stage_display()


func _connect_signals() -> void:
	ResourceSystem.resource_changed.connect(_on_resource_changed)
	GameFlow.state_changed.connect(_on_state_changed)
	GameFlow.wave_started.connect(_on_wave_started)
	CivilizationStageSystem.stage_changed.connect(_on_stage_changed)

	# Connect to core health if available
	var core_nodes := get_tree().get_nodes_in_group("civilization_core")
	if not core_nodes.is_empty():
		core_nodes[0].health_changed.connect(_on_core_health_changed)


func _update_all() -> void:
	_update_resources()
	_update_wave_display()
	_update_stage_display()
	_update_state_display()


func _update_resources() -> void:
	gold_label.text = "金 " + str(ResourceSystem.get_resource("gold"))
	wood_label.text = "木 " + str(ResourceSystem.get_resource("wood"))
	stone_label.text = "石 " + str(ResourceSystem.get_resource("stone"))
	food_label.text = "粮 " + str(ResourceSystem.get_resource("food"))


func _update_wave_display() -> void:
	wave_label.text = "波次  " + str(GameFlow.current_wave) + " / " + str(WaveSystem.max_waves)


func _update_stage_display() -> void:
	stage_label.text = "进程  " + _localized_stage(CivilizationStageSystem.get_current_stage_name())


func _update_state_display() -> void:
	var state_text: String = ""
	match GameFlow.current_state:
		GameFlow.GameState.MENU:
			state_text = "主菜单"
		GameFlow.GameState.PREPARING:
			state_text = "整备阶段"
		GameFlow.GameState.WAVE_ACTIVE:
			state_text = "时潮来袭"
		GameFlow.GameState.WAVE_COMPLETE:
			state_text = "本波肃清"
		GameFlow.GameState.BOSS:
			state_text = "首领时潮"
		GameFlow.GameState.GAME_OVER:
			state_text = "文明断绝"
		GameFlow.GameState.VICTORY:
			state_text = "文明延续"
	state_label.text = state_text


func _on_resource_changed(type: String, new_amount: int) -> void:
	match type:
		"gold":
			gold_label.text = "金 " + str(new_amount)
		"wood":
			wood_label.text = "木 " + str(new_amount)
		"stone":
			stone_label.text = "石 " + str(new_amount)
		"food":
			food_label.text = "粮 " + str(new_amount)


func _on_state_changed(old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	_update_state_display()
	_update_wave_display()


func _on_wave_started(wave_num: int) -> void:
	_update_wave_display()


func _on_stage_changed(new_stage: int, stage_name: String) -> void:
	stage_label.text = "进程  " + _localized_stage(stage_name)


func _on_core_health_changed(new_health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = new_health
	health_label.text = "纪元锚  " + str(new_health) + " / " + str(max_health)


func _localized_stage(stage_name: String) -> String:
	return scenario_stage_names.get(stage_name, STAGE_NAMES.get(stage_name, stage_name))


func _on_speed_button_pressed() -> void:
	Engine.time_scale = 2.0 if Engine.time_scale < 1.5 else 1.0
	speed_button.text = "时流  ×%d" % int(Engine.time_scale)


func _apply_visual_theme() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#121713e8")
	panel_style.border_color = Color("#8e6f32")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	$TopBarBackground.add_theme_stylebox_override("panel", panel_style)

	var speed_normal := StyleBoxFlat.new()
	speed_normal.bg_color = Color("#1b2424")
	speed_normal.border_color = Color("#526f69")
	speed_normal.set_border_width_all(1)
	speed_normal.set_corner_radius_all(6)
	var speed_hover := speed_normal.duplicate()
	speed_hover.bg_color = Color("#28423f")
	speed_hover.border_color = Color("#77aca2")
	speed_button.add_theme_stylebox_override("normal", speed_normal)
	speed_button.add_theme_stylebox_override("hover", speed_hover)
	speed_button.add_theme_stylebox_override("pressed", speed_hover)
	speed_button.add_theme_color_override("font_color", Color("#d8e8df"))
	speed_button.add_theme_font_size_override("font_size", 18)
	var scene_panel_style := panel_style.duplicate()
	scene_panel_style.bg_color = Color("#101712e8")
	scene_panel_style.border_color = Color("#55736b")
	$ScenePanel.add_theme_stylebox_override("panel", scene_panel_style)
	_style_dossier_button()
	wave_label.add_theme_color_override("font_color", Color("#e0b962"))
	wave_label.add_theme_font_size_override("font_size", 22)
	stage_label.add_theme_color_override("font_color", Color("#c5d4c4"))
	state_label.add_theme_color_override("font_color", Color("#e0b962"))
	scene_title_label.add_theme_color_override("font_color", Color("#e6bd66"))
	scene_meta_label.add_theme_color_override("font_color", Color("#8fb0a8"))


func _style_dossier_button() -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#26312b")
	normal.border_color = Color("#617a71")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	var hover := normal.duplicate()
	hover.bg_color = Color("#344a40")
	hover.border_color = Color("#d1a451")
	dossier_button.add_theme_stylebox_override("normal", normal)
	dossier_button.add_theme_stylebox_override("hover", hover)
	dossier_button.add_theme_stylebox_override("pressed", hover)
	dossier_button.add_theme_color_override("font_color", Color("#e4d8bc"))
	dossier_button.add_theme_font_size_override("font_size", 18)
