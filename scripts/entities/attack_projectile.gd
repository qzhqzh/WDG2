extends Node2D
class_name AttackProjectile

const ARROW_TEXTURE: Texture2D = preload("res://assets/sprites/projectiles/watchtower-arrow-v1.png")
const STONE_TEXTURE: Texture2D = preload("res://assets/sprites/projectiles/stone-shot-v1.png")

var source_building: Node2D
var target_enemy: Node2D
var damage: int = 0
var projectile_kind: String = "arrow"
var start_position: Vector2
var target_position: Vector2
var flight_time: float = 0.25
var elapsed: float = 0.0
var arc_height: float = 0.0
var projectile_sprite: Sprite2D
var ground_shadow: Polygon2D


func setup(source: Node2D, target: Node2D, amount: int, kind: String) -> void:
	source_building = source
	target_enemy = target
	damage = amount
	projectile_kind = kind
	start_position = source.get_projectile_origin() if source.has_method("get_projectile_origin") else source.global_position
	target_position = target.global_position + Vector2(0.0, -20.0)
	global_position = start_position


func _ready() -> void:
	add_to_group("attack_projectiles")
	projectile_sprite = Sprite2D.new()
	projectile_sprite.z_index = 24
	add_child(projectile_sprite)
	var distance := start_position.distance_to(target_position)
	if projectile_kind == "stone":
		flight_time = clampf(0.42 + distance / 1050.0, 0.48, 0.78)
		arc_height = clampf(84.0 + distance * 0.16, 92.0, 190.0)
		projectile_sprite.texture = STONE_TEXTURE
		projectile_sprite.scale = Vector2.ONE * 0.092
		_create_ground_shadow()
	elif projectile_kind == "bolt":
		flight_time = clampf(distance / 1120.0, 0.12, 0.31)
		projectile_sprite.texture = ARROW_TEXTURE
		projectile_sprite.scale = Vector2(0.16, 0.13)
		projectile_sprite.modulate = Color(0.90, 0.78, 0.48)
		_create_arrow_trail(Color(0.93, 0.72, 0.28, 0.55), 4.0)
	elif projectile_kind == "ember":
		flight_time = clampf(distance / 720.0, 0.20, 0.46)
		projectile_sprite.texture = STONE_TEXTURE
		projectile_sprite.scale = Vector2.ONE * 0.052
		projectile_sprite.modulate = Color(1.0, 0.38, 0.08, 1.0)
		_create_arrow_trail(Color(1.0, 0.28, 0.06, 0.62), 5.0)
	elif projectile_kind == "fire_lance":
		flight_time = clampf(distance / 780.0, 0.18, 0.43)
		projectile_sprite.texture = ARROW_TEXTURE
		projectile_sprite.scale = Vector2(0.17, 0.14)
		projectile_sprite.modulate = Color(1.0, 0.44, 0.12, 1.0)
		_create_arrow_trail(Color(1.0, 0.34, 0.08, 0.72), 6.0)
	else:
		flight_time = clampf(distance / 920.0, 0.14, 0.38)
		projectile_sprite.texture = ARROW_TEXTURE
		projectile_sprite.scale = Vector2.ONE * 0.120
		_create_arrow_trail()


func _process(delta: float) -> void:
	elapsed += delta
	var progress := clampf(elapsed / flight_time, 0.0, 1.0)
	if target_enemy != null and is_instance_valid(target_enemy) and target_enemy.get("is_alive") != false:
		target_position = target_enemy.global_position + Vector2(0.0, -20.0)
	var ground_position := start_position.lerp(target_position, progress)
	if projectile_kind == "stone":
		global_position = ground_position
		var height := sin(progress * PI) * arc_height
		projectile_sprite.position.y = -height
		projectile_sprite.rotation += delta * 8.5
		if ground_shadow != null:
			var height_ratio := height / maxf(arc_height, 1.0)
			ground_shadow.scale = Vector2(1.0 - height_ratio * 0.38, 1.0 - height_ratio * 0.38)
			ground_shadow.modulate.a = 0.34 - height_ratio * 0.18
	else:
		var previous := global_position
		global_position = ground_position
		var velocity := global_position - previous
		if velocity.length_squared() > 0.001:
			rotation = velocity.angle()
	if progress >= 1.0:
		_resolve_hit()


func _resolve_hit() -> void:
	set_process(false)
	if projectile_kind == "stone":
		_spawn_stone_impact(target_position)
		AudioDirector.play_world_sfx(&"stone_impact", target_position, 0.0)
	else:
		AudioDirector.play_world_sfx(&"arrow_impact", target_position, -3.5)
	if target_enemy != null and is_instance_valid(target_enemy) and target_enemy.get("is_alive") != false:
		CombatSystem.resolve_projectile_hit(source_building, target_enemy, damage)
	queue_free()


func _create_arrow_trail(color: Color = Color(0.96, 0.72, 0.29, 0.45), width: float = 3.0) -> void:
	var trail := Line2D.new()
	trail.points = PackedVector2Array([Vector2(-30.0, 0.0), Vector2(-7.0, 0.0)])
	trail.width = width
	trail.default_color = color
	trail.z_index = 23
	add_child(trail)


func _create_ground_shadow() -> void:
	ground_shadow = Polygon2D.new()
	ground_shadow.polygon = PackedVector2Array([
		Vector2(-17.0, 0.0), Vector2(-12.0, -6.0), Vector2(0.0, -8.0),
		Vector2(12.0, -6.0), Vector2(17.0, 0.0), Vector2(12.0, 6.0),
		Vector2(0.0, 8.0), Vector2(-12.0, 6.0),
	])
	ground_shadow.color = Color(0.03, 0.025, 0.02, 0.34)
	ground_shadow.z_index = 22
	add_child(ground_shadow)
	move_child(ground_shadow, 0)


func _spawn_stone_impact(hit_position: Vector2) -> void:
	var impact_parent := get_parent()
	if impact_parent == null:
		return
	for index in range(8):
		var shard := Polygon2D.new()
		var angle := TAU * float(index) / 8.0
		var direction := Vector2.from_angle(angle)
		shard.polygon = PackedVector2Array([Vector2(-3, -2), Vector2(5, 0), Vector2(-3, 2)])
		shard.color = Color("#c59a55") if index % 2 == 0 else Color("#62503a")
		shard.position = hit_position
		shard.rotation = angle
		shard.z_index = 25
		impact_parent.add_child(shard)
		var tween := shard.create_tween().set_parallel(true)
		tween.tween_property(shard, "position", hit_position + direction * (26.0 + index * 2.0), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(shard, "modulate:a", 0.0, 0.28)
		tween.chain().tween_callback(shard.queue_free)
