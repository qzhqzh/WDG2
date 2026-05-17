extends Control
class_name BuildMenu

## Build menu - shows available buildings for placement with resource costs

signal building_selected(building_id: String)

@onready var building_list: VBoxContainer = $PanelContainer/VBoxContainer/BuildingList
@onready var title_label: Label = $PanelContainer/VBoxContainer/TitleLabel
@onready var start_wave_button: Button = $PanelContainer/VBoxContainer/StartWaveButton

var building_buttons: Dictionary = {}  # building_id -> Button


func _ready() -> void:
	start_wave_button.pressed.connect(_on_start_wave_pressed)
	_refresh_building_list()
	ResourceSystem.resource_changed.connect(_on_resource_changed)
	GameFlow.state_changed.connect(_on_state_changed)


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
	button.text = config.get("name", building_id) + " - " + cost_text
	button.pressed.connect(_on_building_button_pressed.bind(building_id))
	building_list.add_child(button)
	building_buttons[building_id] = button


func _format_cost(cost: Dictionary) -> String:
	var parts: Array = []
	for resource_type in cost.keys():
		parts.append(resource_type.capitalize() + ": " + str(cost[resource_type]))
	return ", ".join(parts) if not parts.is_empty() else "Free"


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
			WaveSystem.start_wave()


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
			_refresh_building_list()
		GameFlow.GameState.WAVE_ACTIVE, GameFlow.GameState.BOSS:
			visible = false
		GameFlow.GameState.WAVE_COMPLETE:
			visible = false
		_:
			visible = false
