class_name SprintWind
extends Node3D
## The air around somebody who runs very fast: ribbons streaming past, a rush in the ears, puffs from the ground
## and a ring that bursts as they reach full speed. CharacterModel adds one when `sprint_wind` is above 0.

const STREAM: Shader = preload("res://shaders/slipstream.gdshader")
const RING: Shader = preload("res://shaders/gust_ring.gdshader")
const DUST: Shader = preload("res://shaders/dust.gdshader")
const RIBBONS: int = 30
const RING_LIFE: float = 0.5
## Loudness of the wind at full speed, from 0 to 1.
const LOUD: float = 0.55

## Taste: how strong all of it is.
var strength: float = 1.0
## Rings burst so far, for tests.
var bursts: int = 0

var _amount: float = 0.0
var _travel: float = 0.0
var _ready_to_burst: bool = true
var _ribbons: MultiMeshInstance3D
var _look: ShaderMaterial
var _dust: GPUParticles3D
var _dust_look: ShaderMaterial
var _sound := AudioStreamPlayer3D.new()


func _ready() -> void:
	_look = PaintKit.bare_material(STREAM, {&"strength": 0.55 * strength})
	var strip := QuadMesh.new()
	strip.subdivide_width = 14
	_ribbons = WeatherEffects.make_swarm(self, strip, RIBBONS, _look)
	_ribbons.custom_aabb = AABB(Vector3(-2.0, -1.0, -2.0), Vector3(4.0, 4.0, 7.0))
	_ribbons.layers = WaterMirror.UNREFLECTED
	_ribbons.hide()
	_make_dust()
	_sound.stream = SoundKit.bed("wind")
	_sound.bus = &"World"
	_sound.volume_db = -60.0
	_sound.unit_size = 4.0
	_sound.max_distance = 40.0
	_sound.position.y = 1.4
	add_child(_sound)


## Call every physics frame. `goal` runs from 0 at an ordinary run to 1 at full speed.
func live(goal: float, on_ground: bool, delta: float) -> void:
	_amount = lerpf(_amount, goal, 1.0 - exp(-6.0 * delta))
	if goal <= 0.0 and _amount < 0.01:
		_amount = 0.0
	_travel += delta * lerpf(1.0, 2.7, _amount)
	_ribbons.visible = _amount > 0.0
	_look.set_shader_parameter(&"amount", _amount)
	_look.set_shader_parameter(&"travel", _travel)
	if goal > 0.97 and _ready_to_burst:
		_ready_to_burst = false
		burst(Vector3(0.0, 1.05, -0.5), Vector3.BACK, 3.6)
	elif goal < 0.4:
		_ready_to_burst = true
	var dry := false
	if _amount > 0.25 and on_ground and SoundKit.stage != null:
		dry = not SoundKit.stage.footing(global_position, null) in ["water", "wood", "metal", "tile"]
	_dust.emitting = dry
	_dust.amount_ratio = clampf(_amount, 0.1, 1.0)
	_sound.pitch_scale = lerpf(1.0, 1.7, _amount)
	SoundKit.ease_to(_sound, _amount * LOUD * minf(strength, 1.5), delta, 0.35)


## Everything stops at once, such as when getting on a vehicle.
func still() -> void:
	_amount = 0.0
	_ribbons.hide()
	_dust.emitting = false
	_sound.stop()
	_sound.volume_db = -60.0


## A ring of air, at a place and facing a way seen from the character, that grows to this many metres across.
func burst(place: Vector3, way: Vector3, size: float) -> void:
	bursts += 1
	SoundKit.play("suit/rush", global_transform * place, -9.0, 1.15, 1.0, 3.0)
	var ring := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var look := PaintKit.bare_material(RING, {&"age": 0.0, &"luck": randf() * TAU, &"strength": 0.7 * strength})
	quad.material = look
	ring.mesh = quad
	ring.layers = WaterMirror.UNREFLECTED
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true # It stays where it burst.
	add_child(ring)
	var facing := Basis(Quaternion(Vector3.BACK, way.normalized())) # A quad faces +Z.
	ring.global_transform = global_transform.orthonormalized() * Transform3D(facing, place)
	var grow := ring.create_tween()
	grow.tween_method(func(age: float) -> void: look.set_shader_parameter(&"age", age), 0.0, 1.0, RING_LIFE)
	grow.tween_callback(ring.queue_free)


## Dust takes the color of the map's earth.
func color_dust(colors: MapColors) -> void:
	_dust_look.set_shader_parameter(&"tint", Color(colors.earth_color.lerp(colors.dry_grass_color, 0.6).lightened(0.1), 0.22 * strength))


func _make_dust() -> void:
	_dust = GPUParticles3D.new()
	_dust.amount = 26
	_dust.lifetime = 0.9
	_dust.emitting = false
	_dust.local_coords = false
	_dust.visibility_aabb = AABB(Vector3(-14.0, -3.0, -14.0), Vector3(28.0, 8.0, 28.0))
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.layers = WaterMirror.UNREFLECTED
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(0.25, 0.03, 0.2)
	how.direction = Vector3(0.0, 0.5, 1.0)
	how.spread = 32.0
	how.initial_velocity_min = 0.5
	how.initial_velocity_max = 2.2
	how.gravity = Vector3(0.0, 0.3, 0.0)
	how.damping_min = 1.0
	how.damping_max = 2.0
	how.scale_min = 0.5
	how.scale_max = 1.2
	how.angle_max = 360.0
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	how.color_ramp = fade
	_dust.process_material = how
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	_dust_look = PaintKit.bare_material(DUST, {&"picture": soft, &"tint": Color(0.6, 0.58, 0.5, 0.22 * strength), &"melt": 0.4})
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.3
	quad.material = _dust_look
	_dust.draw_pass_1 = quad
	_dust.position = Vector3(0.0, 0.12, 0.35)
	add_child(_dust)
