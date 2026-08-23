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
@export var traits: Array[String] = []

var special: Dictionary = {}

var path_points: Array[Vector2] = []
var current_path_index: int = 0
var is_alive: bool = true
var is_moving: bool = true
var slow_multiplier: float = 1.0
var slow_timer: float = 0.0
var speed_buff_multiplier: float = 1.0
var speed_buff_timer: float = 0.0
var aura_pulse_timer: float = 0.0
var road_attack_timer: float = 0.0
var walk_phase: float = 0.0
var sprite_rest_position: Vector2 = Vector2.ZERO
var facing_row: int = 0

const WALK_FRAME_COUNT: int = 4
const WALK_CYCLES_PER_SECOND: float = 1.65
const ROAD_ATTACK_INTERVAL: float = 0.82
const ROAD_BLOCKER_ENGAGE_RADIUS: float = 68.0


func _ready() -> void:
	is_alive = true
	is_moving = true
	_apply_visual_profile()
	var sprite: Sprite2D = get_node_or_null("Sprite")
	if sprite != null:
		sprite_rest_position = sprite.position
	health_changed.connect(_on_health_changed)
	_on_health_changed(health)


func _draw() -> void:
	if special.get("aura", "") == "speed_boost":
		var aura_radius := float(special.get("aura_range", 3.0)) * GridMapSystem.cell_size
		draw_circle(Vector2.ZERO, aura_radius, Color(0.38, 0.24, 0.68, 0.045))
		draw_arc(Vector2.ZERO, aura_radius, 0.0, TAU, 64, Color(0.63, 0.45, 0.94, 0.28), 2.0, true)
	draw_set_transform(Vector2(0, 9), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 20.0, Color(0.02, 0.035, 0.03, 0.38))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var visible_traits := traits.slice(0, mini(traits.size(), 2))
	var badge_start_x := -float(visible_traits.size() - 1) * 10.0
	for index in range(visible_traits.size()):
		_draw_trait_badge(Vector2(badge_start_x + index * 20.0, -69.0), visible_traits[index])


func _process(delta: float) -> void:
	if not is_alive or not is_moving:
		return

	_update_slow(delta)
	_update_speed_buff(delta)
	_update_aura(delta)
	if _attack_road_blocker(delta):
		return
	_move_along_path(delta)


func _move_along_path(delta: float) -> void:
	if path_points.is_empty():
		return
	if current_path_index >= path_points.size():
		_reach_core()
		return

	var target: Vector2 = path_points[current_path_index]
	var direction: Vector2 = (target - position).normalized()
	var move_speed: float = speed * slow_multiplier * speed_buff_multiplier
	var movement: Vector2 = direction * move_speed * delta
	_update_walk_animation(delta, direction, move_speed)

	# Check if we would overshoot the target
	var distance_to_target: float = position.distance_to(target)
	if movement.length() >= distance_to_target:
		position = target
		current_path_index += 1
		if current_path_index >= path_points.size():
			_reach_core()
	else:
		position += movement


func _update_walk_animation(delta: float, direction: Vector2, move_speed: float) -> void:
	var sprite: Sprite2D = get_node_or_null("Sprite")
	if sprite == null:
		return
	var speed_factor := clampf(move_speed / 100.0, 0.55, 1.8)
	walk_phase = fmod(walk_phase + delta * WALK_CYCLES_PER_SECOND * speed_factor, 1.0)
	var frame_index := int(floor(walk_phase * WALK_FRAME_COUNT)) % WALK_FRAME_COUNT
	# Directional sheet rows: south/front, east/right, north/back, west/left.
	# Keep the last facing on tiny path corrections so the silhouette never
	# flickers between rows on a curved route.
	if direction.length_squared() > 0.001:
		if absf(direction.x) > absf(direction.y):
			facing_row = 1 if direction.x > 0.0 else 3
		else:
			facing_row = 0 if direction.y > 0.0 else 2
	sprite.frame_coords = Vector2i(frame_index, facing_row)
	sprite.flip_h = false
	# The sprite lifts away from its fixed ground shadow, giving the heavy unit
	# a readable step cadence even when viewed at tower-defense scale.
	var step_wave := sin(walk_phase * TAU * 2.0)
	sprite.position = sprite_rest_position + Vector2(0.0, -abs(step_wave) * 3.2)
	sprite.rotation = sin(walk_phase * TAU) * 0.028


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
	EnemySystem.on_enemy_killed(self)


func apply_slow(multiplier: float, duration: float) -> void:
	slow_multiplier = minf(slow_multiplier, multiplier)
	slow_timer = maxf(slow_timer, duration)
	queue_redraw()


func apply_speed_buff(multiplier: float, duration: float) -> void:
	speed_buff_multiplier = maxf(speed_buff_multiplier, multiplier)
	speed_buff_timer = maxf(speed_buff_timer, duration)
	queue_redraw()


func _update_slow(delta: float) -> void:
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_multiplier = 1.0
			queue_redraw()


func _update_speed_buff(delta: float) -> void:
	if speed_buff_timer > 0.0:
		speed_buff_timer -= delta
		if speed_buff_timer <= 0.0:
			speed_buff_multiplier = 1.0
			queue_redraw()


func _update_aura(delta: float) -> void:
	if special.get("aura", "") != "speed_boost":
		return
	aura_pulse_timer -= delta
	if aura_pulse_timer > 0.0:
		return
	aura_pulse_timer = 0.25
	var aura_range := float(special.get("aura_range", 3.0)) * GridMapSystem.cell_size
	var aura_value := float(special.get("aura_value", 1.3))
	for ally in EnemySystem.get_enemies_in_range(global_position, aura_range):
		if ally == self or ally.get("is_alive") == false:
			continue
		if ally.has_method("apply_speed_buff"):
			ally.apply_speed_buff(aura_value, 0.42)


func _attack_road_blocker(delta: float) -> bool:
	var blocker := BuildingSystem.get_nearest_road_blocker(global_position, ROAD_BLOCKER_ENGAGE_RADIUS)
	if blocker == null:
		road_attack_timer = 0.0
		return false
	var direction := (blocker.global_position - global_position).normalized()
	_update_walk_animation(delta, direction, speed * 0.38)
	road_attack_timer -= delta
	if road_attack_timer <= 0.0:
		road_attack_timer = ROAD_ATTACK_INTERVAL
		if blocker.has_method("take_damage"):
			blocker.take_damage(damage)
	return true


func _draw_trait_badge(center: Vector2, marker_id: String) -> void:
	var colors := {
		"swift": Color("#48b9d8"),
		"vital": Color("#d75843"),
		"armored": Color("#8fa8ad"),
		"aura": Color("#a06bd8"),
		"elite": Color("#e2b34e"),
	}
	var color: Color = colors.get(marker_id, Color("#ddd0a8"))
	draw_circle(center, 8.0, Color(0.055, 0.06, 0.052, 0.92))
	draw_arc(center, 8.0, 0.0, TAU, 20, color.darkened(0.18), 1.5, true)
	match marker_id:
		"swift":
			draw_polyline(PackedVector2Array([center + Vector2(-4, -3), center + Vector2(0, 0), center + Vector2(-4, 3)]), color, 1.8, true)
			draw_polyline(PackedVector2Array([center + Vector2(0, -3), center + Vector2(4, 0), center + Vector2(0, 3)]), color, 1.8, true)
		"vital":
			draw_circle(center + Vector2(-2, -1), 2.5, color)
			draw_circle(center + Vector2(2, -1), 2.5, color)
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4, 0), center + Vector2(4, 0), center + Vector2(0, 5)]), color)
		"armored":
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4, -4), center + Vector2(4, -4), center + Vector2(3, 2), center + Vector2(0, 5), center + Vector2(-3, 2)]), color)
		"aura":
			draw_circle(center, 2.0, color)
			draw_arc(center, 5.0, -2.5, 0.7, 12, color, 1.5, true)
		"elite":
			draw_colored_polygon(PackedVector2Array([center + Vector2(-5, 3), center + Vector2(-4, -3), center + Vector2(0, 1), center + Vector2(4, -4), center + Vector2(5, 3)]), color)
		_:
			draw_circle(center, 2.5, color)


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


func play_spawn_reveal() -> void:
	# The unit condenses out of the rift instead of appearing at full opacity and
	# immediately translating along the path.
	var target_scale := scale
	scale = target_scale * 0.56
	modulate.a = 0.0
	var reveal := create_tween().set_parallel(true)
	reveal.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reveal.tween_property(self, "scale", target_scale, 0.30)
	reveal.tween_property(self, "modulate:a", 1.0, 0.22)


func _apply_visual_profile() -> void:
	var sprite: Sprite2D = get_node_or_null("Sprite")
	if sprite == null:
		return
	var profile: Array = {
		"Wolf": [0.171, Color(0.78, 0.9, 1.0)],
		"SwiftScout": [0.177, Color(0.55, 1.0, 0.92)],
		"Swarm": [0.147, Color(0.72, 0.7, 0.84)],
		"Raider": [0.208, Color.WHITE],
		"Shaman": [0.220, Color(0.72, 0.62, 1.0)],
		"Bear": [0.251, Color(0.82, 0.65, 0.48)],
		"ShieldBrute": [0.263, Color(0.62, 0.78, 0.82)],
		"EliteWarrior": [0.281, Color(1.0, 0.62, 0.35)],
	}.get(enemy_id, [0.208, Color.WHITE])
	var visual_scale: float = profile[0]
	sprite.scale = Vector2.ONE * visual_scale
	sprite.modulate = profile[1]


func _on_health_changed(new_health: int) -> void:
	var health_bar: ColorRect = get_node_or_null("HealthBar")
	if health_bar == null:
		return
	var ratio := clampf(float(new_health) / maxf(float(max_health), 1.0), 0.0, 1.0)
	health_bar.offset_right = -16.0 + 32.0 * ratio
	health_bar.color = Color(0.88, 0.28, 0.18) if ratio < 0.35 else Color(0.32, 0.85, 0.38)
