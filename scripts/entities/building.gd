extends Node2D
class_name Building

## Building entity - represents a placed building on the grid

signal health_changed(new_health: int)
signal building_destroyed()

enum BuildingType {
	OFFENSIVE,
	DEFENSIVE,
	RESOURCE,
	SUPPORT
}

@export var building_id: String = ""
@export var grid_pos: Vector2i = Vector2i.ZERO
@export var health: int = 100
@export var max_health: int = 100
@export var attack_damage: int = 0
@export var attack_range: float = 0.0
@export var attack_speed: float = 0.0
@export var building_type: int = BuildingType.DEFENSIVE

var attack_timer: float = 0.0
var is_active: bool = true
var level: int = 1


func _ready() -> void:
	if attack_speed > 0.0:
		attack_timer = 1.0 / attack_speed


func _process(delta: float) -> void:
	if not is_active:
		return
	if not can_attack():
		return

	# Attack timer is managed by CombatSystem
	pass


func can_attack() -> bool:
	return attack_damage > 0 and attack_range > 0.0 and attack_speed > 0.0 and is_active


func take_damage(amount: int) -> void:
	health -= amount
	health_changed.emit(health)
	if health <= 0:
		destroy()


func heal(amount: int) -> void:
	health = mini(health + amount, max_health)
	health_changed.emit(health)


func destroy() -> void:
	is_active = false
	building_destroyed.emit()
	BuildingSystem.destroy_building(self)


func get_attack_range_world() -> float:
	return attack_range * GridMapSystem.cell_size


func upgrade() -> void:
	level += 1
	# Scale stats with level
	attack_damage = int(attack_damage * 1.2)
	max_health = int(max_health * 1.15)
	health = max_health


func get_info() -> Dictionary:
	return {
		"id": building_id,
		"grid_pos": grid_pos,
		"health": health,
		"max_health": max_health,
		"attack_damage": attack_damage,
		"attack_range": attack_range,
		"attack_speed": attack_speed,
		"level": level,
		"type": building_type
	}
