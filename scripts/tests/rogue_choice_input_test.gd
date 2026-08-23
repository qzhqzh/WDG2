extends SceneTree

enum State { MENU, PREPARING, WAVE_ACTIVE, WAVE_COMPLETE, BOSS, GAME_OVER, VICTORY }


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_file("res://scenes/main/main.tscn")
	await process_frame
	await process_frame
	current_scene.start_new_game()
	await process_frame
	await process_frame

	var world: Node = get_first_node_in_group("game_world")
	var game_flow: Node = root.get_node("GameFlow")
	if world == null:
		push_error("[FAIL] 主游戏场景未加载")
		quit(1)
		return

	game_flow.change_state(State.WAVE_COMPLETE)
	await process_frame
	await process_frame

	var panel: Control = world.rogue_choice_panel
	if not _descendants_ignore_mouse(panel.choice_button_1):
		push_error("[FAIL] 卡片内部仍有控件截获鼠标")
		quit(1)
		return
	panel.choice_button_1.pressed.emit()
	await process_frame
	await process_frame

	if game_flow.current_state == State.PREPARING and not panel.visible:
		print("[PASS] 点击卡片正文会完成选择并返回整备")
		quit(0)
	else:
		push_error("[FAIL] 点击卡片正文后仍停留在三选一界面")
		quit(1)


func _descendants_ignore_mouse(parent: Control) -> bool:
	for child in parent.get_children():
		if child is Control:
			if child.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				return false
			if not _descendants_ignore_mouse(child):
				return false
	return true
