extends Node2D

## Main scene script - manages scene transitions and game initialization

var game_world_scene: PackedScene = preload("res://scenes/game/game_world.tscn")
var current_scene: Node = null


func _ready() -> void:
	GameFlow.state_changed.connect(_on_game_state_changed)
	GameFlow.game_over.connect(_on_game_over)
	# Start at menu
	GameFlow.change_state(GameFlow.GameState.MENU)


func _on_game_state_changed(old_state: GameFlow.GameState, new_state: GameFlow.GameState) -> void:
	match new_state:
		GameFlow.GameState.MENU:
			_unload_game_world()
		GameFlow.GameState.PREPARING:
			if current_scene == null:
				_load_game_world()


func _on_game_over(victory: bool) -> void:
	# Handle game over state - show results
	if victory:
		print("Victory! All waves cleared!")
	else:
		print("Game Over! Core destroyed!")


func _load_game_world() -> void:
	if current_scene != null:
		return
	current_scene = game_world_scene.instantiate()
	add_child(current_scene)


func _unload_game_world() -> void:
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if GameFlow.current_state == GameFlow.GameState.MENU:
			get_tree().quit()
		else:
			GameFlow.toggle_pause()


func start_new_game() -> void:
	ResourceSystem.reset_resources()
	WaveSystem.reset()
	RogueChoiceSystem.reset()
	CivilizationStageSystem.reset()
	GameFlow.start_game()
