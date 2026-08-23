extends Control
class_name StoryArchivePanel

@onready var panel_container: PanelContainer = $PanelContainer
@onready var entry_list: VBoxContainer = $PanelContainer/VBox/HeaderAndBody/Body/EntryScroll/EntryList
@onready var progress_label: Label = $PanelContainer/VBox/HeaderAndBody/Header/ProgressLabel
@onready var close_button: Button = $PanelContainer/VBox/HeaderAndBody/Header/CloseButton
@onready var era_label: Label = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/EraLabel
@onready var title_label: Label = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/TitleLabel
@onready var status_label: Label = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/StatusLabel
@onready var evidence_label: Label = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/EvidenceLabel
@onready var summary_label: Label = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/SummaryLabel
@onready var civilization_header: Label = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/CivilizationHeader
@onready var civilization_scroll: ScrollContainer = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/CivilizationScroll
@onready var civilization_list: HBoxContainer = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/CivilizationScroll/CivilizationList
@onready var parallel_label: Label = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/ParallelLabel
@onready var body_label: Label = $PanelContainer/VBox/HeaderAndBody/Body/Detail/DetailVBox/BodyScroll/BodyLabel

var entry_buttons: Dictionary = {}
var selected_entry_id: String = ""


func _ready() -> void:
	close_button.pressed.connect(hide_archive)
	StoryArchiveSystem.archive_updated.connect(_on_archive_updated)
	_apply_theme()
	_refresh_entries()


func show_archive() -> void:
	visible = true
	_refresh_entries()
	if selected_entry_id.is_empty() or not StoryArchiveSystem.is_unlocked(selected_entry_id):
		_select_first_unlocked()


func hide_archive() -> void:
	visible = false


func _refresh_entries() -> void:
	for child in entry_list.get_children():
		child.queue_free()
	entry_buttons.clear()
	var display_entries := StoryArchiveSystem.get_display_entries()
	for entry in display_entries:
		_add_entry_button(entry)
	progress_label.text = "已抵达  %d / %d 时层" % [
		StoryArchiveSystem.get_unlocked_period_count(),
		StoryArchiveSystem.get_period_count()
	]
	if not selected_entry_id.is_empty():
		_show_entry(selected_entry_id)


func _add_entry_button(entry: Dictionary) -> void:
	var entry_id: String = entry.get("id", "")
	var unlocked := StoryArchiveSystem.is_unlocked(entry_id)
	var button := Button.new()
	button.custom_minimum_size = Vector2(390, 72)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if unlocked:
		button.text = "%s\n%s" % [entry.get("order_label", "残卷"), entry.get("title", "未命名")]
	elif entry.get("show_title_when_locked", false):
		button.text = "%s\n%s · 未抵达" % [entry.get("order_label", "时层"), entry.get("title", "未命名")]
	else:
		button.text = "%s\n尚未抵达" % entry.get("order_label", "残卷")
	button.tooltip_text = entry.get("summary", "") if unlocked else "继续推进游戏以打捞此段历史"
	button.pressed.connect(_show_entry.bind(entry_id))
	_style_entry_button(button, unlocked)
	entry_list.add_child(button)
	entry_buttons[entry_id] = button


func _show_entry(entry_id: String) -> void:
	var entry := StoryArchiveSystem.get_entry(entry_id)
	if entry.is_empty():
		return
	selected_entry_id = entry_id
	var selected_button_id := entry_id
	if entry.get("category", "") == "civilization":
		selected_button_id = entry.get("period_id", "")
	for button_id in entry_buttons.keys():
		var button: Button = entry_buttons[button_id]
		button.button_pressed = button_id == selected_button_id
	if not StoryArchiveSystem.is_unlocked(entry_id):
		era_label.text = entry.get("era", "史河坐标未知") if entry.get("show_title_when_locked", false) else "史河坐标未知"
		title_label.text = entry.get("title", "尚未抵达") if entry.get("show_title_when_locked", false) else "尚未抵达"
		status_label.text = "该段历史仍沉在未探索的河层中"
		evidence_label.text = "内容锁定"
		summary_label.text = "继续完成前序时代，才能看见这里曾经发生过什么。"
		body_label.text = "未玩到的时代不会提前展示人物、灾难、建筑或隐藏真相。"
		_clear_civilizations()
		parallel_label.visible = false
		return
	var category: String = entry.get("category", "")
	if category == "civilization":
		var period := StoryArchiveSystem.get_period(entry.get("period_id", ""))
		_show_civilization(entry, period)
	else:
		era_label.text = entry.get("era", "年代未知")
		title_label.text = entry.get("title", "未命名残卷")
		status_label.text = entry.get("status", "已打捞")
		evidence_label.text = _format_evidence(entry.get("evidence_tags", []))
		summary_label.text = entry.get("summary", "")
		body_label.text = entry.get("body", "")
		if category == "period":
			_populate_civilizations(entry)
			_show_parallel(entry)
		else:
			_clear_civilizations()
			parallel_label.visible = false


func _show_civilization(civilization: Dictionary, period: Dictionary) -> void:
	era_label.text = "%s · %s" % [civilization.get("region", "区域未知"), period.get("era", "年代未知")]
	title_label.text = civilization.get("name", "未命名文明")
	status_label.text = civilization.get("kind", "文明节点")
	evidence_label.text = _format_evidence(period.get("evidence_tags", []))
	summary_label.text = civilization.get("summary", "")
	body_label.text = "兴起\n%s\n\n鼎盛与特点\n%s\n\n终局与流变\n%s\n\n遗产去向\n%s" % [
		civilization.get("rise", "资料整理中"),
		civilization.get("zenith", "资料整理中"),
		civilization.get("transition", "资料整理中"),
		civilization.get("legacy", "资料整理中")
	]
	_populate_civilizations(period)
	_show_parallel(period)


func _populate_civilizations(period: Dictionary) -> void:
	_clear_civilizations()
	var period_civilizations: Array = StoryArchiveSystem.get_civilizations_for_period(period.get("id", ""))
	if period_civilizations.is_empty():
		return
	civilization_header.visible = true
	civilization_scroll.visible = true
	for civilization in period_civilizations:
		var button := Button.new()
		button.custom_minimum_size = Vector2(150, 42)
		button.text = civilization.get("name", "未命名节点")
		button.tooltip_text = civilization.get("summary", "")
		button.pressed.connect(_show_entry.bind(civilization.get("id", "")))
		_style_civilization_button(button)
		civilization_list.add_child(button)


func _clear_civilizations() -> void:
	for child in civilization_list.get_children():
		child.queue_free()
	civilization_header.visible = false
	civilization_scroll.visible = false


func _show_parallel(period: Dictionary) -> void:
	var parallel: Array = period.get("parallel", [])
	parallel_label.visible = not parallel.is_empty()
	parallel_label.text = "同期世界｜%s" % _join_values(parallel) if not parallel.is_empty() else ""


func _format_evidence(tags: Array) -> String:
	return "证据层｜%s" % _join_values(tags) if not tags.is_empty() else "证据层｜待整理"


func _join_values(values: Array) -> String:
	var strings := PackedStringArray()
	for value in values:
		strings.append(str(value))
	return " · ".join(strings)


func _select_first_unlocked() -> void:
	for entry in StoryArchiveSystem.get_display_entries():
		var entry_id: String = entry.get("id", "")
		if StoryArchiveSystem.is_unlocked(entry_id):
			_show_entry(entry_id)
			return


func _on_archive_updated(entry_id: String) -> void:
	_refresh_entries()
	_show_entry(entry_id)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide_archive()
		get_viewport().set_input_as_handled()


func _apply_theme() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#101511f5")
	panel_style.border_color = Color("#a77c36")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(10)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	panel_style.shadow_size = 18
	panel_container.add_theme_stylebox_override("panel", panel_style)
	title_label.add_theme_color_override("font_color", Color("#efc66e"))
	summary_label.add_theme_color_override("font_color", Color("#d7c9a8"))
	body_label.add_theme_color_override("font_color", Color("#b9b7aa"))
	era_label.add_theme_color_override("font_color", Color("#78a9a0"))
	status_label.add_theme_color_override("font_color", Color("#8d8877"))

	var close_normal := StyleBoxFlat.new()
	close_normal.bg_color = Color("#252b25")
	close_normal.border_color = Color("#645d45")
	close_normal.set_border_width_all(1)
	close_normal.set_corner_radius_all(6)
	var close_hover := close_normal.duplicate()
	close_hover.bg_color = Color("#3a4338")
	close_hover.border_color = Color("#c79b4e")
	close_button.add_theme_stylebox_override("normal", close_normal)
	close_button.add_theme_stylebox_override("hover", close_hover)
	close_button.add_theme_stylebox_override("pressed", close_hover)


func _style_entry_button(button: Button, unlocked: bool) -> void:
	button.toggle_mode = true
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#1b211c") if unlocked else Color("#151815")
	normal.border_color = Color("#5c5947") if unlocked else Color("#2d302b")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 18.0
	var hover := normal.duplicate()
	hover.bg_color = Color("#2b342b") if unlocked else Color("#1c201c")
	hover.border_color = Color("#b38844") if unlocked else Color("#50534c")
	var pressed := hover.duplicate()
	pressed.bg_color = Color("#3a3424") if unlocked else Color("#242723")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color("#dfd4b9") if unlocked else Color("#66685f"))
	button.add_theme_color_override("font_hover_color", Color("#f0cd82") if unlocked else Color("#85877d"))
	button.add_theme_font_size_override("font_size", 18)


func _style_civilization_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#202820")
	normal.border_color = Color("#596a58")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	var hover := normal.duplicate()
	hover.bg_color = Color("#354235")
	hover.border_color = Color("#d0a454")
	var pressed := hover.duplicate()
	pressed.bg_color = Color("#453a27")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color("#d9d2b9"))
	button.add_theme_color_override("font_hover_color", Color("#f3cd79"))
	button.add_theme_font_size_override("font_size", 16)
