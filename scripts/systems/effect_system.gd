extends Node
class_name EffectSystemClass

## Executes the small, validated effect vocabulary used by content data.

signal effect_applied(operation: String, affected_count: int)


func apply_effects(effects: Array) -> void:
	for raw_effect in effects:
		if raw_effect is Dictionary:
			apply_effect(raw_effect)


func apply_effect(effect: Dictionary) -> void:
	var operation: String = effect.get("op", "")
	var affected_count: int = 0
	match operation:
		"add_resource":
			ResourceSystem.add_resource(
				effect.get("resource", "gold"), int(effect.get("value", 0))
			)
			affected_count = 1
		"unlock_building":
			BuildingSystem.unlock_building(effect.get("building_id", ""))
			affected_count = 1
		"heal_core":
			var core := _get_core()
			if core != null:
				core.heal(int(effect.get("value", 0)))
				affected_count = 1
		"heal_all_buildings":
			for building in BuildingSystem.active_buildings:
				if building != null and is_instance_valid(building):
					building.heal(int(effect.get("value", 0)))
					affected_count += 1
		"damage_all_enemies":
			for enemy in EnemySystem.active_enemies.duplicate():
				if enemy != null and is_instance_valid(enemy):
					CombatSystem.apply_damage(enemy, int(effect.get("value", 0)))
					affected_count += 1
		"slow_all_enemies":
			for enemy in EnemySystem.active_enemies:
				if enemy != null and is_instance_valid(enemy):
					enemy.apply_slow(
						float(effect.get("multiplier", 0.7)),
						float(effect.get("duration", 2.0))
					)
					affected_count += 1
		_:
			push_warning("EffectSystem: Unsupported effect operation: " + operation)
	effect_applied.emit(operation, affected_count)


func _get_core() -> Node2D:
	var core_nodes := get_tree().get_nodes_in_group("civilization_core")
	if core_nodes.is_empty():
		return null
	return core_nodes[0]
