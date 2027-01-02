class_name Atmosphere
extends Node3D
## Controls light, sky, air, the paint effect and graphics quality.

## Lightning came down: the flat direction to it and how many metres away it is.
signal struck(way: Vector3, away: float)

enum Quality { LOW, MEDIUM, HIGH }

## How far toward the sun, in metres, to look for things that cast shadows. Too short, and the shadow of a
## tall cliff comes and goes as the camera turns. Check with tests/turning.gd.
const SHADOW_REACH: float = 100.0
const MOODS: Array[Mood] = [
	preload("res://moods/golden_hour.tres"),
	preload("res://moods/clear_morning.tres"),
	preload("res://moods/moonlit_night.tres"),
	preload("res://moods/gathering_dread.tres"),
]
const WEATHERS: Array[Weather] = [
	preload("res://weather/clear.tres"),
	preload("res://weather/fog.tres"),
	preload("res://weather/rain.tres"),
	preload("res://weather/storm.tres"),
	preload("res://weather/snow.tres"),
]
const BLENDED: Array[StringName] = [
	&"sun_color", &"sun_energy", &"sun_height", &"sun_side", &"sun_size", &"sun_glow", &"sun_glow_color",
	&"sky_top", &"sky_middle", &"sky_horizon", &"cloud_light", &"cloud_shadow", &"cloud_cover",
	&"cloud_speed", &"stars", &"shadow_tint", &"shadow_fill", &"haze_color", &"haze", &"mist", &"wind",
	&"mote_color", &"exposure", &"contrast", &"saturation", &"glow", &"glow_start",
	&"god_rays", &"fireflies", &"birds",
	&"grade_shadows", &"grade_middle", &"grade_lights",
]
## Weather that needs open sky above. The rest is the light and air around it.
const FALLING_WEATHER: Array[StringName] = [&"rain", &"snow", &"fog_banks", &"wetness", &"snow_cover"]
const GRADE_STEPS: int = 256
## Rain and fog pull every mood toward this cooler, flatter grade.
const WET_GRADE: Array[Color] = [Color(0.48, 0.5, 0.54), Color(0.48, 0.5, 0.52), Color(0.48, 0.5, 0.52)]
## How far light spreads around glowing things, from a tight halo to a wide haze.
const BLOOM_STRENGTH: float = 2.0
const BLOOM_SPREAD: Array[float] = [0.0, 0.5, 0.9, 1.0, 0.8, 0.5, 0.25]
## The same where lights are clean: a tight glow only.
const CLEAN_SPREAD: Array[float] = [0.35, 0.8, 0.7, 0.35, 0.12, 0.0, 0.0]
const SAVE_PATH: String = "user://look.cfg"
## Where colors stay pure: how bright a thing must be to turn white, and how much light the picture gets, so that slider 1 looks right.
const PURE_WHITE: float = 5.0
const PURE_EXPOSURE: float = 0.8
## Goes up when the colors of the whole picture are made anew. A brightness saved before that was chosen for another picture, and is forgotten.
const TONE: int = 2

## Seconds to change from one mood to another.
@export_range(0.0, 20.0, 0.5) var mood_change_time: float = 4.0
## Seconds for new weather to roll in.
@export_range(0.0, 60.0, 0.5) var weather_change_time: float = 7.0
## Seconds for the ground to become soaked, and to dry again.
@export_range(1.0, 120.0, 1.0) var soak_time: float = 10.0
@export_range(1.0, 120.0, 1.0) var dry_time: float = 30.0
## Seconds for snow to settle, and to melt again.
@export_range(1.0, 120.0, 1.0) var snow_settle_time: float = 25.0
@export_range(1.0, 120.0, 1.0) var snow_melt_time: float = 20.0

@export_group("Look")
## How much fine detail melts into dabs of paint.
@export_range(0.0, 1.0, 0.05) var paint: float = 0.3
## How strongly brush strokes show on surfaces.
@export_range(0.0, 1.5, 0.05) var brush_strokes: float = 0.7
## Darkness of the thin outlines.
@export_range(0.0, 1.0, 0.05) var outlines: float = 0.5
## 0.02 is a crisp comic edge between light and dark, 0.6 is very soft.
@export_range(0.02, 0.6, 0.02) var softness: float = 0.22
## Bright edges on things lit from behind.
@export_range(0.0, 3.0, 0.1) var rim_light: float = 1.2
@export_range(0.0, 3.0, 0.1) var mist_amount: float = 1.0
## How strongly shafts of sunlight show.
@export_range(0.0, 3.0, 0.1) var sun_rays: float = 1.0
@export_range(0.0, 3.0, 0.1) var glow_amount: float = 1.0
@export_range(0.4, 2.0, 0.05) var brightness: float = 1.0
## How strongly each mood tints the dark, middle and bright parts of the picture.
@export_range(0.0, 2.0, 0.05) var color_grading: float = 1.0
## How clearly the river mirrors the world above it. Off on Low quality.
@export_range(0.0, 1.0, 0.05) var reflections: float = 1.0
## How heavy rain, snow and fog banks are.
@export_range(0.2, 1.5, 0.05) var weather_strength: float = 1.0
## Brightness of lightning flashes. 0 turns the flash off but keeps the bolts.
@export_range(0.0, 1.5, 0.05) var lightning_flash: float = 1.0
## How many leaves, birds and fireflies there are.
@export_range(0.0, 1.5, 0.05) var living_air: float = 1.0

var quality: Quality = Quality.HIGH
var mood_index: int = 0
var weather_index: int = 0
## How soaked and how snowed-over the world is right now, 0 to 1.
var soaked: float = 0.0
var snowed: float = 0.0
## Where the grass is trodden down, and how much.
var grass_press: Vector4 = Vector4.ZERO

var _now: Mood = Mood.new()
var _seen: Mood = Mood.new()
var _air: Weather = Weather.new()
var _felt: Weather = Weather.new() # The weather as it reaches this place.
var _place: Surroundings = Surroundings.new()
var _tween: Tween
var _weather_tween: Tween
var _effects: WeatherEffects
var _life: AirLife
var _flash_light: DirectionalLight3D
var _flashing: bool = false
var _since_step: float = 0.0
var _pressed_before: float = 0.0
var _sky: ShaderMaterial
var _finish: ShaderMaterial
var _grade: ImageTexture
var _graded: Array[Color] = []
var _mirror_sun: DirectionalLight3D

@onready var _environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _motes: GPUParticles3D = $Motes


func _ready() -> void:
	_sky = _environment.sky.sky_material
	get_window().size_changed.connect(_fit_resolution)
	_finish = ($Finish as MeshInstance3D).get_surface_override_material(0)
	for key in BLENDED:
		_now.set(key, MOODS[0].get(key))
	($Finish as MeshInstance3D).layers = WaterMirror.UNREFLECTED
	_finish.set_shader_parameter(&"noise", PaintKit.NOISE)
	_motes.layers = WaterMirror.UNREFLECTED
	# Only things brighter than the mood's glow_start bloom, so the glow stays around runes, fireflies and the sun.
	_environment.glow_bloom = 0.0
	_environment.glow_hdr_scale = 0.5
	_environment.glow_hdr_luminance_cap = 5.0
	_environment.glow_strength = 1.12 # How well light survives the spreading. Small changes matter a lot.
	for level in BLOOM_SPREAD.size():
		_environment.set_glow_level(level, BLOOM_SPREAD[level])
	# Reflections have their own sun with simpler shadows, because drawing them all twice is slow.
	_mirror_sun = DirectionalLight3D.new()
	_mirror_sun.layers = WaterMirror.ONLY_REFLECTED
	_mirror_sun.light_volumetric_fog_energy = 0.0
	_mirror_sun.shadow_enabled = true
	_mirror_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_mirror_sun.directional_shadow_max_distance = 45.0 # Reflected shadows farther off are too faint to miss.
	add_child(_mirror_sun)
	_sun.layers = WaterMirror.UNREFLECTED
	_sun.directional_shadow_pancake_size = SHADOW_REACH
	_mirror_sun.directional_shadow_pancake_size = SHADOW_REACH
	_effects = WeatherEffects.new()
	add_child(_effects)
	_effects.struck.connect(struck.emit)
	_life = AirLife.new()
	add_child(_life)
	_flash_light = DirectionalLight3D.new()
	_flash_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_flash_light.light_color = Color(0.72, 0.8, 1.0)
	_flash_light.light_volumetric_fog_energy = 0.3
	_flash_light.hide()
	add_child(_flash_light)


func _process(delta: float) -> void:
	var wet := move_toward(soaked, _felt.wetness, delta / (soak_time if _felt.wetness > soaked else dry_time))
	var white := move_toward(snowed, _felt.snow_cover, delta / (snow_settle_time if _felt.snow_cover > snowed else snow_melt_time))
	if wet != soaked or white != snowed:
		soaked = wet
		snowed = white
		_show_surfaces()
	if _effects.flash > 0.0 or _flashing:
		_show_flash()


## Call once the map exists, because quality also changes the amount of grass.
func start() -> void:
	load_choices()
	if OS.get_cmdline_user_args().has("low"): # From "Play safely.bat", for graphics cards that crash.
		quality = Quality.LOW
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = Vector2i(1280, 720)
	set_quality(quality)
	set_weather(weather_index, true)
	set_mood(mood_index, true)


## Call when a map opens: how much sky and weather reaches it. Changes at once.
func enter(place: Surroundings) -> void:
	_place = place if place != null else Surroundings.new()
	apply()
	soaked = _felt.wetness
	snowed = _felt.snow_cover
	_show_surfaces()


func follow(place: Vector3) -> void:
	_motes.global_position = place + Vector3.UP * 3.0
	_effects.follow(place)
	_life.follow(place)


## Grass bends under feet. When they leave the ground it stays behind and springs back up.
func press_grass(place: Vector3, on_ground: bool, delta: float) -> void:
	if on_ground:
		if _since_step > 0.0:
			grass_press.w = 0.0 # A fresh landing, perhaps somewhere else.
			_since_step = 0.0
		grass_press = Vector4(place.x, place.y, place.z, move_toward(grass_press.w, 1.0, delta * 9.0))
	else:
		if _since_step == 0.0:
			_pressed_before = grass_press.w
		_since_step += delta
		grass_press.w = _pressed_before * exp(-_since_step * 6.0) * cos(_since_step * 13.0)
	RenderingServer.global_shader_parameter_set(&"grass_press", grass_press)
	RenderingServer.global_shader_parameter_set(&"nearby_feet", Vector4(place.x, place.y, place.z, clampf(grass_press.w, 0.0, 1.0) if on_ground else 0.0))


## Smears the edges of the picture away from the middle, for great speed. 0 is none.
func streak(amount: float) -> void:
	_finish.set_shader_parameter(&"rush", amount if amount > 0.01 else 0.0)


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


func set_weather(index: int, immediately: bool = false) -> void:
	weather_index = clampi(index, 0, WEATHERS.size() - 1)
	var goal := WEATHERS[weather_index]
	if _weather_tween != null:
		_weather_tween.kill()
	if immediately or weather_change_time <= 0.0:
		_blend_weather(1.0, goal, goal)
		soaked = goal.wetness * _place.falling
		snowed = goal.snow_cover * _place.falling
		_show_surfaces()
		return
	var from: Weather = _air.duplicate()
	_weather_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_weather_tween.tween_method(_blend_weather.bind(from, goal), 0.0, 1.0, weather_change_time)


## The air as it is felt here, for whoever makes it heard.
func heard_air() -> Dictionary[StringName, float]:
	return {
		&"rain": minf(_felt.rain * weather_strength, 1.0), &"wind": _seen.wind, &"birds": _seen.birds * _felt.birds,
		&"stars": _seen.stars, &"sun_height": _seen.sun_height, &"snow_cover": snowed,
	}


## Throws a bolt of lightning now.
func strike() -> void:
	_effects.strike()


func set_quality(level: Quality) -> void:
	quality = level
	var viewport := get_viewport()
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	_fit_resolution()
	_environment.volumetric_fog_enabled = level != Quality.LOW
	_sun.directional_shadow_max_distance = [70.0, 130.0, 160.0][level]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH][level])
	_finish.set_shader_parameter(&"paint_radius", [2, 3, 4][level])
	_finish.set_shader_parameter(&"paint_taps", [2, 3, 3][level])
	_finish.set_shader_parameter(&"ray_steps", [10, 20, 32][level])
	_motes.amount_ratio = [0.3, 0.7, 1.0][level]
	get_tree().call_group(&"foliage", &"set_grass_amount", [0.25, 0.6, 1.0][level])
	get_tree().call_group(&"grass", &"set_quality", level)
	RenderingServer.global_shader_parameter_set(&"parallax_steps", [0, 6, 12][level])
	get_tree().call_group(&"map_lights", &"set_shadow_count", [0, 2, 4][level])
	apply()


## Very sharp screens have more pixels than the painted look needs. Drawing the 3D world
## at a sensible height keeps things smooth; menus and text stay fully sharp.
func _fit_resolution() -> void:
	var tallest: float = [720.0, 1080.0, 1200.0][quality]
	var height := float(get_window().size.y)
	get_viewport().scaling_3d_scale = clampf(tallest / maxf(height, 1.0), 0.4, 1.0)
	# How many points on the screen a simpler version of a model may be off. Godot counts the window's points, which are smaller than those drawn.
	get_viewport().mesh_lod_threshold = [1.5, 1.2, 1.0][quality] / get_viewport().scaling_3d_scale


## Sends the current mood and look settings to the renderer.
func apply() -> void:
	_mix_mood_and_weather()
	_sun.light_color = _seen.sun_color
	_sun.light_energy = _seen.sun_energy
	_sun.rotation_degrees = Vector3(-_seen.sun_height, 180.0 + _seen.sun_side, 0.0)

	_mirror_sun.light_color = _sun.light_color
	_mirror_sun.light_energy = _sun.light_energy
	_mirror_sun.rotation = _sun.rotation
	RenderingServer.global_shader_parameter_set(&"sun_way", _sun.global_basis.z)
	get_tree().call_group(&"far_land", &"set_sun", _sun.global_basis.z)
	_light_nearby()
	get_tree().call_group(&"mirrors", &"set_mirror", [0.0, 0.35, 0.42][quality], reflections)

	var sky_values: Dictionary[StringName, Variant] = {
		&"top_color": _seen.sky_top, &"middle_color": _seen.sky_middle, &"horizon_color": _seen.sky_horizon,
		&"sun_glow_color": _seen.sun_glow_color, &"sun_glow": _seen.sun_glow, &"sun_size": _seen.sun_size,
		&"cloud_light_color": _seen.cloud_light, &"cloud_shadow_color": _seen.cloud_shadow,
		&"cloud_cover": _seen.cloud_cover, &"cloud_speed": _seen.cloud_speed, &"stars": _seen.stars,
		&"overcast": _felt.overcast, &"puffy": _place.puffy_clouds,
		&"flocks": _place.cloud_flocks, &"towers": _place.cloud_towers, &"streaks": _place.cloud_streaks, &"smog": _place.smog, &"smog_color": _place.smog_color,
	}
	for key: StringName in sky_values:
		_sky.set_shader_parameter(key, sky_values[key])

	get_tree().call_group(&"vistas", &"set_night", _seen.stars)
	var far_color := _seen.haze_color.lerp(_seen.sky_middle, 0.6)
	var far_air := clampf(0.42 + _seen.haze * mist_amount * 240.0 + _felt.fog_banks * mist_amount * 0.9, 0.0, 1.9)
	get_tree().call_group(&"vistas", &"set_air", far_color, far_air)
	_environment.ambient_light_color = _seen.shadow_tint
	_light_shade()
	_environment.ambient_light_energy = _seen.shadow_fill
	_environment.fog_light_color = _seen.haze_color
	_environment.fog_density = _seen.haze * mist_amount
	_environment.volumetric_fog_density = _seen.mist * mist_amount
	_environment.volumetric_fog_albedo = _seen.haze_color.lerp(Color.WHITE, 0.5)
	_environment.tonemap_exposure = _seen.exposure * brightness * lerpf(1.0, 1.07, _place.clear_highlights) * lerpf(1.0, sqrt(_seen.shade_lift), _place.sky_light) * (PURE_EXPOSURE if _place.pure_color else 1.0)
	_environment.fog_height = lerpf(_place.low_mist_height, _place.low_mist_height_in_fog, _felt.valley_fog)
	_environment.fog_height_density = lerpf(0.022, 0.05, _felt.valley_fog)
	_environment.fog_sun_scatter = 0.12
	if get_tree().has_group(&"far_land"):
		# Towns, towers and lakes stand in the same air as the grown land around them. The sums are those of `veil` in far_air.gdshaderinc.
		_environment.fog_light_color = far_color
		_environment.fog_density = 1.0 / lerpf(8000.0, 2600.0, minf(far_air, 1.0)) + maxf(far_air - 1.0, 0.0) * 0.0016
		_environment.fog_height_density = 0.0
		_environment.fog_sun_scatter = 0.0
	_environment.adjustment_contrast = _seen.contrast
	_environment.adjustment_saturation = _seen.saturation
	_environment.glow_intensity = _seen.glow * glow_amount * BLOOM_STRENGTH
	_environment.glow_hdr_threshold = _seen.glow_start
	_show_grade()

	_finish.set_shader_parameter(&"paint_amount", paint)
	_finish.set_shader_parameter(&"outline_amount", outlines)
	_finish.set_shader_parameter(&"outline_reach", lerpf(90.0, 14.0, _felt.fog_banks))
	(_motes.material_override as StandardMaterial3D).albedo_color = _seen.mote_color
	(_motes.material_override as StandardMaterial3D).emission = _seen.mote_color

	var glow_color := _seen.sun_glow_color.srgb_to_linear()
	_finish.set_shader_parameter(&"ray_color", Vector3(glow_color.r, glow_color.g, glow_color.b))
	_finish.set_shader_parameter(&"sun_direction", _sun.global_basis.z)
	_finish.set_shader_parameter(&"ray_strength", _seen.god_rays * sun_rays * 0.95 * lerpf(1.0, 0.8, _place.layered_mist))
	_layer_mist()
	_motes.visible = _felt.rain + _felt.snow < 0.3

	var falling: Weather = _felt.duplicate()
	falling.rain = minf(_felt.rain * weather_strength, 1.0)
	falling.snow = minf(_felt.snow * weather_strength, 1.0)
	falling.fog_banks = _felt.fog_banks * weather_strength * mist_amount
	_effects.show_weather(falling, _seen.wind, [0.35, 0.7, 1.0][quality])
	var light := _seen.shadow_tint * _seen.shadow_fill * 0.7 + _seen.sun_color * _seen.sun_energy * 0.3
	light.a = 1.0
	_effects.show_light(light, _seen.haze_color)
	var darkness := maxf(maxf(_seen.stars, 1.0 - _place.daylight), maxf(_felt.overcast * 0.5, smoothstep(30.0, 5.0, _seen.sun_height) * 0.3))
	get_tree().call_group(&"windows", &"set_light", light, darkness)
	RenderingServer.global_shader_parameter_set(&"glow_air", Vector2(smoothstep(0.0, 1.0, darkness) + darkness * 0.15, _felt.rain))
	_life.show_life(_felt.leaves * living_air, _seen.birds * _felt.birds * living_air,
			_seen.fireflies * (1.0 - minf(_felt.rain + _felt.snow, 1.0)) * living_air, _seen.wind)
	_life.show_light(light)

	var sheen := _seen.sky_horizon.lerp(_seen.sky_middle, 0.4).srgb_to_linear()
	var globals: Dictionary[StringName, Variant] = {
		&"brush_strength": brush_strokes, &"band_softness": softness, &"rim_strength": rim_light,
		&"wind_strength": _seen.wind, &"cloud_shadow_strength": 0.55 * (1.0 - _felt.overcast), &"drifting_clouds": _place.cloud_shadows,
		&"rainfall": falling.rain,
		&"water_sheen": Vector3(sheen.r, sheen.g, sheen.b) * 0.5 * lerpf(0.15, 1.0, _place.daylight),
	}
	if _place.own_environment != null:
		globals[&"cloud_shadow_strength"] = 0.0
	for key: StringName in globals:
		RenderingServer.global_shader_parameter_set(key, globals[key])
	_step_aside(_place.own_environment)


## A place with a sky and light of its own gets none of the painting. Without one, everything is as usual.
func _step_aside(own: Environment) -> void:
	($WorldEnvironment as WorldEnvironment).environment = own if own != null else _environment
	($Finish as MeshInstance3D).visible = own == null
	if own != null:
		_motes.hide()


func save_choices() -> void:
	var file := ConfigFile.new()
	file.set_value("look", "quality", quality)
	file.set_value("look", "tone", TONE)
	file.set_value("look", "mood", mood_index)
	file.set_value("look", "weather", weather_index)
	for key: StringName in LookPanel.SLIDERS:
		file.set_value("look", key, get(key))
	file.save(SAVE_PATH)


func load_choices() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK:
		quality = _first_quality()
		return
	quality = clampi(file.get_value("look", "quality", quality), 0, 2) as Quality
	mood_index = file.get_value("look", "mood", mood_index)
	weather_index = file.get_value("look", "weather", weather_index)
	for key: StringName in LookPanel.SLIDERS:
		if key != &"brightness" or file.get_value("look", "tone", 1) == TONE:
			set(key, file.get_value("look", key, get(key)))


## What a computer starts with until somebody chooses: graphics built into the processor begin on Low.
func _first_quality() -> Quality:
	var built_in := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	return Quality.LOW if built_in else quality


func _blend(amount: float, from: Mood, to: Mood) -> void:
	for key in BLENDED:
		_now.set(key, lerp(from.get(key), to.get(key), amount))
	apply()


func _blend_weather(amount: float, from: Weather, to: Weather) -> void:
	for key in Weather.BLENDED:
		_air.set(key, lerpf(from.get(key), to.get(key), amount))
	apply()


## What you actually see: the chosen mood as the current weather leaves it.
func _mix_mood_and_weather() -> void:
	_feel_weather()
	for key in BLENDED:
		_seen.set(key, _now.get(key))
	var cover := _felt.overcast
	var dim := 1.0 - _felt.darkness
	for key: StringName in [&"sky_top", &"sky_middle", &"sky_horizon", &"cloud_light", &"cloud_shadow", &"haze_color"]:
		_seen.set(key, _clouded(_now.get(key), cover * 0.7, dim))
	_seen.sun_color = _clouded(_now.sun_color, cover * 0.6, 1.0)
	_seen.sun_energy *= _felt.sunlight
	_seen.sun_glow *= 1.0 - cover * 0.92
	_seen.god_rays *= maxf(1.0 - cover * 1.3, 0.0)
	_seen.stars *= 1.0 - cover
	_seen.cloud_cover = lerpf(_now.cloud_cover, 0.9, cover)
	_seen.shadow_tint = _clouded(_now.shadow_tint, cover * 0.4, 1.0)
	_seen.shadow_fill *= (1.0 + cover * 0.9) * lerpf(1.0, dim, 0.5)
	_seen.haze *= _felt.haze
	_seen.wind *= _felt.wind
	_seen.grade_shadows = _now.grade_shadows.lerp(WET_GRADE[0], cover * 0.6)
	_seen.grade_middle = _now.grade_middle.lerp(WET_GRADE[1], cover * 0.6)
	_seen.grade_lights = _now.grade_lights.lerp(WET_GRADE[2], cover * 0.6)
	_mix_place()


## The chosen weather, as much of it as gets in here.
func _feel_weather() -> void:
	var calm := Weather.new()
	for key in Weather.BLENDED:
		var share := _place.clouds
		if key in FALLING_WEATHER:
			share = _place.falling
		_felt.set(key, lerpf(calm.get(key), _air.get(key), share))
	_felt.leaves *= _place.leaves
	_felt.birds *= _place.birds


## What the place itself does to the light and air.
func _mix_place() -> void:
	_seen.sun_energy *= _place.sun
	_seen.god_rays *= _place.sun
	_seen.sun_glow *= _place.sun
	var from_sky := _seen.shadow_fill * _place.daylight
	var fill := from_sky + _place.own_light_strength
	_seen.shadow_tint = _place.own_light.lerp(_seen.shadow_tint, from_sky / maxf(fill, 0.001))
	_seen.shadow_fill = fill
	_seen.haze_color = _seen.haze_color.lerp(_place.air_color, _place.air_color_share)
	_seen.mist *= _place.mist
	var gray := Color(0.5, 0.5, 0.5, 0.0)
	_seen.grade_shadows += _place.grade_shadows - gray - Color(0.0, 0.0, 0.0, 1.0)
	_seen.grade_middle += _place.grade_middle - gray - Color(0.0, 0.0, 0.0, 1.0)
	_seen.grade_lights += _place.grade_lights - gray - Color(0.0, 0.0, 0.0, 1.0)
	# Shade that has the sky's own color needs no second tint on top.
	var dark := _seen.grade_shadows
	var plain := (dark.r + dark.g + dark.b) / 3.0
	_seen.grade_shadows = dark.lerp(Color(plain, plain, plain, dark.a), 0.65 * _place.sky_light)
	_seen.saturation *= _place.saturation
	_seen.wind *= _place.wind
	_seen.fireflies *= _place.fireflies
	if _place.own_environment != null:
		_seen.sun_color = _place.own_sun_color
		_seen.sun_energy = _place.own_sun_energy
		_seen.sun_height = _place.own_sun_height
		_seen.sun_side = _place.own_sun_side
		_seen.stars = 0.0


## Shade is light too: from the sky above, warmer toward the sun, and thrown back by the ground (`sky_light` of the place).
func _light_shade() -> void:
	var share := _place.sky_light
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if share > 0.0 else Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_sky_contribution = share
	if share <= 0.0:
		return
	_environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	var tint := _seen.shadow_tint.srgb_to_linear()
	var gray := tint.get_luminance()
	var sky := _seen.sky_middle.lerp(_seen.sky_top, 0.6).srgb_to_linear()
	sky *= gray / maxf(sky.get_luminance(), 0.01)
	var rim := _seen.sky_horizon.srgb_to_linear()
	rim *= gray / maxf(rim.get_luminance(), 0.01)
	var above := tint.lerp(sky, 0.35).lerp(Color(gray, gray, gray), 0.15) * 1.3
	var beside := tint.lerp(rim, 0.45) * 0.85
	var sun := _seen.sun_color.srgb_to_linear() * _seen.sun_energy
	var height := sin(deg_to_rad(maxf(_seen.sun_height, 0.0)))
	var below := _place.ground_light.srgb_to_linear() * (sun * (0.12 + 0.35 * height) + tint * 0.55)
	var sunward := _seen.sun_glow_color.srgb_to_linear() * gray * minf(_seen.sun_glow, 1.0) * 0.9
	for part: Array in [[&"shade_above", above], [&"shade_beside", beside], [&"shade_below", below], [&"shade_sunward", sunward]]:
		var color: Color = part[1] * lerpf(1.0, _seen.shade_lift, share)
		_sky.set_shader_parameter(part[0], Vector3(color.r, color.g, color.b))


## Soft shade in corners and where things touch, and sunlight thrown back by ground and cliffs.
func _light_nearby() -> void:
	var share := _place.contact_shadows
	_environment.ssao_enabled = quality == Quality.HIGH or (quality == Quality.MEDIUM and share > 0.0)
	_environment.ssao_radius = lerpf(1.2, 0.9, share)
	_environment.ssao_intensity = lerpf(1.4, 2.4, share)
	_environment.ssao_light_affect = lerpf(0.1, 0.3, share)
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC if _place.pure_color else Environment.TONE_MAPPER_AGX
	_environment.tonemap_white = PURE_WHITE
	_environment.tonemap_agx_white = lerpf(16.29, 5.0, _place.clear_highlights)
	_environment.tonemap_agx_contrast = lerpf(1.25, 1.27, _place.clear_highlights)
	var sun := _seen.sun_color.srgb_to_linear() * _seen.sun_energy
	var way := _sun.global_basis.z
	RenderingServer.global_shader_parameter_set(&"one_sun", _place.one_sun)
	var dim := _seen.shadow_tint.srgb_to_linear() * _seen.shadow_fill * lerpf(1.0, 0.85 * _seen.shade_lift, _place.sky_light)
	RenderingServer.global_shader_parameter_set(&"own_shade_light", Vector4(dim.r, dim.g, dim.b, _place.colored_shade))
	RenderingServer.global_shader_parameter_set(&"quiet_land", 1.0 if _place.quiet_land else 0.0)
	RenderingServer.global_shader_parameter_set(&"nearby_light", Vector4(sun.r, sun.g, sun.b, share * 0.6))
	RenderingServer.global_shader_parameter_set(&"nearby_sun", Vector4(way.x, way.y, way.z, _place.bounced_light * 0.5))


## Sheets of mist on the land, in place of most of the fog that fills the air, and how far lights spread in it.
func _layer_mist() -> void:
	var share := _place.layered_mist
	_environment.volumetric_fog_density *= lerpf(1.0, lerpf(0.3, 1.0, _felt.fog_banks), share)
	_finish.set_shader_parameter(&"mist", clampf(share * mist_amount * (0.3 + _seen.mist * 75.0 + _felt.fog_banks * 0.7), 0.0, 1.6))
	_finish.set_shader_parameter(&"mist_color", _seen.haze_color.lerp(_seen.sky_horizon, 0.3))
	_finish.set_shader_parameter(&"mist_depth", _felt.fog_banks)
	_finish.set_shader_parameter(&"mist_level", _place.mist_level)
	_finish.set_shader_parameter(&"bands", _place.distance_mist * lerpf(0.9, 1.1, clampf(mist_amount / 2.0, 0.0, 1.0)))
	_finish.set_shader_parameter(&"band_color", _seen.haze_color.lerp(_seen.sky_middle, 0.12))
	_finish.set_shader_parameter(&"soft_rays", share)
	RenderingServer.global_shader_parameter_set(&"clean_lights", _place.clean_lights)
	for level in BLOOM_SPREAD.size():
		_environment.set_glow_level(level, lerpf(BLOOM_SPREAD[level], CLEAN_SPREAD[level], _place.clean_lights))


## Color grading: one curve each for red, green and blue, bent by the mood's tints.
func _show_grade() -> void:
	var tints: Array[Color] = []
	for tint: Color in [_seen.grade_shadows, _seen.grade_middle, _seen.grade_lights]:
		tints.append((tint - Color(0.5, 0.5, 0.5, 0.0)) * color_grading)
	if tints == _graded:
		return
	_graded = tints
	var curve := Image.create_empty(GRADE_STEPS, 1, false, Image.FORMAT_RGBAF)
	for step in GRADE_STEPS:
		var tone := step / float(GRADE_STEPS - 1)
		var dark := (1.0 - tone) * (1.0 - tone) * smoothstep(0.0, 0.12, tone) # Black stays black.
		var middle := 2.0 * tone * (1.0 - tone)
		var push := tints[0] * dark + tints[1] * middle + tints[2] * tone * tone
		curve.set_pixel(step, 0, Color(
			clampf(tone + push.r, 0.0, 1.0), clampf(tone + push.g, 0.0, 1.0), clampf(tone + push.b, 0.0, 1.0)))
	if _grade == null:
		_grade = ImageTexture.create_from_image(curve)
		_environment.adjustment_color_correction = _grade
	else:
		_grade.update(curve)


## Grayer and dimmer, but keeping some of the mood's own color.
func _clouded(color: Color, gray: float, dim: float) -> Color:
	var light := color.get_luminance()
	var result := color.lerp(Color(light * 0.9, light * 0.97, light * 1.08), gray) * dim
	result.a = 1.0
	return result


func _show_surfaces() -> void:
	RenderingServer.global_shader_parameter_set(&"wetness", soaked)
	RenderingServer.global_shader_parameter_set(&"snow_cover", snowed)


func _show_flash() -> void:
	var amount := _effects.flash * lightning_flash
	_flashing = amount > 0.0
	_flash_light.visible = amount > 0.01
	_flash_light.light_energy = amount * 1.5
	_flash_light.look_at_from_position(Vector3.ZERO, -_effects.flash_direction - Vector3.UP * 0.55)
	_effects.brighten(amount)
	_environment.ambient_light_energy = _seen.shadow_fill * (1.0 + amount * 0.8)
	_sky.set_shader_parameter(&"flash", amount)
	_sky.set_shader_parameter(&"flash_direction", _effects.flash_direction)
