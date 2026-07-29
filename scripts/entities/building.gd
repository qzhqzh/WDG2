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
var special: Dictionary = {}
var support_timer: float = 0.0
var attack_audio: AudioStreamPlayer2D


func _ready() -> void:
	if attack_speed > 0.0:
		attack_timer = 1.0 / attack_speed
	_apply_placeholder_visual()
	_setup_optional_assets()


func _process(delta: float) -> void:
	if not is_active:
		return
	_process_support(delta)


func can_attack() -> bool:
	return attack_damage > 0 and attack_range > 0.0 and attack_speed > 0.0 and is_active


func take_damage(amount: int) -> void:
	if not is_active:
		return
	health -= amount
	health_changed.emit(health)
	_update_health_visual()
	if health <= 0:
		destroy()


func heal(amount: int) -> void:
	health = mini(health + amount, max_health)
	health_changed.emit(health)
	_update_health_visual()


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


func play_attack_feedback() -> void:
	if attack_audio != null and attack_audio.stream != null:
		attack_audio.play()


func _process_support(delta: float) -> void:
	var heal_rate: int = special.get("heal_rate", 0)
	if heal_rate <= 0:
		return
	support_timer += delta
	if support_timer < 1.0:
		return
	support_timer -= 1.0
	var heal_range: float = float(special.get("heal_range", 2.0)) * GridMapSystem.cell_size
	for building in BuildingSystem.get_buildings_in_range(global_position, heal_range):
		if building != self and building.health < building.max_health:
			building.heal(heal_rate)


func _apply_placeholder_visual() -> void:
	var sprite := get_node_or_null("Sprite") as ColorRect
	if sprite == null:
		return
	match building_type:
		BuildingType.OFFENSIVE:
			sprite.color = Color("#D6A24E")
		BuildingType.DEFENSIVE:
			sprite.color = Color("#75839A")
		BuildingType.RESOURCE:
			sprite.color = Color("#66B477")
		BuildingType.SUPPORT:
			sprite.color = Color("#57B8C9")


func _setup_optional_assets() -> void:
	var config := ConfigSystem.get_building_config(building_id)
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
			var max_dimension := maxf(texture.get_width(), texture.get_height())
			artwork.scale = Vector2.ONE * (48.0 / max_dimension)
			artwork.visible = true
			placeholder.visible = false
	var audio: Dictionary = config.get("audio", {})
	var attack_path: String = audio.get("attack", "")
	if not attack_path.is_empty() and ResourceLoader.exists(attack_path):
		attack_audio = AudioStreamPlayer2D.new()
		attack_audio.stream = load(attack_path) as AudioStream
		add_child(attack_audio)


func _update_health_visual() -> void:
	var background := get_node_or_null("HealthBackground") as ColorRect
	var fill := get_node_or_null("HealthFill") as ColorRect
	if background == null or fill == null:
		return
	var damaged := health < max_health
	background.visible = damaged
	fill.visible = damaged
	fill.scale.x = maxf(0.0, float(health) / float(max_health))
