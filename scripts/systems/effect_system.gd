extends Node
class_name EffectSystemClass

## Executes the small, validated effect vocabulary used by content data.

signal effect_applied(operation: String, affected_count: int)


func apply_effects(effects: Array) -> bool:
	if effects.is_empty():
		push_warning("EffectSystem: At least one effect is required")
		return false
	for raw_effect in effects:
		var error_message := ConfigSystem.get_effect_validation_error(raw_effect)
		if not error_message.is_empty():
			push_warning("EffectSystem: " + error_message)
			return false
	for effect in effects:
		if not apply_effect(effect):
			return false
	return true


func apply_effect(effect: Dictionary) -> bool:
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
		"add_stat":
			affected_count = _apply_stat(effect)
			if affected_count < 0:
				push_warning("EffectSystem: Unsupported add_stat target")
				return false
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
		"grant_per_wave":
			RogueChoiceSystem.add_per_wave_generation(
				effect.get("resource", ""), int(effect.get("value", 0))
			)
			affected_count = 1
		"unlock_tech":
			RogueChoiceSystem.unlock_tech(effect.get("tech_id", ""))
			affected_count = 1
		_:
			push_warning("EffectSystem: Unsupported effect operation: " + operation)
			return false
	effect_applied.emit(operation, affected_count)
	return true


func _get_core() -> Node2D:
	var core_nodes := get_tree().get_nodes_in_group("civilization_core")
	if core_nodes.is_empty():
		return null
	return core_nodes[0]


func _apply_stat(effect: Dictionary) -> int:
	var target = effect.get("target", {})
	if not target is Dictionary:
		return -1
	var scope: String = target.get("scope", "")
	var stat: String = effect.get("stat", "")
	var value = effect.get("value", 0)
	match scope:
		"buildings":
			BuildingSystem.add_stat_bonus(stat, value)
			return 1
		"core":
			var core := _get_core()
			if core == null:
				return 0
			if stat == "max_health":
				core.increase_max_health(int(value))
				return 1
	return -1
