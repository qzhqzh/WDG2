extends Node
class_name ResourceSystemClass

## ResourceSystem autoload - tracks and manages game resources (gold, wood, stone, food)

signal resource_changed(type: String, new_amount: int)
signal insufficient_resources(type: String)

var resources: Dictionary = {
	"gold": 100,
	"wood": 50,
	"stone": 30,
	"food": 50
}

var starting_resources: Dictionary = {
	"gold": 100,
	"wood": 50,
	"stone": 30,
	"food": 50
}


func _ready() -> void:
	reset_resources()


func add_resource(type: String, amount: int) -> void:
	if not resources.has(type):
		resources[type] = 0
	resources[type] += amount
	resource_changed.emit(type, resources[type])


func spend_resource(type: String, amount: int) -> bool:
	if not can_afford_single(type, amount):
		insufficient_resources.emit(type)
		return false
	resources[type] -= amount
	resource_changed.emit(type, resources[type])
	return true


func can_afford_single(type: String, amount: int) -> bool:
	if not resources.has(type):
		return false
	return resources[type] >= amount


func can_afford(costs: Dictionary) -> bool:
	for type in costs.keys():
		if not resources.has(type):
			return false
		if resources[type] < costs[type]:
			return false
	return true


func spend_resources(costs: Dictionary) -> bool:
	if not can_afford(costs):
		return false
	for type in costs.keys():
		resources[type] -= costs[type]
		resource_changed.emit(type, resources[type])
	return true


func get_resource(type: String) -> int:
	return resources.get(type, 0)


func get_all_resources() -> Dictionary:
	return resources.duplicate()


func set_resource(type: String, amount: int) -> void:
	resources[type] = amount
	resource_changed.emit(type, resources[type])


func reset_resources() -> void:
	resources = starting_resources.duplicate()
	for type in resources.keys():
		resource_changed.emit(type, resources[type])


func configure_starting_resources(values: Dictionary) -> void:
	starting_resources = values.duplicate(true)
	reset_resources()


func add_wave_reward(reward: Dictionary) -> void:
	for type in reward.keys():
		add_resource(type, reward[type])


func multiply_resource(type: String, multiplier: float) -> void:
	if resources.has(type):
		resources[type] = int(resources[type] * multiplier)
		resource_changed.emit(type, resources[type])
