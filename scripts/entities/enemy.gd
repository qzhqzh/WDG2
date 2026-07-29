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
var special: Dictionary = {}
var is_boss: bool = false
var blocker_attack_timer: float = 0.0
var phase_triggered: bool = false
var aura_multiplier: float = 1.0
var aura_effect_timer: float = 0.0
var aura_emit_timer: float = 0.0
var hit_audio: AudioStreamPlayer2D
var phase_label: Label


func _ready() -> void:
	is_alive = true
	is_moving = true
	phase_label = get_node_or_null("PhaseLabel") as Label
	_apply_placeholder_visual()
	_setup_optional_assets()


func _process(delta: float) -> void:
	if not is_alive or not is_moving:
		return

	_update_slow(delta)
	_update_aura_effect(delta)
	_emit_aura(delta)
	_move_along_path(delta)


func _move_along_path(delta: float) -> void:
	if path_points.is_empty():
		return
	if current_path_index >= path_points.size():
		_reach_core()
		return

	var target: Vector2 = path_points[current_path_index]
	var target_grid := GridMapSystem.world_to_grid(target)
	var blocker := BuildingSystem.get_building_at_grid(target_grid)
	if blocker != null:
		_attack_blocker(blocker, delta)
		return
	var direction: Vector2 = (target - position).normalized()
	var move_speed: float = speed * slow_multiplier * aura_multiplier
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
	if hit_audio != null and hit_audio.stream != null:
		hit_audio.play()
	health_changed.emit(health)
	_update_health_visual()
	_try_trigger_phase()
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
	slow_multiplier = multiplier
	slow_timer = duration


func apply_speed_aura(multiplier: float, duration: float) -> void:
	aura_multiplier = maxf(aura_multiplier, multiplier)
	aura_effect_timer = maxf(aura_effect_timer, duration)


func _update_slow(delta: float) -> void:
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_multiplier = 1.0


func _update_aura_effect(delta: float) -> void:
	if aura_effect_timer <= 0.0:
		return
	aura_effect_timer -= delta
	if aura_effect_timer <= 0.0:
		aura_multiplier = 1.0


func _emit_aura(delta: float) -> void:
	if special.get("aura", "") != "speed_boost":
		return
	aura_emit_timer -= delta
	if aura_emit_timer > 0.0:
		return
	aura_emit_timer = 0.2
	var aura_range: float = float(special.get("aura_range", 3.0)) * GridMapSystem.cell_size
	var aura_value: float = float(special.get("aura_value", 1.3))
	for enemy in EnemySystem.get_enemies_in_range(global_position, aura_range):
		if enemy != self and enemy.has_method("apply_speed_aura"):
			enemy.apply_speed_aura(aura_value, 0.3)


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


func _attack_blocker(blocker: Node2D, delta: float) -> void:
	blocker_attack_timer -= delta
	if blocker_attack_timer > 0.0:
		return
	var interval: float = float(special.get("attack_interval", 1.0))
	var multiplier: float = float(special.get("blocker_damage_multiplier", 1.0))
	blocker.take_damage(maxi(1, int(damage * multiplier)))
	blocker_attack_timer = interval


func _try_trigger_phase() -> void:
	if phase_triggered or not is_boss:
		return
	var threshold: float = float(special.get("enrage_threshold", 0.5))
	if get_health_percentage() > threshold:
		return
	phase_triggered = true
	speed *= float(special.get("enrage_speed_multiplier", 1.35))
	damage = int(damage * float(special.get("enrage_damage_multiplier", 1.35)))
	armor += int(special.get("enrage_armor_bonus", 0))
	var sprite := get_node_or_null("Sprite") as ColorRect
	if sprite != null:
		sprite.color = Color("#E9A83A")
	if phase_label != null:
		phase_label.text = "狂暴阶段"


func _apply_placeholder_visual() -> void:
	var sprite := get_node_or_null("Sprite") as ColorRect
	if sprite == null:
		return
	if is_boss:
		sprite.offset_left = -30.0
		sprite.offset_top = -30.0
		sprite.offset_right = 30.0
		sprite.offset_bottom = 30.0
		sprite.color = Color("#D65D4A")
		if phase_label != null:
			phase_label.text = "首领 · 第一阶段"
			phase_label.visible = true
	elif armor >= 5:
		sprite.color = Color("#8D6B64")
	elif speed >= 140.0:
		sprite.color = Color("#D8B56B")


func _setup_optional_assets() -> void:
	var config := ConfigSystem.get_enemy_config(enemy_id)
	var visual: Dictionary = config.get("visual", {})
	var texture_path: String = visual.get("texture", "")
	var artwork := get_node_or_null("Artwork") as Sprite2D
	var placeholder := get_node_or_null("Sprite") as ColorRect
	if (
		artwork != null
		and not texture_path.is_empty()
		and ResourceLoader.exists(texture_path)
	):
		var texture := load(texture_path) as Texture2D
		if texture != null:
			artwork.texture = texture
			var target_size := 60.0 if is_boss else 32.0
			var max_dimension := maxf(texture.get_width(), texture.get_height())
			artwork.scale = Vector2.ONE * (target_size / max_dimension)
			artwork.visible = true
			placeholder.visible = false
	var audio: Dictionary = config.get("audio", {})
	var hit_path: String = audio.get("hit", "")
	if not hit_path.is_empty() and ResourceLoader.exists(hit_path):
		hit_audio = AudioStreamPlayer2D.new()
		hit_audio.stream = load(hit_path) as AudioStream
		add_child(hit_audio)


func _update_health_visual() -> void:
	var bar := get_node_or_null("HealthBar") as ColorRect
	if bar == null:
		return
	bar.scale.x = maxf(0.0, get_health_percentage())
