extends Control
class_name HUD

signal ability_requested()

## HUD - displays wave counter, resources, core health, and civilization stage

@onready var wave_label: Label = $WaveLabel
@onready var gold_label: Label = $ResourcesContainer/GoldLabel
@onready var wood_label: Label = $ResourcesContainer/WoodLabel
@onready var stone_label: Label = $ResourcesContainer/StoneLabel
@onready var food_label: Label = $ResourcesContainer/FoodLabel
@onready var health_bar: ProgressBar = $HealthBar
@onready var health_label: Label = $HealthLabel
@onready var stage_label: Label = $StageLabel
@onready var state_label: Label = $StateLabel
@onready var threat_label: Label = $ThreatLabel
@onready var ability_button: Button = $AbilityButton


func _ready() -> void:
	_apply_theme()
	ability_button.pressed.connect(func(): ability_requested.emit())
	_connect_signals()
	_update_all()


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
	_update_threat_display()
	refresh_ability()


func _update_resources() -> void:
	gold_label.text = "金  " + str(ResourceSystem.get_resource("gold"))
	wood_label.text = "木  " + str(ResourceSystem.get_resource("wood"))
	stone_label.text = "石  " + str(ResourceSystem.get_resource("stone"))
	food_label.text = "食  " + str(ResourceSystem.get_resource("food"))


func _update_wave_display() -> void:
	wave_label.text = "波次  " + str(GameFlow.current_wave) + " / " + str(WaveSystem.max_waves)


func _update_stage_display() -> void:
	stage_label.text = "文明阶段  " + _translate_stage(CivilizationStageSystem.get_current_stage_name())


func _update_state_display() -> void:
	var state_text: String = ""
	match GameFlow.current_state:
		GameFlow.GameState.MENU:
			state_text = "主菜单"
		GameFlow.GameState.CIVILIZATION_SELECT:
			state_text = "文明选择"
		GameFlow.GameState.PREPARING:
			state_text = "整备"
		GameFlow.GameState.WAVE_ACTIVE:
			state_text = "交战"
		GameFlow.GameState.WAVE_COMPLETE:
			state_text = "选择强化"
		GameFlow.GameState.BOSS:
			state_text = "BOSS 来袭"
		GameFlow.GameState.GAME_OVER:
			state_text = "防线失守"
		GameFlow.GameState.VICTORY:
			state_text = "文明延续"
	state_label.text = state_text


func _update_threat_display() -> void:
	var next_wave: int = mini(WaveSystem.current_wave + 1, WaveSystem.max_waves)
	var config := WaveSystem.get_wave_config(next_wave)
	var enemy_count: int = 0
	for group in config.get("enemies", []):
		enemy_count += int(group.get("count", 0))
	var prefix := "BOSS · " if config.get("is_boss", false) else ""
	threat_label.text = "下一波  %s%s  ·  %d 个敌人%s" % [
		prefix,
		config.get("name", "未知威胁"),
		enemy_count,
		_get_boss_mechanic(config)
	]


func _get_boss_mechanic(wave_config: Dictionary) -> String:
	if not wave_config.get("is_boss", false):
		return ""
	for group in wave_config.get("enemies", []):
		var enemy := ConfigSystem.get_enemy_config(group.get("enemy_id", ""))
		if enemy.get("is_boss", false):
			return "\n机制  " + ConfigSystem.get_content_description(enemy)
	return "\n机制  未知"


func refresh_ability() -> void:
	var ability: Dictionary = RunSession.get_civilization().get("ability", {})
	ability_button.text = "%s  [%d]" % [
		ConfigSystem.get_text(
			ability.get("name_key", ""), ability.get("fallback_name", "主动能力")
		),
		RunSession.ability_uses
	]
	ability_button.disabled = not GameFlow.is_gameplay_active() or RunSession.ability_uses <= 0


func _on_resource_changed(type: String, new_amount: int) -> void:
	match type:
		"gold":
			gold_label.text = "金  " + str(new_amount)
		"wood":
			wood_label.text = "木  " + str(new_amount)
		"stone":
			stone_label.text = "石  " + str(new_amount)
		"food":
			food_label.text = "食  " + str(new_amount)


func _on_state_changed(old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	_update_state_display()
	_update_wave_display()
	_update_threat_display()
	refresh_ability()


func _on_wave_started(wave_num: int) -> void:
	_update_wave_display()
	refresh_ability()


func _on_stage_changed(new_stage: int, stage_name: String) -> void:
	stage_label.text = "文明阶段  " + _translate_stage(stage_name)


func _on_core_health_changed(new_health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = new_health
	health_label.text = str(new_health) + " / " + str(max_health)


func _translate_stage(stage_name: String) -> String:
	match stage_name:
		"Village":
			return "聚落"
		"Town":
			return "城镇"
		"City":
			return "城市"
		_:
			return stage_name


func _apply_theme() -> void:
	var text_color := Color("#F2E9DC")
	var muted_color := Color("#B6A898")
	var accent_color := Color("#E9A83A")
	var top_bar := get_node_or_null("TopBar") as ColorRect
	if top_bar != null:
		top_bar.color = Color(0.07, 0.055, 0.043, 0.94)
	for label in [
		wave_label, gold_label, wood_label, stone_label, food_label,
		health_label, stage_label, state_label, threat_label
	]:
		label.add_theme_color_override("font_color", text_color)
	wave_label.add_theme_font_size_override("font_size", 20)
	threat_label.add_theme_color_override("font_color", muted_color)
	state_label.add_theme_color_override("font_color", accent_color)
	health_bar.show_percentage = false
	var health_background := StyleBoxFlat.new()
	health_background.bg_color = Color("#302720")
	health_background.corner_radius_top_left = 3
	health_background.corner_radius_top_right = 3
	health_background.corner_radius_bottom_left = 3
	health_background.corner_radius_bottom_right = 3
	health_bar.add_theme_stylebox_override("background", health_background)
	var health_fill := health_background.duplicate()
	health_fill.bg_color = Color("#57B8C9")
	health_bar.add_theme_stylebox_override("fill", health_fill)
	var button_normal := StyleBoxFlat.new()
	button_normal.bg_color = Color(0.12, 0.1, 0.08, 0.96)
	button_normal.border_color = accent_color
	button_normal.set_border_width_all(1)
	button_normal.corner_radius_top_left = 4
	button_normal.corner_radius_top_right = 4
	button_normal.corner_radius_bottom_left = 4
	button_normal.corner_radius_bottom_right = 4
	ability_button.add_theme_stylebox_override("normal", button_normal)
	ability_button.add_theme_stylebox_override("hover", button_normal.duplicate())
	ability_button.add_theme_color_override("font_color", text_color)
	ability_button.add_theme_font_size_override("font_size", 18)
