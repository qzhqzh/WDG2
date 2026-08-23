extends Node2D
class_name SpawnRift

## Scenario-specific enemy entrance. The rift is intentionally a real battle
## object: it breathes during preparation, charges with a wave, pulses for every
## spawn, and exposes its narrative boundary through the dossier.

const MATTE_SHADER: Shader = preload("res://assets/shaders/rift_matte_key.gdshader")

var profile: Dictionary = {}
var sprite: Sprite2D
var base_scale: float = 0.16
var sprite_offset: Vector2 = Vector2(0.0, -54.0)
var effect_color: Color = Color("#46e1d1")
var inspection_radius: float = 112.0
var spawned_count: int = 0
var wave_active: bool = false
var energy_level: float = 0.18
var burst_level: float = 0.0
var elapsed: float = 0.0


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.name = "RiftSprite"
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)
	_apply_profile()
	set_process(true)


func configure(rift_profile: Dictionary, spawn_position: Vector2) -> void:
	profile = rift_profile.duplicate(true)
	position = spawn_position
	base_scale = float(profile.get("scale", 0.16))
	var raw_offset: Array = profile.get("offset", [0.0, -54.0])
	if raw_offset.size() >= 2:
		sprite_offset = Vector2(float(raw_offset[0]), float(raw_offset[1]))
	effect_color = Color(str(profile.get("effect_color", "#46e1d1")))
	inspection_radius = float(profile.get("inspection_radius", 112.0))
	if is_node_ready():
		_apply_profile()


func _apply_profile() -> void:
	if sprite == null:
		return
	var texture_path := str(profile.get("texture", ""))
	sprite.texture = load(texture_path) as Texture2D if not texture_path.is_empty() and ResourceLoader.exists(texture_path) else null
	sprite.position = sprite_offset
	sprite.scale = Vector2.ONE * base_scale
	sprite.material = null
	if bool(profile.get("matte_key", false)):
		var matte_material := ShaderMaterial.new()
		matte_material.shader = MATTE_SHADER
		sprite.material = matte_material
	queue_redraw()


func _process(delta: float) -> void:
	elapsed += delta
	var target_energy := 0.88 if wave_active else 0.18
	energy_level = move_toward(energy_level, target_energy, delta * (2.4 if wave_active else 1.15))
	burst_level = move_toward(burst_level, 0.0, delta * 2.8)
	if sprite != null:
		var breath := sin(elapsed * (2.7 if wave_active else 1.55))
		var scale_boost := 1.0 + breath * (0.009 + energy_level * 0.008) + burst_level * 0.055
		sprite.scale = Vector2.ONE * base_scale * scale_boost
		sprite.position = sprite_offset + Vector2(0.0, -burst_level * 3.5)
		sprite.modulate = Color(1.0, 1.0, 1.0, 0.94 + energy_level * 0.06)
	queue_redraw()


func play_wave_charge() -> void:
	wave_active = true
	burst_level = maxf(burst_level, 0.48)
	queue_redraw()


func play_spawn_pulse(_enemy_id: String = "") -> void:
	spawned_count += 1
	burst_level = 1.0
	energy_level = maxf(energy_level, 0.82)
	queue_redraw()


func settle() -> void:
	wave_active = false
	burst_level = minf(burst_level, 0.18)
	queue_redraw()


func get_profile() -> Dictionary:
	var result := profile.duplicate(true)
	result["category"] = "rift"
	return result


func get_info() -> Dictionary:
	return {
		"wave_active": wave_active,
		"spawned_count": spawned_count,
		"energy_level": energy_level,
	}


func get_inspection_center() -> Vector2:
	return global_position + sprite_offset


func get_inspection_radius() -> float:
	return inspection_radius


func _draw() -> void:
	var center := sprite_offset + Vector2(0.0, 28.0)
	var pulse := 0.5 + 0.5 * sin(elapsed * (3.1 if wave_active else 1.7))
	var intensity := clampf(0.16 + energy_level * 0.42 + burst_level * 0.65, 0.0, 1.0)

	# Ground contact keeps the large generated prop embedded in the road.
	draw_set_transform(Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, 82.0 + burst_level * 18.0, Color(0.01, 0.025, 0.024, 0.34 + energy_level * 0.08))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for ring_index in range(3):
		var radius := 45.0 + float(ring_index) * 18.0 + pulse * 5.0 + burst_level * 15.0
		var alpha := intensity * (0.18 - float(ring_index) * 0.035)
		draw_arc(center, radius, -2.9, -0.24, 40, Color(effect_color, alpha), 2.0 + burst_level * 1.5, true)

	if burst_level > 0.02:
		for ray_index in range(8):
			var angle := -PI + float(ray_index) * PI / 7.0
			var direction := Vector2.from_angle(angle)
			var start := center + direction * (54.0 + ray_index % 2 * 8.0)
			var finish := center + direction * (78.0 + burst_level * 38.0)
			draw_line(start, finish, Color(effect_color, burst_level * 0.42), 2.0, true)
