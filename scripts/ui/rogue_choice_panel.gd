extends Control
class_name RogueChoicePanel

## Post-wave rogue choice panel - displays 3 choices for player to pick 1

signal choice_selected(choice: Dictionary)

@onready var title_label: Label = $PanelContainer/VBoxContainer/TitleLabel
@onready var choices_container: HBoxContainer = $PanelContainer/VBoxContainer/ChoicesContainer
@onready var choice_button_1: Button = $PanelContainer/VBoxContainer/ChoicesContainer/Choice1
@onready var choice_button_2: Button = $PanelContainer/VBoxContainer/ChoicesContainer/Choice2
@onready var choice_button_3: Button = $PanelContainer/VBoxContainer/ChoicesContainer/Choice3
@onready var choice_title_1: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice1/Content/VBox/Title
@onready var choice_title_2: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice2/Content/VBox/Title
@onready var choice_title_3: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice3/Content/VBox/Title
@onready var desc_label_1: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice1/Content/VBox/Description
@onready var desc_label_2: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice2/Content/VBox/Description
@onready var desc_label_3: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice3/Content/VBox/Description
@onready var type_label_1: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice1/Content/VBox/TypeLabel
@onready var type_label_2: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice2/Content/VBox/TypeLabel
@onready var type_label_3: Label = $PanelContainer/VBoxContainer/ChoicesContainer/Choice3/Content/VBox/TypeLabel

var current_choices: Array = []
var selection_locked: bool = false

const TYPE_NAMES := {
	"BUILDING_UNLOCK": "新建筑", "RESOURCE_BONUS": "资源", "STAT_UPGRADE": "强化",
	"TECH_UNLOCK": "科技", "SPECIAL_ABILITY": "奇迹",
}
const TYPE_ICONS := {
	"BUILDING_UNLOCK": "▣", "RESOURCE_BONUS": "◆", "STAT_UPGRADE": "▲",
	"TECH_UNLOCK": "✦", "SPECIAL_ABILITY": "✧",
}
const TYPE_COLORS := {
	"BUILDING_UNLOCK": Color("#88b88b"), "RESOURCE_BONUS": Color("#ddb45a"),
	"STAT_UPGRADE": Color("#db8062"), "TECH_UNLOCK": Color("#65b9b2"),
	"SPECIAL_ABILITY": Color("#b999df"),
}
const CHOICE_TEXT := {
	"unlock_stone_thrower": ["投石机蓝图", "解锁高伤害、低射速的投石机。"],
	"unlock_hunter_trap": ["猎人的经验", "解锁能够伤害并减速敌人的猎人陷阱。"],
	"unlock_healing_hut": ["萨满祝福", "解锁可修复附近建筑的疗愈小屋。"],
	"unlock_food_gatherer": ["采集技艺", "解锁每波产出粮食的采集营地。"],
	"unlock_lumber_mill": ["伐木工艺", "解锁每波产出木材的伐木场。"],
	"unlock_barricade": ["加固壁垒", "解锁坚固的石质防御工事。"],
	"gold_bonus_small": ["浅层金脉", "立即获得 30 金。"],
	"gold_bonus_large": ["古代宝库", "立即获得 60 金。"],
	"wood_bonus_small": ["丰饶林地", "立即获得 25 木。"],
	"wood_bonus_large": ["木材储备", "立即获得 50 木。"],
	"stone_bonus_small": ["新露石脉", "立即获得 20 石。"],
	"stone_bonus_large": ["山中秘藏", "立即获得 40 石。"],
	"food_bonus": ["丰收之季", "立即获得 30 粮。"],
	"multi_resource_bonus": ["贸易商队", "立即获得每种资源各 15。"],
	"building_damage_up_1": ["锋锐箭簇", "所有攻击建筑伤害 +3。"],
	"building_damage_up_2": ["锻造武备", "所有攻击建筑伤害 +5。"],
	"building_range_up_1": ["鹰之瞳", "所有攻击建筑射程 +1 格。"],
	"building_range_up_2": ["千里眼", "所有攻击建筑射程 +2 格。"],
	"building_speed_up_1": ["连射操典", "所有攻击建筑攻速 +0.3。"],
	"building_health_up_1": ["夯实地基", "所有建筑最大生命 +30。"],
	"building_health_up_2": ["磐石根基", "所有建筑最大生命 +60。"],
	"core_health_up_1": ["核心加固", "文明核心最大生命 +50。"],
	"core_health_up_2": ["先祖结界", "文明核心最大生命 +100。"],
	"tech_double_shot": ["双矢齐发", "瞭望塔有 25% 概率连续射击两次。"],
	"tech_poison_arrows": ["淬毒箭", "箭矢攻击额外造成持续伤害。"],
	"tech_splash_damage": ["震裂石弹", "投石机对目标附近的敌人造成溅射伤害。"],
	"tech_trap_slow": ["黏滞陷阱", "猎人陷阱使敌人减速 50%，持续 3 秒。"],
	"tech_resource_gen": ["精益采集", "资源建筑的产量提高 50%。"],
	"special_heal_core": ["神谕复苏", "立即为文明核心恢复 100 点生命。"],
	"special_damage_all": ["天雷涤荡", "对场上所有敌人造成 25 点伤害。"],
	"special_heal_core_small": ["万物回春", "立即为文明核心恢复 50 点生命。"],
	"resource_wood_gen": ["樵夫营地", "每波开始时获得 8 木。"],
	"resource_gold_gen": ["税吏制度", "每波开始时获得 10 金。"],
	"resource_stone_gen": ["采石权", "每波开始时获得 6 石。"],
	"resource_food_gen": ["围猎场", "每波开始时获得 8 粮。"],
}


func _ready() -> void:
	_apply_visual_theme()
	# Every visible title/description lives inside the full-card Button.  Control
	# descendants default to stopping mouse events, so clicks on the actual text
	# never reached the Button.  Make the whole visual subtree transparent to
	# input and keep the card itself as the single hit target.
	_make_card_content_mouse_transparent(choice_button_1)
	_make_card_content_mouse_transparent(choice_button_2)
	_make_card_content_mouse_transparent(choice_button_3)
	choice_button_1.pressed.connect(_on_choice_1_pressed)
	choice_button_2.pressed.connect(_on_choice_2_pressed)
	choice_button_3.pressed.connect(_on_choice_3_pressed)
	visible = false


func show_choices(choices: Array) -> void:
	current_choices = choices
	selection_locked = false
	choice_button_1.disabled = false
	choice_button_2.disabled = false
	choice_button_3.disabled = false
	title_label.text = "时潮退去 · 三择其一"

	_update_choice_display(0, choice_button_1, choice_title_1, desc_label_1, type_label_1)
	_update_choice_display(1, choice_button_2, choice_title_2, desc_label_2, type_label_2)
	_update_choice_display(2, choice_button_3, choice_title_3, desc_label_3, type_label_3)

	visible = true


func _update_choice_display(index: int, button: Button, choice_title: Label, desc_label: Label, type_label: Label) -> void:
	if index >= current_choices.size():
		button.visible = false
		return

	var choice: Dictionary = current_choices[index]
	var localized: Array = CHOICE_TEXT.get(choice.get("id", ""), [choice.get("name", "未知抉择"), choice.get("description", "")])
	var choice_type: String = choice.get("type", "")
	var accent: Color = TYPE_COLORS.get(choice_type, Color("#d0c5a8"))
	button.text = ""
	button.visible = true
	choice_title.text = localized[0]
	choice_title.visible = true
	desc_label.text = localized[1]
	desc_label.visible = true
	type_label.text = "%s  %s" % [TYPE_ICONS.get(choice_type, "◆"), TYPE_NAMES.get(choice_type, "特殊")]
	type_label.add_theme_color_override("font_color", accent)
	type_label.visible = true
	_style_choice_card(button, accent)


func _on_choice_1_pressed() -> void:
	_select_choice(0)


func _on_choice_2_pressed() -> void:
	_select_choice(1)


func _on_choice_3_pressed() -> void:
	_select_choice(2)


func _select_choice(index: int) -> void:
	if selection_locked or index < 0 or index >= current_choices.size():
		return
	selection_locked = true
	choice_button_1.disabled = true
	choice_button_2.disabled = true
	choice_button_3.disabled = true
	var choice: Dictionary = current_choices[index]
	choice_selected.emit(choice)
	visible = false


func _make_card_content_mouse_transparent(card: Control) -> void:
	for child in card.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_make_card_content_mouse_transparent(child)


func _apply_visual_theme() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#101510fa")
	panel_style.border_color = Color("#9a7837")
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 32.0
	panel_style.content_margin_right = 32.0
	panel_style.content_margin_top = 26.0
	panel_style.content_margin_bottom = 30.0
	$PanelContainer.add_theme_stylebox_override("panel", panel_style)


func _style_choice_card(button: Button, accent: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#192019")
	normal.border_color = accent.darkened(0.42)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(9)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	normal.shadow_size = 8
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color("#272c22")
	hover.border_color = accent.lightened(0.12)
	hover.set_border_width_all(3)
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.2)
	hover.shadow_size = 12
	var pressed: StyleBoxFlat = hover.duplicate()
	pressed.bg_color = Color("#333124")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
