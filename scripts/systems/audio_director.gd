extends Node
class_name AudioDirectorClass

## Central music, ambience, UI, and gameplay sound coordinator.
##
## Gameplay code emits semantic cue names instead of owning AudioStreamPlayers.
## This keeps mixing, cooldowns, randomized variants, and future asset swaps in
## one place.

const MUSIC_STREAMS := {
	# B is the wider, more contemplative arrangement for menus and preparation.
	&"menu": preload("res://assets/audio/music/wandai_tianque_menu_loop.ogg"),
	# A is trimmed past its ambient intro so active waves begin with motion.
	&"battle": preload("res://assets/audio/music/wandai_tianque_battle_loop.ogg"),
}

# The processed files end in a two-bar tail-to-head crossfade. On subsequent
# passes, resume after that head section instead of replaying the one-time intro.
const MUSIC_LOOP_OFFSETS := {
	&"menu": 7.362,
	&"battle": 7.362,
}

const AMBIENCE_STREAM: AudioStream = preload("res://assets/audio/ambience/scroll_wind_and_embers.wav")

const SFX_STREAMS := {
	&"ui_hover": [preload("res://assets/audio/sfx/ui_hover.wav")],
	&"ui_confirm": [preload("res://assets/audio/sfx/ui_confirm.wav")],
	&"ui_back": [preload("res://assets/audio/sfx/ui_back.wav")],
	&"ui_error": [preload("res://assets/audio/sfx/ui_error.wav")],
	&"choice_reveal": [preload("res://assets/audio/sfx/choice_reveal.wav")],
	&"choice_select": [preload("res://assets/audio/sfx/choice_select.wav")],
	&"wave_start": [preload("res://assets/audio/sfx/wave_start.wav")],
	&"wave_complete": [preload("res://assets/audio/sfx/wave_complete.wav")],
	&"build_place": [preload("res://assets/audio/sfx/build_place.wav")],
	&"wood_impact": [
		preload("res://assets/audio/sfx/wood_impact_01.wav"),
		preload("res://assets/audio/sfx/wood_impact_02.wav"),
		preload("res://assets/audio/sfx/wood_impact_03.wav"),
	],
	&"build_destroy": [preload("res://assets/audio/sfx/build_destroy.wav")],
	&"arrow_release": [
		preload("res://assets/audio/sfx/arrow_release_01.wav"),
		preload("res://assets/audio/sfx/arrow_release_02.wav"),
	],
	&"arrow_impact": [
		preload("res://assets/audio/sfx/arrow_impact_01.wav"),
		preload("res://assets/audio/sfx/arrow_impact_02.wav"),
		preload("res://assets/audio/sfx/arrow_impact_03.wav"),
	],
	&"stone_launch": [
		preload("res://assets/audio/sfx/stone_launch_01.wav"),
		preload("res://assets/audio/sfx/stone_launch_02.wav"),
	],
	&"stone_impact": [
		preload("res://assets/audio/sfx/stone_impact_01.wav"),
		preload("res://assets/audio/sfx/stone_impact_02.wav"),
		preload("res://assets/audio/sfx/stone_impact_03.wav"),
	],
	&"enemy_hit": [
		preload("res://assets/audio/sfx/enemy_hit_01.wav"),
		preload("res://assets/audio/sfx/enemy_hit_02.wav"),
		preload("res://assets/audio/sfx/enemy_hit_03.wav"),
	],
	&"enemy_death": [
		preload("res://assets/audio/sfx/enemy_death_01.wav"),
		preload("res://assets/audio/sfx/enemy_death_02.wav"),
		preload("res://assets/audio/sfx/enemy_death_03.wav"),
	],
	&"core_hit": [preload("res://assets/audio/sfx/core_hit.wav")],
	&"victory": [preload("res://assets/audio/sfx/victory.wav")],
	&"defeat": [preload("res://assets/audio/sfx/defeat.wav")],
}

const BUS_LEVELS := {
	&"Music": -9.5,
	&"SFX": -2.5,
	&"Ambience": -14.0,
	&"UI": -4.5,
}

const CUE_COOLDOWNS_MSEC := {
	&"ui_hover": 45,
	&"ui_confirm": 35,
	&"wood_impact": 85,
	&"arrow_release": 48,
	&"arrow_impact": 42,
	&"stone_launch": 90,
	&"stone_impact": 80,
	&"enemy_hit": 60,
	&"enemy_death": 75,
	&"core_hit": 140,
}

const MUSIC_FADE_FLOOR_DB: float = -48.0
const UI_POOL_SIZE: int = 6
const SFX_POOL_SIZE: int = 12
const WORLD_POOL_SIZE: int = 18

var _music_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _sfx_players: Array[AudioStreamPlayer] = []
var _world_players: Array[AudioStreamPlayer2D] = []
var _ambience_player: AudioStreamPlayer
var _active_music_player: int = 0
var _current_music_id: StringName = &""
var _ui_cursor: int = 0
var _sfx_cursor: int = 0
var _world_cursor: int = 0
var _last_cue_msec: Dictionary = {}
var _music_tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_ensure_audio_buses()
	_create_players()
	_connect_game_signals()
	get_tree().node_added.connect(_on_tree_node_added)
	call_deferred("_register_existing_buttons")
	call_deferred("_sync_music_to_game_state")


func _ensure_audio_buses() -> void:
	for bus_name: StringName in BUS_LEVELS.keys():
		var bus_index := AudioServer.get_bus_index(bus_name)
		if bus_index < 0:
			AudioServer.add_bus()
			bus_index = AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(bus_index, bus_name)
			AudioServer.set_bus_send(bus_index, &"Master")
			AudioServer.set_bus_volume_db(bus_index, float(BUS_LEVELS[bus_name]))


func _create_players() -> void:
	for index in range(2):
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer%d" % (index + 1)
		player.bus = &"Music"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_music_players.append(player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.bus = &"Ambience"
	_ambience_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_ambience_player.stream = AMBIENCE_STREAM
	_configure_loop(_ambience_player.stream)
	add_child(_ambience_player)
	_ambience_player.play()

	for index in range(UI_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "UIPlayer%d" % (index + 1)
		player.bus = &"UI"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_ui_players.append(player)

	for index in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer%d" % (index + 1)
		player.bus = &"SFX"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_sfx_players.append(player)

	for index in range(WORLD_POOL_SIZE):
		var player := AudioStreamPlayer2D.new()
		player.name = "WorldSFXPlayer%d" % (index + 1)
		player.bus = &"SFX"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.max_distance = 2600.0
		player.attenuation = 0.28
		add_child(player)
		_world_players.append(player)


func _connect_game_signals() -> void:
	GameFlow.state_changed.connect(_on_game_state_changed)
	WaveSystem.wave_started.connect(_on_wave_started)
	WaveSystem.wave_completed.connect(_on_wave_completed)
	BuildingSystem.building_placed.connect(_on_building_placed)
	BuildingSystem.building_destroyed.connect(_on_building_destroyed)
	EnemySystem.enemy_killed.connect(_on_enemy_killed)
	EnemySystem.enemy_reached_core.connect(_on_enemy_reached_core)
	RogueChoiceSystem.choices_presented.connect(_on_choices_presented)
	RogueChoiceSystem.choice_made.connect(_on_choice_made)
	ResourceSystem.insufficient_resources.connect(_on_insufficient_resources)


func play_music(track_id: StringName, fade_seconds: float = 1.0) -> void:
	if not MUSIC_STREAMS.has(track_id):
		push_warning("Unknown music track: %s" % track_id)
		return
	if track_id == _current_music_id and _music_players[_active_music_player].playing:
		return

	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()

	var old_player := _music_players[_active_music_player]
	var next_index := 1 - _active_music_player
	var next_player := _music_players[next_index]
	next_player.stop()
	next_player.stream = MUSIC_STREAMS[track_id]
	_configure_loop(next_player.stream, float(MUSIC_LOOP_OFFSETS.get(track_id, 0.0)))
	next_player.volume_db = MUSIC_FADE_FLOOR_DB
	next_player.play()

	_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_music_tween.tween_property(next_player, "volume_db", 0.0, fade_seconds)
	if old_player.playing:
		_music_tween.tween_property(old_player, "volume_db", MUSIC_FADE_FLOOR_DB, fade_seconds)
		_music_tween.chain().tween_callback(old_player.stop)

	_active_music_player = next_index
	_current_music_id = track_id


func play_ui(cue_id: StringName, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not _cue_is_ready(cue_id):
		return
	var stream := _pick_stream(cue_id)
	if stream == null:
		return
	var player := _acquire_ui_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale * _rng.randf_range(0.985, 1.015)
	player.play()


func play_sfx(cue_id: StringName, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not _cue_is_ready(cue_id):
		return
	var stream := _pick_stream(cue_id)
	if stream == null:
		return
	var player := _acquire_sfx_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale * _rng.randf_range(0.96, 1.04)
	player.play()


func play_world_sfx(
	cue_id: StringName,
	world_position: Vector2,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> void:
	if not _cue_is_ready(cue_id):
		return
	var stream := _pick_stream(cue_id)
	if stream == null:
		return
	var player := _acquire_world_player()
	player.stream = stream
	player.global_position = world_position
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale * _rng.randf_range(0.94, 1.06)
	player.play()


func has_cue(cue_id: StringName) -> bool:
	return SFX_STREAMS.has(cue_id)


func set_bus_volume(bus_name: StringName, linear_volume: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(linear_volume, 0.0001)))
	AudioServer.set_bus_mute(bus_index, linear_volume <= 0.0001)


func _configure_loop(stream: AudioStream, loop_offset_seconds: float = 0.0) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = int(wav.mix_rate * maxf(loop_offset_seconds, 0.0))
		wav.loop_end = int(wav.mix_rate * wav.get_length())
	elif stream is AudioStreamOggVorbis:
		var ogg := stream as AudioStreamOggVorbis
		ogg.loop = true
		ogg.loop_offset = maxf(loop_offset_seconds, 0.0)
	elif stream is AudioStreamMP3:
		var mp3 := stream as AudioStreamMP3
		mp3.loop = true
		mp3.loop_offset = maxf(loop_offset_seconds, 0.0)


func _pick_stream(cue_id: StringName) -> AudioStream:
	var variants: Array = SFX_STREAMS.get(cue_id, [])
	if variants.is_empty():
		push_warning("Unknown audio cue: %s" % cue_id)
		return null
	return variants[_rng.randi_range(0, variants.size() - 1)] as AudioStream


func _cue_is_ready(cue_id: StringName) -> bool:
	var cooldown := int(CUE_COOLDOWNS_MSEC.get(cue_id, 0))
	var now := Time.get_ticks_msec()
	var last := int(_last_cue_msec.get(cue_id, -1_000_000))
	if now - last < cooldown:
		return false
	_last_cue_msec[cue_id] = now
	return true


func _acquire_ui_player() -> AudioStreamPlayer:
	for player in _ui_players:
		if not player.playing:
			return player
	var player := _ui_players[_ui_cursor % _ui_players.size()]
	_ui_cursor += 1
	player.stop()
	return player


func _acquire_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_players:
		if not player.playing:
			return player
	var player := _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor += 1
	player.stop()
	return player


func _acquire_world_player() -> AudioStreamPlayer2D:
	for player in _world_players:
		if not player.playing:
			return player
	var player := _world_players[_world_cursor % _world_players.size()]
	_world_cursor += 1
	player.stop()
	return player


func _sync_music_to_game_state() -> void:
	_on_game_state_changed(GameFlow.current_state, GameFlow.current_state)


func _on_game_state_changed(_old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	match new_state:
		GameFlow.GameState.MENU, GameFlow.GameState.PREPARING, GameFlow.GameState.WAVE_COMPLETE:
			play_music(&"menu", 1.25)
		GameFlow.GameState.WAVE_ACTIVE, GameFlow.GameState.BOSS:
			play_music(&"battle", 0.72)
		GameFlow.GameState.GAME_OVER:
			play_music(&"menu", 2.1)
			play_sfx(&"defeat", 1.0)
		GameFlow.GameState.VICTORY:
			play_music(&"menu", 2.1)
			play_sfx(&"victory", 0.5)


func _on_wave_started(_wave_num: int) -> void:
	play_sfx(&"wave_start", -0.5)


func _on_wave_completed(_wave_num: int) -> void:
	play_sfx(&"wave_complete", -1.0)


func _on_building_placed(building: Node2D, _grid_pos: Vector2i) -> void:
	play_world_sfx(&"build_place", building.global_position, -0.5)


func _on_building_destroyed(building: Node2D, _grid_pos: Vector2i) -> void:
	if building != null and is_instance_valid(building):
		play_world_sfx(&"build_destroy", building.global_position, 0.0)


func _on_enemy_killed(enemy: Node2D, _reward: Dictionary) -> void:
	if enemy != null and is_instance_valid(enemy):
		play_world_sfx(&"enemy_death", enemy.global_position, -2.0)


func _on_enemy_reached_core(enemy: Node2D, _damage: int) -> void:
	if enemy != null and is_instance_valid(enemy):
		play_world_sfx(&"core_hit", enemy.global_position, 1.5)


func _on_choices_presented(_choices: Array) -> void:
	play_ui(&"choice_reveal", -0.5)


func _on_choice_made(_choice: Dictionary) -> void:
	play_ui(&"choice_select", 0.5)


func _on_insufficient_resources(_resource_type: String) -> void:
	play_ui(&"ui_error", 0.0)


func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton:
		call_deferred("_register_button", node)


func _register_existing_buttons() -> void:
	for node in get_tree().get_nodes_in_group(&"audio_registered_button"):
		_register_button(node as BaseButton)
	_register_buttons_recursive(get_tree().current_scene)


func _register_buttons_recursive(node: Node) -> void:
	if node == null:
		return
	if node is BaseButton:
		_register_button(node as BaseButton)
	for child in node.get_children():
		_register_buttons_recursive(child)


func _register_button(button) -> void:
	# Dynamically rebuilt catalog buttons can be freed before this deferred call
	# runs. Keep the parameter untyped so a stale Object Variant can be rejected
	# here instead of failing argument conversion in the message queue.
	if button == null or not is_instance_valid(button) or not (button is BaseButton):
		return
	if button.has_meta(&"audio_registered"):
		return
	button.set_meta(&"audio_registered", true)
	button.add_to_group(&"audio_registered_button")
	button.mouse_entered.connect(_on_button_hovered.bind(button))
	button.pressed.connect(_on_button_pressed.bind(button))


func _on_button_hovered(button: BaseButton) -> void:
	if not button.disabled and button.visible:
		play_ui(&"ui_hover", -5.0, 1.0)


func _on_button_pressed(button: BaseButton) -> void:
	# These actions already own larger event cues; avoid stacking a generic click.
	if button.name.begins_with("Choice") or button.name == &"StartWaveButton":
		return
	if button.name == &"CloseButton" or button.name == &"QuitButton":
		play_ui(&"ui_back", -1.0)
	else:
		play_ui(&"ui_confirm", -1.5)
