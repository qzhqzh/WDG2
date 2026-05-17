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
	choice_button_1.pressed.connect(_on_choice_1_pressed)
	choice_button_2.pressed.connect(_on_choice_2_pressed)
	choice_button_3.pressed.connect(_on_choice_3_pressed)
	visible = false


func show_choices(choices: Array) -> void:
	current_choices = choices
	title_label.text = "Choose Your Reward"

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
	button.text = choice.get("name", "Unknown")
	button.visible = true
	desc_label.text = choice.get("description", "")
	desc_label.visible = true
	type_label.text = "[" + choice.get("type", "MISC") + "]"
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
