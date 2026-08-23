extends Node
class_name CombatSystemClass

## CombatSystem autoload - processes building attacks and damage resolution

signal damage_dealt(source: Node2D, target: Node2D, amount: int)
signal projectile_requested(source: Node2D, target: Node2D, amount: int, projectile_kind: String)
signal enemy_killed_by_building(building: Node2D, enemy: Node2D)
signal core_damaged(damage: int, remaining_health: int)

var is_active: bool = false


func _ready() -> void:
	pass


func _process(delta: float) -> void:
	if not is_active:
		return
	if not GameFlow.is_gameplay_active():
		return
	check_building_attacks(delta)


func activate() -> void:
	is_active = true


func deactivate() -> void:
	is_active = false


func check_building_attacks(delta: float) -> void:
	for building in BuildingSystem.active_buildings:
		if building == null or not is_instance_valid(building):
			continue
		if not building.has_method("can_attack") or not building.can_attack():
			continue

		building.attack_timer -= delta
		if building.attack_timer <= 0.0:
			var target := _find_best_target(building)
			if target != null:
				_perform_attack(building, target)
				building.attack_timer = 1.0 / building.attack_speed if building.attack_speed > 0 else 1.0


func _find_best_target(building: Node2D) -> Node2D:
	var range_world: float = building.get_attack_range_world() if building.has_method("get_attack_range_world") else building.attack_range
	var enemies_in_range: Array[Node2D] = EnemySystem.get_enemies_in_range(
		building.global_position, range_world
	)
	if enemies_in_range.is_empty():
		return null
	# Target the enemy closest to the core (furthest along path)
	var best_target: Node2D = enemies_in_range[0]
	var best_progress: int = 0
	for enemy in enemies_in_range:
		var progress: int = enemy.get("current_path_index") if enemy.get("current_path_index") != null else 0
		if progress > best_progress:
			best_progress = progress
			best_target = enemy
	return best_target


func _perform_attack(building: Node2D, target: Node2D) -> void:
	var damage: int = building.attack_damage
	if building.has_method("play_attack_animation"):
		building.play_attack_animation(target)
	var projectile_kind := str(building.get("projectile_kind")) if building.get("projectile_kind") != null else ""
	if not projectile_kind.is_empty():
		projectile_requested.emit(building, target, damage, projectile_kind)
		return
	apply_damage(target, damage, building)

	# Apply tech effects after the attack
	_apply_tech_effects(building, target)


func resolve_projectile_hit(building: Node2D, target: Node2D, damage: int) -> void:
	if building == null or not is_instance_valid(building):
		return
	if target == null or not is_instance_valid(target) or target.get("is_alive") == false:
		return
	apply_damage(target, damage, building, int(building.get("armor_pierce")) if building.get("armor_pierce") != null else 0)
	_apply_tech_effects(building, target)


func _apply_tech_effects(building: Node2D, target: Node2D) -> void:
	var building_id: String = building.get("building_id") if building.get("building_id") != null else ""
	var projectile_kind := str(building.get("projectile_kind")) if building.get("projectile_kind") != null else ""
	var special: Dictionary = building.get("special") if building.get("special") is Dictionary else {}
	# Double Shot: 25% chance to fire a second attack
	if RogueChoiceSystem.is_tech_unlocked("double_shot"):
		if randf() < 0.25:
			var second_target := _find_best_target(building)
			if second_target != null:
				apply_damage(second_target, building.attack_damage, building)

	# Poison Arrows: +2 extra immediate damage (simplified DoT)
	if RogueChoiceSystem.is_tech_unlocked("poison_arrows"):
		if target != null and is_instance_valid(target) and target.get("is_alive") != false:
			apply_damage(target, 2, building)

	var splash_ratio := float(special.get("splash_ratio", 0.0))
	var splash_range := float(special.get("splash_range", 1.5))
	if RogueChoiceSystem.is_tech_unlocked("splash_damage") and projectile_kind == "stone":
		splash_ratio = maxf(splash_ratio, 0.5)
	if splash_ratio > 0.0:
		_apply_splash_damage(building, target, splash_ratio, splash_range)

	var slow_multiplier := float(special.get("slow_multiplier", 1.0))
	if slow_multiplier < 1.0 and target != null and is_instance_valid(target) and target.has_method("apply_slow"):
		target.apply_slow(slow_multiplier, float(special.get("slow_duration", 1.0)))

	# HunterTrap always communicates its purpose through a real slow. The rogue
	# upgrade strengthens the base effect instead of enabling the identity of the
	# building from scratch.
	if building_id == "HunterTrap":
		if target != null and is_instance_valid(target) and target.get("is_alive") != false:
			if target.has_method("apply_slow"):
				var empowered := RogueChoiceSystem.is_tech_unlocked("trap_slow")
				target.apply_slow(0.5 if empowered else 0.72, 3.0 if empowered else 1.8)


func _apply_splash_damage(building: Node2D, primary_target: Node2D, ratio: float, radius_cells: float) -> void:
	var splash_range: float = radius_cells * GridMapSystem.cell_size
	var splash_damage: int = int(building.attack_damage * ratio)
	if primary_target == null or not is_instance_valid(primary_target):
		return
	var nearby_enemies := EnemySystem.get_enemies_in_range(primary_target.global_position, splash_range)
	for enemy in nearby_enemies:
		if enemy == primary_target:
			continue
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.get("is_alive") == false:
			continue
		apply_damage(enemy, splash_damage, building)


func apply_damage(target: Node2D, damage: int, source: Node2D = null, armor_pierce: int = -1) -> void:
	if target == null or not is_instance_valid(target):
		return

	# Skip dead enemies
	if target.get("is_alive") == false:
		return

	# Apply armor reduction
	var armor: int = target.get("armor") if target.get("armor") != null else 0
	if armor_pierce < 0 and source != null and source.get("armor_pierce") != null:
		armor_pierce = int(source.get("armor_pierce"))
	var effective_damage: int = maxi(1, damage - maxi(armor - maxi(armor_pierce, 0), 0))

	if target.has_method("take_damage"):
		target.take_damage(effective_damage)

	damage_dealt.emit(source, target, effective_damage)

	# Emit building kill credit signal if enemy died from this hit
	# Re-check is_alive after take_damage since die() may have been called
	if target.get("is_alive") == false and source != null:
		enemy_killed_by_building.emit(source, target)


func apply_damage_to_core(damage: int) -> void:
	# Find the civilization core in the scene tree
	var core_nodes := get_tree().get_nodes_in_group("civilization_core")
	if core_nodes.is_empty():
		return
	var core: Node2D = core_nodes[0]
	if core.has_method("take_damage"):
		core.take_damage(damage)
	var remaining: int = core.get("current_health") if core.get("current_health") != null else 0
	core_damaged.emit(damage, remaining)


func find_targets_in_range(position: Vector2, attack_range: float) -> Array[Node2D]:
	return EnemySystem.get_enemies_in_range(position, attack_range)
