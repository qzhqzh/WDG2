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
	var audio_director: Node = root.get_node_or_null("AudioDirector")
	_check(audio_director != null, "音频导演已注册为全局系统")
	if audio_director == null:
		quit(1)
		return

	for bus_name in [&"Music", &"SFX", &"Ambience", &"UI"]:
		_check(AudioServer.get_bus_index(bus_name) >= 0, "%s 音频总线存在" % bus_name)

	for cue_id in [
		&"ui_confirm", &"choice_select", &"wave_start", &"build_place",
		&"arrow_release", &"arrow_impact", &"stone_launch", &"stone_impact",
		&"enemy_hit", &"enemy_death", &"core_hit", &"victory", &"defeat",
	]:
		_check(audio_director.has_cue(cue_id), "%s 音效已加载" % cue_id)

	change_scene_to_file("res://scenes/main/main.tscn")
	await process_frame
	await process_frame
	_check(audio_director._current_music_id == &"menu", "主菜单音乐自动开始")
	var menu_stream: AudioStream = audio_director._music_players[audio_director._active_music_player].stream
	_check(menu_stream is AudioStreamOggVorbis, "主菜单使用游戏化 Suno OGG")
	_check(menu_stream.resource_path.ends_with("wandai_tianque_menu_loop.ogg"), "舒展的 B 版用于主菜单与整备")
	if menu_stream is AudioStreamOggVorbis:
		_check((menu_stream as AudioStreamOggVorbis).loop, "主菜单音乐已启用循环")
		_check(is_equal_approx((menu_stream as AudioStreamOggVorbis).loop_offset, 7.362), "主菜单循环跳过一次性引子")
	_check(audio_director._ambience_player.playing, "环境声循环自动开始")
	_check(not get_nodes_in_group(&"audio_registered_button").is_empty(), "界面按钮自动绑定反馈音")

	audio_director.play_music(&"battle", 0.01)
	await create_timer(0.03).timeout
	var battle_stream: AudioStream = audio_director._music_players[audio_director._active_music_player].stream
	_check(battle_stream is AudioStreamOggVorbis, "战斗阶段使用游戏化 Suno OGG")
	_check(battle_stream.resource_path.ends_with("wandai_tianque_battle_loop.ogg"), "紧凑的 A 版用于战斗波次")
	if battle_stream is AudioStreamOggVorbis:
		_check((battle_stream as AudioStreamOggVorbis).loop, "战斗音乐已启用循环")
		_check(is_equal_approx((battle_stream as AudioStreamOggVorbis).loop_offset, 7.362), "战斗循环不会重播引子")

	audio_director.play_world_sfx(&"arrow_release", Vector2(960, 540))
	await process_frame
	var world_voice_playing := false
	for player in audio_director._world_players:
		world_voice_playing = world_voice_playing or player.playing
	_check(world_voice_playing, "世界音效可以从对象位置播放")

	if failures.is_empty():
		print("[PASS] audio regression test completed")
		quit(0)
	else:
		quit(1)
