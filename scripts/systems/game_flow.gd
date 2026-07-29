extends Node
class_name GameFlowSystem

## GameFlow autoload - manages overall game state transitions

enum GameState {
	MENU,
	CIVILIZATION_SELECT,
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
signal pause_changed(paused: bool)

var current_state: GameState = GameState.MENU
var is_paused: bool = false

## Delegates to WaveSystem as the single source of truth for wave tracking
var current_wave: int:
	get:
		return WaveSystem.current_wave
var max_waves: int:
	get:
		return WaveSystem.max_waves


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
			wave_started.emit(WaveSystem.current_wave)
		GameState.WAVE_COMPLETE:
			wave_completed.emit(WaveSystem.current_wave)
		GameState.BOSS:
			wave_started.emit(WaveSystem.current_wave)
		GameState.GAME_OVER:
			RunSession.finish(false)
			game_over.emit(false)
		GameState.VICTORY:
			RunSession.finish(true)
			game_over.emit(true)


func start_game() -> void:
	start_game_with_civilization("primitive")


func start_game_with_civilization(civilization_id: String, seed_value: int = 0) -> void:
	reset_run()
	RunSession.start(civilization_id, seed_value)
	var civilization := RunSession.get_civilization()
	ResourceSystem.configure_starting_resources(
		civilization.get("starting_resources", ResourceSystem.starting_resources)
	)
	BuildingSystem.reset(civilization.get("starting_buildings", []))
	change_state(GameState.PREPARING)


func start_wave() -> void:
	WaveSystem.start_wave()
	RunSession.refill_wave_ability()
	if WaveSystem.get_current_wave_config().get("is_boss", false):
		change_state(GameState.BOSS)
	else:
		change_state(GameState.WAVE_ACTIVE)


func complete_wave() -> void:
	if WaveSystem.is_last_wave():
		change_state(GameState.VICTORY)
	else:
		change_state(GameState.WAVE_COMPLETE)


func advance_to_preparing() -> void:
	if WaveSystem.is_last_wave():
		change_state(GameState.VICTORY)
	else:
		change_state(GameState.PREPARING)


func trigger_game_over() -> void:
	if current_state in [GameState.GAME_OVER, GameState.VICTORY]:
		return
	WaveSystem.abort_wave()
	EnemySystem.clear_all_enemies()
	change_state(GameState.GAME_OVER)


func return_to_menu() -> void:
	reset_run()
	change_state(GameState.MENU)


func _is_boss_wave(wave_num: int) -> bool:
	return wave_num == 5 or wave_num == 10 or wave_num % 10 == 0


func is_gameplay_active() -> bool:
	return current_state == GameState.WAVE_ACTIVE or current_state == GameState.BOSS


func toggle_pause() -> void:
	is_paused = !is_paused
	get_tree().paused = is_paused
	pause_changed.emit(is_paused)


func reset_run() -> void:
	var was_paused := is_paused
	is_paused = false
	get_tree().paused = false
	if was_paused:
		pause_changed.emit(false)
	CombatSystem.deactivate()
	WaveSystem.reset()
	EnemySystem.reset()
	BuildingSystem.reset()
	GridMapSystem.initialize_grid(GridMapSystem.grid_size.x, GridMapSystem.grid_size.y)
	RogueChoiceSystem.reset()
	CivilizationStageSystem.reset()
	ResourceSystem.reset_resources()
	RunSession.reset()
