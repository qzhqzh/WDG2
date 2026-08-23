extends Node2D
class_name CivilizationCore

## The player's base structure that must be protected from enemies

signal health_changed(new_health: int, max_health: int)
signal core_destroyed()

@export var max_health: int = 500
@export var current_health: int = 500

var is_destroyed: bool = false
var defense_bonus: int = 0
var regeneration_rate: float = 0.0
var regen_timer: float = 0.0


func _ready() -> void:
	current_health = max_health
	add_to_group("civilization_core")
	queue_redraw()


func _draw() -> void:
	# A two-cell-wide contact shadow and bronze plinth ring make the objective's
	# footprint legible instead of reading as a small floating sprite.
	draw_set_transform(Vector2(0, 34), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 92.0, Color(0.03, 0.025, 0.018, 0.46))
	draw_circle(Vector2.ZERO, 78.0, Color(0.28, 0.20, 0.08, 0.26))
	draw_arc(Vector2.ZERO, 78.0, 0.0, TAU, 48, Color(0.88, 0.59, 0.18, 0.52), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _process(delta: float) -> void:
	if is_destroyed:
		return
	_process_regeneration(delta)


func _process_regeneration(delta: float) -> void:
	if regeneration_rate <= 0.0:
		return
	regen_timer += delta
	if regen_timer >= 1.0:
		regen_timer -= 1.0
		heal(int(regeneration_rate))


func take_damage(amount: int) -> void:
	if is_destroyed:
		return

	var effective_damage: int = maxi(1, amount - defense_bonus)
	current_health -= effective_damage
	health_changed.emit(current_health, max_health)

	if current_health <= 0:
		current_health = 0
		_on_destroyed()


func heal(amount: int) -> void:
	if is_destroyed:
		return
	current_health = mini(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)


func is_alive() -> bool:
	return not is_destroyed


func get_health_percentage() -> float:
	if max_health <= 0:
		return 0.0
	return float(current_health) / float(max_health)


func add_defense(amount: int) -> void:
	defense_bonus += amount


func set_regeneration(rate: float) -> void:
	regeneration_rate = rate


func increase_max_health(amount: int) -> void:
	max_health += amount
	current_health += amount
	health_changed.emit(current_health, max_health)


func _on_destroyed() -> void:
	is_destroyed = true
	core_destroyed.emit()
	GameFlow.trigger_game_over()


func get_info() -> Dictionary:
	return {
		"current_health": current_health,
		"max_health": max_health,
		"is_destroyed": is_destroyed,
		"defense_bonus": defense_bonus,
		"regeneration_rate": regeneration_rate
	}
