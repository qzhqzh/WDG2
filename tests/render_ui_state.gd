extends Node

@export_enum("civilization", "preparing", "choice", "result") var mode: String = "civilization"


func _ready() -> void:
	var main := preload("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	match mode:
		"civilization":
			GameFlow.change_state(GameFlow.GameState.CIVILIZATION_SELECT)
		"preparing":
			main.start_new_game("industrial", 20260729)
		"choice":
			main.start_new_game("primitive", 20260729)
			await get_tree().process_frame
			await get_tree().process_frame
			GameFlow.change_state(GameFlow.GameState.WAVE_COMPLETE)
		"result":
			main.start_new_game("industrial", 20260729)
			await get_tree().process_frame
			WaveSystem.current_wave = 10
			RunSession.defeated_enemies = 88
			GameFlow.change_state(GameFlow.GameState.VICTORY)
