extends Control
class_name HUD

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


func _ready() -> void:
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


func _update_resources() -> void:
	gold_label.text = "Gold: " + str(ResourceSystem.get_resource("gold"))
	wood_label.text = "Wood: " + str(ResourceSystem.get_resource("wood"))
	stone_label.text = "Stone: " + str(ResourceSystem.get_resource("stone"))
	food_label.text = "Food: " + str(ResourceSystem.get_resource("food"))


func _update_wave_display() -> void:
	wave_label.text = "Wave: " + str(GameFlow.current_wave) + " / " + str(WaveSystem.max_waves)


func _update_stage_display() -> void:
	stage_label.text = "Era: " + CivilizationStageSystem.get_current_stage_name()


func _update_state_display() -> void:
	var state_text: String = ""
	match GameFlow.current_state:
		GameFlow.GameState.MENU:
			state_text = "Menu"
		GameFlow.GameState.PREPARING:
			state_text = "Build Phase"
		GameFlow.GameState.WAVE_ACTIVE:
			state_text = "Wave Active"
		GameFlow.GameState.WAVE_COMPLETE:
			state_text = "Wave Complete"
		GameFlow.GameState.BOSS:
			state_text = "BOSS WAVE"
		GameFlow.GameState.GAME_OVER:
			state_text = "Game Over"
		GameFlow.GameState.VICTORY:
			state_text = "Victory!"
	state_label.text = state_text


func _on_resource_changed(type: String, new_amount: int) -> void:
	match type:
		"gold":
			gold_label.text = "Gold: " + str(new_amount)
		"wood":
			wood_label.text = "Wood: " + str(new_amount)
		"stone":
			stone_label.text = "Stone: " + str(new_amount)
		"food":
			food_label.text = "Food: " + str(new_amount)


func _on_state_changed(old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	_update_state_display()
	_update_wave_display()


func _on_wave_started(wave_num: int) -> void:
	_update_wave_display()


func _on_stage_changed(new_stage: int, stage_name: String) -> void:
	stage_label.text = "Era: " + stage_name


func _on_core_health_changed(new_health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = new_health
	health_label.text = str(new_health) + " / " + str(max_health)
