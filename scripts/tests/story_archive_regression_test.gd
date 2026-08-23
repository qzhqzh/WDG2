extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] " + message)


func _run() -> void:
	change_scene_to_file("res://scenes/main/main.tscn")
	await process_frame
	await process_frame
	var main: Node = current_scene
	var archive: Node = root.get_node("StoryArchiveSystem")

	_check(root.get_node("GameFlow").current_state == root.get_node("GameFlow").GameState.MENU, "启动后停留在主界面")
	_check(get_first_node_in_group("game_world") == null, "主界面不会在后台提前运行战斗")
	_check(archive.is_unlocked("prologue_history_river"), "序卷默认解锁")
	_check(archive.is_unlocked("anomaly_dragonbone_dream"), "零号异常概览默认解锁")
	_check(archive.get_period_count() == 30, "文明谱加载30个中国历史时层")
	_check(archive.get_civilizations_for_period("period_12_three_kingdoms").size() == 3, "三国时层保留魏蜀吴并行节点")
	_check(archive.get_civilizations_for_period("period_19_northern_song").size() == 3, "北宋辽西夏时层保留多政权节点")
	var visible_ids: Array[String] = []
	for entry in archive.get_display_entries():
		visible_ids.append(entry.get("id", ""))
	_check("hidden_machine_age" not in visible_ids, "AI 真实时代在满足隐藏条件前完全不可见")

	main.story_archive_panel.show_archive()
	await process_frame
	_check(main.story_archive_panel.visible, "主界面可以打开万代文明谱")
	_check(main.story_archive_panel.entry_buttons.size() >= 30, "文明谱展示30个时层与锁定状态")
	main.story_archive_panel._show_entry("period_30_digital_china")
	_check(main.story_archive_panel.title_label.text == "改革开放至数字社会", "锁定时层保留时间树标题")
	_check(main.story_archive_panel.body_label.text.contains("未玩到的时代"), "锁定时层不提前展示历史正文")

	archive.unlock_for_wave(2)
	_check(archive.is_unlocked("fragment_first_voice"), "达到对应波次后解锁剧情残片")
	archive.unlock_for_wave(10)
	_check(archive.is_unlocked("period_01_paleolithic"), "零号异常通关后解锁第一可信历史时层")
	_check(archive.is_unlocked("civ_01_east_asia_hunters"), "解锁时层会同步开放其中的文明节点")
	main.story_archive_panel._show_entry("period_01_paleolithic")
	_check(main.story_archive_panel.civilization_list.get_child_count() >= 1, "已解锁时层显示可选择文明节点")
	main.story_archive_panel._show_entry("civ_01_east_asia_hunters")
	_check(main.story_archive_panel.body_label.text.contains("终局与流变"), "文明详情展示兴起、鼎盛、流变与遗产")

	main.story_archive_panel.hide_archive()
	main.start_new_game()
	await process_frame
	await process_frame
	_check(get_first_node_in_group("game_world") != null, "点击开始续史后进入战场")

	if failures.is_empty():
		print("[PASS] story archive regression test completed")
		quit(0)
	else:
		quit(1)
