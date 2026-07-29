extends Control
class_name RogueChoicePanel

## Post-wave rogue choice panel - displays 3 choices for player to pick 1

signal choice_selected(choice: Dictionary)

@onready var title_label: Label = $PanelContainer/VBoxContainer/TitleLabel
@onready var choices_container: HBoxContainer = $PanelContainer/VBoxContainer/ChoicesContainer
@onready var choice_button_1: Button = $PanelContainer/VBoxContainer/ChoicesContainer/Choice1/Button
@onready var choice_button_2: Button = $PanelContainer/VBoxContainer/ChoicesContainer/Choice2/Button
@onready var choice_button_3: Button = $PanelContainer/VBoxContainer/ChoicesContainer/Choice3/Button
@onready var desc_label_1: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice1/Description
@onready var desc_label_2: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice2/Description
@onready var desc_label_3: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice3/Description
@onready var type_label_1: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice1/TypeLabel
@onready var type_label_2: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice2/TypeLabel
@onready var type_label_3: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice3/TypeLabel

var current_choices: Array = []


func _ready() -> void:
	_apply_theme()
	choice_button_1.pressed.connect(_on_choice_1_pressed)
	choice_button_2.pressed.connect(_on_choice_2_pressed)
	choice_button_3.pressed.connect(_on_choice_3_pressed)
	visible = false


func show_choices(choices: Array) -> void:
	current_choices = choices
	title_label.text = "选择一项文明强化"

	_update_choice_display(0, choice_button_1, desc_label_1, type_label_1)
	_update_choice_display(1, choice_button_2, desc_label_2, type_label_2)
	_update_choice_display(2, choice_button_3, desc_label_3, type_label_3)

	visible = true


func _update_choice_display(index: int, button: Button, desc_label: Label, type_label: Label) -> void:
	if index >= current_choices.size():
		button.visible = false
		desc_label.visible = false
		type_label.visible = false
		return

	var choice: Dictionary = current_choices[index]
	button.text = ConfigSystem.get_content_name(choice)
	button.visible = true
	desc_label.text = ConfigSystem.get_content_description(choice)
	desc_label.visible = true
	type_label.text = _format_type(choice.get("type", "MISC"))
	type_label.visible = true


func _on_choice_1_pressed() -> void:
	_select_choice(0)


func _on_choice_2_pressed() -> void:
	_select_choice(1)


func _on_choice_3_pressed() -> void:
	_select_choice(2)


func _select_choice(index: int) -> void:
	if index < 0 or index >= current_choices.size():
		return
	var choice: Dictionary = current_choices[index]
	choice_selected.emit(choice)
	visible = false


func _format_type(choice_type: String) -> String:
	var names := {
		"BUILDING_UNLOCK": "建筑蓝图",
		"RESOURCE_BONUS": "即时资源",
		"STAT_UPGRADE": "持续强化",
		"TECH_UNLOCK": "科技协同",
		"SPECIAL_ABILITY": "文明恢复"
	}
	return names.get(choice_type, "特殊选择")


func _apply_theme() -> void:
	var panel := $PanelContainer as PanelContainer
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#18130F")
	panel_style.border_color = Color("#E9A83A")
	panel_style.set_border_width_all(1)
	panel_style.content_margin_left = 32
	panel_style.content_margin_right = 32
	panel_style.content_margin_top = 28
	panel_style.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", panel_style)
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.add_theme_color_override("font_color", Color("#F2E9DC"))
	$PanelContainer/VBoxContainer.add_theme_constant_override("separation", 28)
	choices_container.add_theme_constant_override("separation", 26)
	for button in [choice_button_1, choice_button_2, choice_button_3]:
		button.custom_minimum_size = Vector2(0, 64)
		button.add_theme_font_size_override("font_size", 18)
	for label in [desc_label_1, desc_label_2, desc_label_3]:
		label.add_theme_color_override("font_color", Color("#B6A898"))
		label.add_theme_font_size_override("font_size", 17)
	for label in [type_label_1, type_label_2, type_label_3]:
		label.add_theme_color_override("font_color", Color("#57B8C9"))
		label.add_theme_font_size_override("font_size", 15)
