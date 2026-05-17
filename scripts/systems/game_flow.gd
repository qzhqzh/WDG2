extends Node
class_name GameFlowSystem

## GameFlow autoload - manages overall game state transitions

enum GameState {
	MENU,
	PREPARING,
	WAVE_ACTIVE,
	WAVE_COMPLETE,
	BOSS,
	GAME_OVER,
	VICTORY
}

signal state_changed(old_state: GameState, new_state: GameState)
signal wave_started(wave_num: int)
signal wave_completed(wave_num: int)
signal game_over(victory: bool)

var current_state: GameState = GameState.MENU
var current_wave: int = 0
var max_waves: int = 10
var is_paused: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func change_state(new_state: GameState) -> void:
	if new_state == current_state:
		return
	var old_state := current_state
	current_state = new_state
	_on_state_enter(new_state)
	state_changed.emit(old_state, new_state)


func _on_state_enter(state: GameState) -> void:
	match state:
		GameState.MENU:
			pass
		GameState.PREPARING:
			pass
		GameState.WAVE_ACTIVE:
			wave_started.emit(current_wave)
		GameState.WAVE_COMPLETE:
			wave_completed.emit(current_wave)
		GameState.BOSS:
			wave_started.emit(current_wave)
		GameState.GAME_OVER:
			game_over.emit(false)
		GameState.VICTORY:
			game_over.emit(true)


func start_game() -> void:
	current_wave = 0
	change_state(GameState.PREPARING)


func start_wave() -> void:
	current_wave += 1
	if _is_boss_wave(current_wave):
		change_state(GameState.BOSS)
	else:
		change_state(GameState.WAVE_ACTIVE)


func complete_wave() -> void:
	change_state(GameState.WAVE_COMPLETE)


func advance_to_preparing() -> void:
	if current_wave >= max_waves:
		change_state(GameState.VICTORY)
	else:
		change_state(GameState.PREPARING)


func trigger_game_over() -> void:
	change_state(GameState.GAME_OVER)


func return_to_menu() -> void:
	current_wave = 0
	change_state(GameState.MENU)


func _is_boss_wave(wave_num: int) -> bool:
	return wave_num == 5 or wave_num == 10 or wave_num % 10 == 0


func is_gameplay_active() -> bool:
	return current_state == GameState.WAVE_ACTIVE or current_state == GameState.BOSS


func toggle_pause() -> void:
	is_paused = !is_paused
	get_tree().paused = is_paused
