extends Node2D
class_name Enemy

## Enemy entity - moves along a path toward the civilization core

signal health_changed(new_health: int)
signal enemy_died()
signal reached_core()

@export var enemy_id: String = ""
@export var health: int = 50
@export var max_health: int = 50
@export var speed: float = 100.0
@export var damage: int = 10
@export var armor: int = 0
@export var reward_gold: int = 10

var path_points: Array[Vector2] = []
var current_path_index: int = 0
var is_alive: bool = true
var is_moving: bool = true
var slow_multiplier: float = 1.0
var slow_timer: float = 0.0


func _ready() -> void:
	is_alive = true
	is_moving = true


func _process(delta: float) -> void:
	if not is_alive or not is_moving:
		return

	_update_slow(delta)
	_move_along_path(delta)


func _move_along_path(delta: float) -> void:
	if path_points.is_empty():
		return
	if current_path_index >= path_points.size():
		_reach_core()
		return

	var target: Vector2 = path_points[current_path_index]
	var direction: Vector2 = (target - position).normalized()
	var move_speed: float = speed * slow_multiplier
	var movement: Vector2 = direction * move_speed * delta

	# Check if we would overshoot the target
	var distance_to_target: float = position.distance_to(target)
	if movement.length() >= distance_to_target:
		position = target
		current_path_index += 1
		if current_path_index >= path_points.size():
			_reach_core()
	else:
		position += movement


func _reach_core() -> void:
	is_moving = false
	reached_core.emit()
	EnemySystem.on_enemy_reached_core(self)


func take_damage(amount: int) -> void:
	if not is_alive:
		return
	health -= amount
	health_changed.emit(health)
	if health <= 0:
		die()


func die() -> void:
	if not is_alive:
		return
	is_alive = false
	is_moving = false
	enemy_died.emit()
	# EnemySystem handles cleanup and reward


func apply_slow(multiplier: float, duration: float) -> void:
	slow_multiplier = multiplier
	slow_timer = duration


func _update_slow(delta: float) -> void:
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_multiplier = 1.0


func get_health_percentage() -> float:
	if max_health <= 0:
		return 0.0
	return float(health) / float(max_health)


func get_info() -> Dictionary:
	return {
		"id": enemy_id,
		"health": health,
		"max_health": max_health,
		"speed": speed,
		"damage": damage,
		"armor": armor,
		"position": position,
		"path_progress": current_path_index
	}
