extends Node2D
class_name Building

## Building entity - represents a placed building on the grid

signal health_changed(new_health: int)
signal building_destroyed()

const LEGACY_SCALES := {"WoodWall": 0.066, "WatchTower": 0.09, "StoneThrower": 0.067}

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
@export var projectile_kind: String = ""
@export var armor_pierce: int = 0

var attack_timer: float = 0.0
var is_active: bool = true
var level: int = 1
var special: Dictionary = {}
var road_alignment_rotation: float = 0.0


func _ready() -> void:
	_apply_visual()
	health_changed.connect(_on_health_changed)
	if attack_speed > 0.0:
		attack_timer = 1.0 / attack_speed
	queue_redraw()


func _apply_visual() -> void:
	var fallback_sprite: ColorRect = $FallbackSprite
	var building_sprite: Sprite2D = $BuildingSprite
	var texture := BuildingSystem.get_building_texture(building_id)
	var has_production_sprite := texture != null
	fallback_sprite.visible = not has_production_sprite
	building_sprite.visible = has_production_sprite
	if has_production_sprite:
		building_sprite.texture = texture
		var config := ConfigSystem.get_building_config(building_id)
		var visual: Dictionary = config.get("visual", {})
		var visual_scale: float = float(visual.get("scale", LEGACY_SCALES.get(building_id, 0.055)))
		building_sprite.scale = Vector2.ONE * visual_scale
		var offset: Array = visual.get("offset", [0.0, -18.0])
		if offset.size() >= 2:
			building_sprite.position = Vector2(float(offset[0]), float(offset[1]))
		if bool(visual.get("align_to_road", false)):
			building_sprite.rotation = road_alignment_rotation


func _draw() -> void:
	draw_set_transform(Vector2(0, 10), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 29.0, Color(0.04, 0.045, 0.035, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_road_blocker() and health < max_health:
		var ratio := clampf(float(health) / maxf(float(max_health), 1.0), 0.0, 1.0)
		draw_rect(Rect2(-27, -61, 54, 7), Color(0.08, 0.07, 0.055, 0.9), true)
		draw_rect(Rect2(-25, -59, 50.0 * ratio, 3), Color(0.80, 0.59, 0.24) if ratio > 0.35 else Color(0.82, 0.22, 0.14), true)
		if ratio < 0.66:
			draw_line(Vector2(-13, -37), Vector2(-2, -18), Color(0.19, 0.11, 0.06, 0.88), 3.0, true)
		if ratio < 0.33:
			draw_line(Vector2(14, -34), Vector2(4, -12), Color(0.19, 0.11, 0.06, 0.9), 3.0, true)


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
	if not is_active:
		return
	health -= amount
	health_changed.emit(health)
	AudioDirector.play_world_sfx(&"wood_impact", global_position, -3.0)
	_play_damage_feedback()
	if health <= 0:
		destroy()


func heal(amount: int) -> void:
	health = mini(health + amount, max_health)
	health_changed.emit(health)


func is_road_blocker() -> bool:
	return BuildingSystem.is_road_blocker(building_id)


func orient_to_road(tangent: Vector2) -> void:
	if tangent.length_squared() <= 0.001:
		return
	# Sprite atlases author road blockers along their local horizontal axis.
	# A half-turn is visually equivalent, so keep the smallest upright rotation.
	road_alignment_rotation = wrapf(tangent.angle() + PI * 0.5, -PI * 0.5, PI * 0.5)
	var building_sprite := get_node_or_null("BuildingSprite") as Sprite2D
	if building_sprite != null:
		building_sprite.rotation = road_alignment_rotation


func get_barrier_axis() -> Vector2:
	return Vector2.RIGHT.rotated(road_alignment_rotation)


func _on_health_changed(_new_health: int) -> void:
	queue_redraw()


func _play_damage_feedback() -> void:
	var building_sprite: Sprite2D = $BuildingSprite
	var visual: CanvasItem = building_sprite if building_sprite.visible else $FallbackSprite
	var tween := create_tween()
	tween.tween_property(visual, "modulate", Color(1.0, 0.48, 0.34), 0.06)
	tween.tween_property(visual, "modulate", Color.WHITE, 0.16)


func destroy() -> void:
	is_active = false
	building_destroyed.emit()
	BuildingSystem.destroy_building(self)


func get_attack_range_world() -> float:
	return attack_range * GridMapSystem.cell_size


func get_projectile_origin() -> Vector2:
	var config := ConfigSystem.get_building_config(building_id)
	var visual: Dictionary = config.get("visual", {})
	var configured_offset: Array = visual.get("muzzle_offset", [])
	var muzzle_offset := Vector2(0.0, -24.0)
	if configured_offset.size() >= 2:
		muzzle_offset = Vector2(float(configured_offset[0]), float(configured_offset[1]))
	else:
		muzzle_offset = {"WatchTower": Vector2(0.0, -66.0), "StoneThrower": Vector2(0.0, -48.0)}.get(building_id, muzzle_offset)
	return global_position + muzzle_offset


func play_attack_animation(target: Node2D) -> void:
	var building_sprite: Sprite2D = $BuildingSprite
	if not building_sprite.visible:
		return
	var direction := (target.global_position - global_position).normalized()
	var rest_position := building_sprite.position
	var recoil := -direction * (4.0 if projectile_kind == "stone" else 2.5)
	var tween := create_tween()
	tween.tween_property(building_sprite, "position", rest_position + recoil, 0.07)
	tween.tween_property(building_sprite, "position", rest_position, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
		"projectile_kind": projectile_kind,
		"armor_pierce": armor_pierce,
		"level": level,
		"type": building_type
	}
