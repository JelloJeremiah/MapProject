class_name Atmosphere
extends Node3D
## Controls light, sky, air, the paint effect and graphics quality.

enum Quality { LOW, MEDIUM, HIGH }

const MOODS: Array[Mood] = [
	preload("res://moods/golden_hour.tres"),
	preload("res://moods/clear_morning.tres"),
	preload("res://moods/moonlit_night.tres"),
	preload("res://moods/gathering_dread.tres"),
]
const BLENDED: Array[StringName] = [
	&"sun_color", &"sun_energy", &"sun_height", &"sun_side", &"sun_size", &"sun_glow", &"sun_glow_color",
	&"sky_top", &"sky_middle", &"sky_horizon", &"cloud_light", &"cloud_shadow", &"cloud_cover",
	&"cloud_speed", &"stars", &"shadow_tint", &"shadow_fill", &"haze_color", &"haze", &"mist", &"wind",
	&"mote_color", &"exposure", &"contrast", &"saturation", &"glow",
]
const SAVE_PATH: String = "user://look.cfg"

## Seconds to change from one mood to another.
@export_range(0.0, 20.0, 0.5) var mood_change_time: float = 4.0

@export_group("Look")
## How much fine detail melts into dabs of paint.
@export_range(0.0, 1.0, 0.05) var paint: float = 0.75
## How strongly brush strokes show on surfaces.
@export_range(0.0, 1.5, 0.05) var brush_strokes: float = 0.7
## Darkness of the thin outlines.
@export_range(0.0, 1.0, 0.05) var outlines: float = 0.5
## 0.02 is a crisp comic edge between light and dark, 0.6 is very soft.
@export_range(0.02, 0.6, 0.02) var softness: float = 0.22
## Bright edges on things lit from behind.
@export_range(0.0, 3.0, 0.1) var rim_light: float = 1.2
@export_range(0.0, 3.0, 0.1) var mist_amount: float = 1.0
@export_range(0.0, 3.0, 0.1) var glow_amount: float = 1.0
@export_range(0.4, 2.0, 0.05) var brightness: float = 1.0

var quality: Quality = Quality.HIGH
var mood_index: int = 0

var _now: Mood = Mood.new()
var _tween: Tween
var _sky: ShaderMaterial
var _finish: ShaderMaterial

@onready var _environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _motes: GPUParticles3D = $Motes


func _ready() -> void:
	_sky = _environment.sky.sky_material
	get_window().size_changed.connect(_fit_resolution)
	_finish = ($Finish as MeshInstance3D).get_surface_override_material(0)
	for key in BLENDED:
		_now.set(key, MOODS[0].get(key))


## Call once the map exists, because quality also changes the amount of grass.
func start() -> void:
	load_choices()
	set_quality(quality)
	set_mood(mood_index, true)


func follow(place: Vector3) -> void:
	_motes.global_position = place + Vector3.UP * 3.0
	RenderingServer.global_shader_parameter_set(&"player_position", place)


func set_mood(index: int, immediately: bool = false) -> void:
	mood_index = clampi(index, 0, MOODS.size() - 1)
	var goal := MOODS[mood_index]
	if _tween != null:
		_tween.kill()
	if immediately or mood_change_time <= 0.0:
		_blend(1.0, goal, goal)
		return
	var from: Mood = _now.duplicate()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_blend.bind(from, goal), 0.0, 1.0, mood_change_time)


func set_quality(level: Quality) -> void:
	quality = level
	var viewport := get_viewport()
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	_fit_resolution()
	_environment.volumetric_fog_enabled = level != Quality.LOW
	_environment.ssao_enabled = level == Quality.HIGH
	_sun.directional_shadow_max_distance = [70.0, 130.0, 200.0][level]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH][level])
	_finish.set_shader_parameter(&"paint_radius", [2, 3, 4][level])
	_motes.amount_ratio = [0.3, 0.7, 1.0][level]
	get_tree().call_group(&"foliage", &"set_grass_amount", [0.25, 0.6, 1.0][level])
	apply()


## Very sharp screens have more pixels than the painted look needs. Drawing the 3D world
## at a sensible height keeps things smooth; menus and text stay fully sharp.
func _fit_resolution() -> void:
	var tallest: float = [720.0, 1080.0, 1200.0][quality]
	var height := float(get_window().size.y)
	get_viewport().scaling_3d_scale = clampf(tallest / maxf(height, 1.0), 0.4, 1.0)


## Sends the current mood and look settings to the renderer.
func apply() -> void:
	_sun.light_color = _now.sun_color
	_sun.light_energy = _now.sun_energy
	_sun.rotation_degrees = Vector3(-_now.sun_height, 180.0 + _now.sun_side, 0.0)

	var sky_values: Dictionary[StringName, Variant] = {
		&"top_color": _now.sky_top, &"middle_color": _now.sky_middle, &"horizon_color": _now.sky_horizon,
		&"sun_glow_color": _now.sun_glow_color, &"sun_glow": _now.sun_glow, &"sun_size": _now.sun_size,
		&"cloud_light_color": _now.cloud_light, &"cloud_shadow_color": _now.cloud_shadow,
		&"cloud_cover": _now.cloud_cover, &"cloud_speed": _now.cloud_speed, &"stars": _now.stars,
	}
	for key: StringName in sky_values:
		_sky.set_shader_parameter(key, sky_values[key])

	_environment.ambient_light_color = _now.shadow_tint
	_environment.ambient_light_energy = _now.shadow_fill
	_environment.fog_light_color = _now.haze_color
	_environment.fog_density = _now.haze * mist_amount
	_environment.volumetric_fog_density = _now.mist * mist_amount
	_environment.volumetric_fog_albedo = _now.haze_color.lerp(Color.WHITE, 0.5)
	_environment.tonemap_exposure = _now.exposure * brightness
	_environment.adjustment_contrast = _now.contrast
	_environment.adjustment_saturation = _now.saturation
	_environment.glow_intensity = _now.glow * glow_amount

	_finish.set_shader_parameter(&"paint_amount", paint)
	_finish.set_shader_parameter(&"outline_amount", outlines)
	(_motes.material_override as StandardMaterial3D).albedo_color = _now.mote_color
	(_motes.material_override as StandardMaterial3D).emission = _now.mote_color

	var sheen := _now.sky_horizon.lerp(_now.sky_middle, 0.4).srgb_to_linear()
	var globals: Dictionary[StringName, Variant] = {
		&"brush_strength": brush_strokes, &"band_softness": softness, &"rim_strength": rim_light,
		&"wind_strength": _now.wind, &"cloud_shadow_strength": 0.55,
		&"water_sheen": Vector3(sheen.r, sheen.g, sheen.b) * 0.5,
	}
	for key: StringName in globals:
		RenderingServer.global_shader_parameter_set(key, globals[key])


func save_choices() -> void:
	var file := ConfigFile.new()
	file.set_value("look", "quality", quality)
	file.set_value("look", "mood", mood_index)
	for key: StringName in LookPanel.SLIDERS:
		file.set_value("look", key, get(key))
	file.save(SAVE_PATH)


func load_choices() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK:
		return
	quality = clampi(file.get_value("look", "quality", quality), 0, 2) as Quality
	mood_index = file.get_value("look", "mood", mood_index)
	for key: StringName in LookPanel.SLIDERS:
		set(key, file.get_value("look", key, get(key)))


func _blend(amount: float, from: Mood, to: Mood) -> void:
	for key in BLENDED:
		_now.set(key, lerp(from.get(key), to.get(key), amount))
	apply()
