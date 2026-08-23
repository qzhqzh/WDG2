extends Control
class_name EntityDossierPanel

## In-battle archive for the active historical slice. It can be opened from the
## HUD or by clicking a placed building, an enemy, or the civilization core.

const RIFT_MATTE_SHADER: Shader = preload("res://assets/shaders/rift_matte_key.gdshader")

var _panel: PanelContainer
var _scenario_label: Label
var _section_label: Label
var _tab_row: HBoxContainer
var _index_list: VBoxContainer
var _portrait: TextureRect
var _kind_label: Label
var _title_label: Label
var _role_label: Label
var _stats_label: Label
var _summary_label: Label
var _history_label: Label
var _boundary_label: Label
var _story_label: Label
var _quote_label: Label
var _sources_label: Label
var _current_category: String = "scene"
var _selected_entry_id: String = ""
var _dynamic_entry_data: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _index_buttons: Dictionary = {}
var _restore_paused: bool = false

const CATEGORY_LABELS := {
	"scene": "本卷",
	"character": "人物",
	"building": "工造",
	"enemy": "时潮",
	"core": "纪元锚",
}
const RESOURCE_LABELS := {"gold": "金", "wood": "木", "stone": "石", "food": "粮"}
const TRAIT_LABELS := {"swift": "疾速", "vital": "强韧", "armored": "重甲", "aura": "光环", "elite": "精英"}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_interface()
	visible = false


func show_archive(category: String = "scene", entry_id: String = "") -> void:
	_restore_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	_dynamic_entry_data.clear()
	_refresh_scenario_header()
	_show_category(category, entry_id)


func show_building(building: Node2D) -> void:
	if building == null or not is_instance_valid(building):
		return
	_dynamic_entry_data = building.get_info() if building.has_method("get_info") else {}
	show_archive("building", str(building.get("building_id")))
	_dynamic_entry_data = building.get_info() if building.has_method("get_info") else {}
	_show_entry(ScenarioSystem.get_building_profile(str(building.get("building_id"))))


func show_enemy(enemy: Node2D) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	_dynamic_entry_data = enemy.get_info() if enemy.has_method("get_info") else {}
	show_archive("enemy", str(enemy.get("enemy_id")))
	_dynamic_entry_data = enemy.get_info() if enemy.has_method("get_info") else {}
	_show_entry(ScenarioSystem.get_enemy_profile(str(enemy.get("enemy_id"))))


func show_core(core: Node2D) -> void:
	if core == null or not is_instance_valid(core):
		return
	_dynamic_entry_data = core.get_info() if core.has_method("get_info") else {}
	show_archive("core", "CivilizationCore")
	_dynamic_entry_data = core.get_info() if core.has_method("get_info") else {}
	_show_entry(ScenarioSystem.get_core_profile())


func show_rift(rift: Node2D) -> void:
	if rift == null or not is_instance_valid(rift):
		return
	_dynamic_entry_data = rift.get_info() if rift.has_method("get_info") else {}
	var profile: Dictionary = rift.get_profile() if rift.has_method("get_profile") else ScenarioSystem.get_rift_profile()
	show_archive("scene", str(profile.get("id", "")))
	_dynamic_entry_data = rift.get_info() if rift.has_method("get_info") else {}
	_show_entry(profile)


func hide_archive() -> void:
	visible = false
	get_tree().paused = _restore_paused


func is_archive_open() -> bool:
	return visible


func _build_interface() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.name = "Backdrop"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.018, 0.024, 0.022, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_backdrop_gui_input)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_panel.anchor_left = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -910.0
	_panel.offset_right = -20.0
	_panel.offset_top = 20.0
	_panel.offset_bottom = -20.0
	add_child(_panel)
	_style_panel(_panel)

	var outer_margin := MarginContainer.new()
	outer_margin.add_theme_constant_override("margin_left", 28)
	outer_margin.add_theme_constant_override("margin_top", 22)
	outer_margin.add_theme_constant_override("margin_right", 28)
	outer_margin.add_theme_constant_override("margin_bottom", 22)
	_panel.add_child(outer_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	outer_margin.add_child(root_vbox)

	var header := HBoxContainer.new()
	header.custom_minimum_size = Vector2(0, 56)
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	var title_stack := VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_stack)
	_section_label = Label.new()
	_section_label.text = "卷内档案"
	_section_label.add_theme_color_override("font_color", Color("#efc66e"))
	_section_label.add_theme_font_size_override("font_size", 26)
	title_stack.add_child(_section_label)
	_scenario_label = Label.new()
	_scenario_label.add_theme_color_override("font_color", Color("#78aaa1"))
	_scenario_label.add_theme_font_size_override("font_size", 15)
	title_stack.add_child(_scenario_label)

	var close_button := Button.new()
	close_button.custom_minimum_size = Vector2(116, 48)
	close_button.text = "合卷  Esc"
	close_button.pressed.connect(hide_archive)
	_style_small_button(close_button)
	header.add_child(close_button)

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(_tab_row)
	for category in CATEGORY_LABELS.keys():
		var tab := Button.new()
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(142, 42)
		tab.text = CATEGORY_LABELS[category]
		tab.pressed.connect(_show_category.bind(category, ""))
		_style_tab_button(tab)
		_tab_row.add_child(tab)
		_tab_buttons[category] = tab

	var separator := HSeparator.new()
	root_vbox.add_child(separator)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root_vbox.add_child(body)

	var index_scroll := ScrollContainer.new()
	index_scroll.custom_minimum_size = Vector2(210, 0)
	index_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(index_scroll)
	_index_list = VBoxContainer.new()
	_index_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_index_list.add_theme_constant_override("separation", 8)
	index_scroll.add_child(_index_list)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(detail_scroll)

	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 10)
	detail_scroll.add_child(detail)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(0, 285)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(_portrait)

	_kind_label = Label.new()
	_kind_label.add_theme_color_override("font_color", Color("#78aaa1"))
	_kind_label.add_theme_font_size_override("font_size", 15)
	detail.add_child(_kind_label)
	_title_label = Label.new()
	_title_label.add_theme_color_override("font_color", Color("#f0ca73"))
	_title_label.add_theme_font_size_override("font_size", 34)
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(_title_label)
	_role_label = _make_wrapped_label(Color("#d3c8aa"), 18)
	detail.add_child(_role_label)
	_stats_label = _make_wrapped_label(Color("#e4b85f"), 17)
	detail.add_child(_stats_label)

	_add_detail_heading(detail, "档案摘要")
	_summary_label = _make_wrapped_label(Color("#d7d1bf"), 17)
	detail.add_child(_summary_label)
	_add_detail_heading(detail, "史实语境")
	_history_label = _make_wrapped_label(Color("#babbae"), 16)
	detail.add_child(_history_label)
	_add_detail_heading(detail, "证据与演绎边界")
	_boundary_label = _make_wrapped_label(Color("#9fb5ae"), 16)
	detail.add_child(_boundary_label)
	_add_detail_heading(detail, "与主线的关系")
	_story_label = _make_wrapped_label(Color("#c9b98f"), 16)
	detail.add_child(_story_label)
	_quote_label = _make_wrapped_label(Color("#e6c875"), 18)
	_quote_label.add_theme_stylebox_override("normal", _make_quote_style())
	detail.add_child(_quote_label)
	_sources_label = _make_wrapped_label(Color("#767f78"), 14)
	detail.add_child(_sources_label)

	var footer := Label.new()
	footer.text = "提示｜左键点击场上的建筑、敌人、时潮裂隙或纪元锚，可直接查看实时数据。打开档案时战斗暂停。"
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_theme_color_override("font_color", Color("#777c72"))
	footer.add_theme_font_size_override("font_size", 14)
	root_vbox.add_child(footer)


func _refresh_scenario_header() -> void:
	var scenario := ScenarioSystem.get_current_scenario()
	_scenario_label.text = "%s  ·  %s  ·  %s" % [
		scenario.get("title", "未命名时层"),
		scenario.get("location", "坐标未知"),
		scenario.get("development_status", "开发试映"),
	]


func _show_category(category: String, preferred_id: String = "") -> void:
	_current_category = category if CATEGORY_LABELS.has(category) else "scene"
	_dynamic_entry_data.clear()
	for tab_category in _tab_buttons.keys():
		(_tab_buttons[tab_category] as Button).button_pressed = tab_category == _current_category
	_populate_index(_current_category)
	var entries := _get_entries(_current_category)
	if entries.is_empty():
		_clear_detail()
		return
	var selected := entries[0] as Dictionary
	for entry in entries:
		if entry.get("id", "") == preferred_id:
			selected = entry
			break
	_show_entry(selected)


func _populate_index(category: String) -> void:
	for child in _index_list.get_children():
		child.queue_free()
	_index_buttons.clear()
	for entry in _get_entries(category):
		var button := Button.new()
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(198, 62)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%s\n%s" % [entry.get("name", entry.get("title", "未命名")), entry.get("role", entry.get("location", ""))]
		button.tooltip_text = entry.get("summary", entry.get("description", ""))
		button.pressed.connect(_on_index_pressed.bind(entry))
		_style_index_button(button)
		_index_list.add_child(button)
		_index_buttons[entry.get("id", "")] = button


func _get_entries(category: String) -> Array:
	if category == "scene":
		var scenario := ScenarioSystem.get_current_scenario()
		var rule: Dictionary = scenario.get("playtest_rule", {})
		var story_body := str(scenario.get("story_summary", ""))
		if not rule.is_empty():
			story_body += "\n\n【开发变奏 · %s】%s" % [rule.get("name", "基础规则"), rule.get("description", "")]
		var entries: Array = [{
			"id": scenario.get("id", "scene"),
			"category": "scene",
			"name": scenario.get("title", "未命名时层"),
			"role": scenario.get("location", ""),
			"portrait": scenario.get("environment_texture", ""),
			"summary": scenario.get("objective", ""),
			"body": story_body,
			"historical_context": scenario.get("historical_note", ""),
			"evidence_boundary": "证据层｜%s\n关卡变奏只用于玩法验证，不属于历史事实。" % _join_values(scenario.get("evidence_tags", [])),
			"story_link": scenario.get("tagline", ""),
			"sources": scenario.get("sources", []),
		}]
		var rift_profile := ScenarioSystem.get_rift_profile()
		if not rift_profile.is_empty():
			entries.append(rift_profile)
		return entries
	return ScenarioSystem.get_catalog_entries(category)


func _on_index_pressed(entry: Dictionary) -> void:
	_dynamic_entry_data.clear()
	_show_entry(entry)


func _show_entry(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	_selected_entry_id = str(entry.get("id", ""))
	for entry_id in _index_buttons.keys():
		(_index_buttons[entry_id] as Button).button_pressed = entry_id == _selected_entry_id
	var category := str(entry.get("category", _current_category))
	_kind_label.text = "时潮裂隙" if category == "rift" else CATEGORY_LABELS.get(category, "档案")
	_title_label.text = str(entry.get("name", entry.get("title", "未命名")))
	_role_label.text = str(entry.get("role", ""))
	_stats_label.text = _format_stats(entry, _dynamic_entry_data)
	_stats_label.visible = not _stats_label.text.is_empty()
	_summary_label.text = str(entry.get("body", entry.get("summary", entry.get("description", "资料整理中"))))
	var archive: Dictionary = entry.get("archive", {})
	_history_label.text = str(entry.get("historical_context", entry.get("history_note", archive.get("history_note", "本轮探索尚未整理更多史实信息。"))))
	_boundary_label.text = str(entry.get("evidence_boundary", archive.get("evidence_boundary", "当前为玩法原型，形制与数值不作为史实结论。")))
	_story_label.text = str(entry.get("story_link", "该对象属于当前时层的战斗与叙事系统。"))
	var quote := str(entry.get("quote", ""))
	_quote_label.text = "“%s”" % quote if not quote.is_empty() else ""
	_quote_label.visible = not quote.is_empty()
	_sources_label.text = _format_sources(entry.get("sources", []))
	_sources_label.visible = not _sources_label.text.is_empty()
	_portrait.material = null
	if category == "building":
		_portrait.texture = BuildingSystem.get_building_texture(str(entry.get("id", "")))
		_portrait.visible = _portrait.texture != null
	else:
		_set_portrait(str(entry.get("portrait", entry.get("icon", ""))), bool(entry.get("matte_key", false)))


func _set_portrait(path: String, matte_key: bool = false) -> void:
	_portrait.texture = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	_portrait.material = null
	if matte_key and _portrait.texture != null:
		var matte_material := ShaderMaterial.new()
		matte_material.shader = RIFT_MATTE_SHADER
		_portrait.material = matte_material
	_portrait.visible = _portrait.texture != null


func _format_stats(entry: Dictionary, dynamic_data: Dictionary) -> String:
	var category := str(entry.get("category", _current_category))
	match category:
		"building":
			var health := int(dynamic_data.get("health", entry.get("health", 0)))
			var max_health := int(dynamic_data.get("max_health", entry.get("health", 0)))
			var parts := PackedStringArray(["耐久 %d/%d" % [health, max_health]])
			if int(entry.get("attack_damage", 0)) > 0:
				parts.append("伤害 %d" % int(dynamic_data.get("attack_damage", entry.get("attack_damage", 0))))
				parts.append("射程 %.1f格" % float(dynamic_data.get("attack_range", entry.get("attack_range", 0.0))))
				parts.append("攻速 %.1f/秒" % float(dynamic_data.get("attack_speed", entry.get("attack_speed", 0.0))))
			parts.append("造价 %s" % _format_cost(entry.get("cost", {})))
			return "  ·  ".join(parts)
		"enemy":
			var enemy_parts := PackedStringArray([
				"生命 %d/%d" % [int(dynamic_data.get("health", entry.get("health", 0))), int(dynamic_data.get("max_health", entry.get("health", 0)))],
				"速度 %d" % int(entry.get("speed", 0)),
				"伤害 %d" % int(entry.get("damage", 0)),
				"护甲 %d" % int(entry.get("armor", 0)),
			])
			var traits: Array = entry.get("traits", [])
			if not traits.is_empty():
				var trait_names := PackedStringArray()
				for marker_id in traits:
					trait_names.append(TRAIT_LABELS.get(marker_id, str(marker_id)))
				enemy_parts.append("印记 %s" % " / ".join(trait_names))
			return "  ·  ".join(enemy_parts)
		"core":
			return "完整度 %d/%d  ·  防御 %d  ·  再生 %.1f/秒" % [
				int(dynamic_data.get("current_health", 500)),
				int(dynamic_data.get("max_health", 500)),
				int(dynamic_data.get("defense_bonus", 0)),
				float(dynamic_data.get("regeneration_rate", 0.0)),
			]
		"rift":
			var state := "活跃" if bool(dynamic_data.get("wave_active", false)) else "休眠"
			return "状态 %s  ·  本局已投放 %d 个时潮单位  ·  能量 %d%%" % [
				state,
				int(dynamic_data.get("spawned_count", 0)),
				int(round(float(dynamic_data.get("energy_level", 0.18)) * 100.0)),
			]
		_:
			return ""


func _format_cost(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for resource_type in cost.keys():
		parts.append("%s%d" % [RESOURCE_LABELS.get(resource_type, str(resource_type)), int(cost[resource_type])])
	return "、".join(parts) if not parts.is_empty() else "免费"


func _format_sources(sources: Array) -> String:
	if sources.is_empty():
		return ""
	var labels := PackedStringArray()
	for source in sources:
		labels.append(str(source.get("label", "未命名资料")))
	return "史料参照｜%s" % " · ".join(labels)


func _join_values(values: Array) -> String:
	var strings := PackedStringArray()
	for value in values:
		strings.append(str(value))
	return " · ".join(strings)


func _clear_detail() -> void:
	_title_label.text = "暂无档案"
	_role_label.text = ""
	_stats_label.text = ""
	_summary_label.text = "该分类尚未加入本次纵向切片。"
	_history_label.text = ""
	_boundary_label.text = ""
	_story_label.text = ""
	_quote_label.visible = false
	_sources_label.visible = false
	_portrait.material = null
	_portrait.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide_archive()
		get_viewport().set_input_as_handled()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		hide_archive()
		accept_event()


func _make_wrapped_label(color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("line_spacing", 6)
	return label


func _add_detail_heading(parent: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("#9b7b43"))
	label.add_theme_font_size_override("font_size", 15)
	parent.add_child(label)


func _style_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0d1210f8")
	style.border_color = Color("#a27a36")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.62)
	style.shadow_size = 22
	panel.add_theme_stylebox_override("panel", style)


func _style_small_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#252c26")
	normal.border_color = Color("#615c48")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	var hover := normal.duplicate()
	hover.bg_color = Color("#39443a")
	hover.border_color = Color("#c69a4b")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", Color("#ddd3ba"))


func _style_tab_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#181e1a")
	normal.border_color = Color("#40463d")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	var hover := normal.duplicate()
	hover.bg_color = Color("#29342c")
	hover.border_color = Color("#8c7546")
	var pressed := hover.duplicate()
	pressed.bg_color = Color("#423722")
	pressed.border_color = Color("#d0a251")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color("#b9b7a9"))
	button.add_theme_color_override("font_pressed_color", Color("#f2ce7d"))


func _style_index_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#171c18")
	normal.border_color = Color("#343a33")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 12.0
	var hover := normal.duplicate()
	hover.bg_color = Color("#263129")
	hover.border_color = Color("#897243")
	var pressed := hover.duplicate()
	pressed.bg_color = Color("#3d3524")
	pressed.border_color = Color("#c99b49")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color("#bfc0b2"))
	button.add_theme_color_override("font_pressed_color", Color("#f0ca77"))
	button.add_theme_font_size_override("font_size", 15)


func _make_quote_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#332915aa")
	style.border_color = Color("#8e6d35")
	style.border_width_left = 3
	style.content_margin_left = 14.0
	style.content_margin_top = 10.0
	style.content_margin_right = 14.0
	style.content_margin_bottom = 10.0
	return style
