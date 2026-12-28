class_name WeatherEffects
extends Node3D
## Everything that falls, drifts or flashes: rain, splashes, snow, fog banks and lightning.
## Atmosphere tells it how much of each there should be.

## A bolt came down: the flat direction to it and how many metres away it is.
signal struck(way: Vector3, away: float)

const FALLING: Shader = preload("res://shaders/falling.gdshader")
const SPLASH: Shader = preload("res://shaders/splash.gdshader")
const FOG_BANKS: Shader = preload("res://shaders/fog_banks.gdshader")
const LIGHTNING: Shader = preload("res://shaders/lightning.gdshader")
const RAIN_PIECES: int = 16000
const SNOW_PIECES: int = 15000
const SPLASHES: int = 420
const SPLASH_LIFE: float = 0.35
const MOST_ROOFS: int = 4 # As many as falling.gdshader has room for.

## Direction the wind blows toward.
const WIND := Vector3(0.49, 0.0, 0.87)

## Seconds between lightning strikes, shortest and longest.
@export var strike_gap: Vector2 = Vector2(5.0, 14.0)
@export_range(4.0, 30.0) var rain_speed: float = 15.0
@export_range(0.2, 5.0) var snow_speed: float = 1.3

## Brightness of the current flash and where it comes from. Atmosphere reads these.
var flash: float = 0.0
var flash_direction: Vector3 = Vector3.FORWARD

var _rain: MultiMeshInstance3D
var _snow: MultiMeshInstance3D
var _splashes: MultiMeshInstance3D
var _fog: FogVolume
var _bolt: MeshInstance3D
var _rain_look: ShaderMaterial
var _snow_look: ShaderMaterial
var _splash_look: ShaderMaterial
var _fog_look: ShaderMaterial
var _bolt_look: ShaderMaterial
var _rain_travelled := Vector3.ZERO
var _snow_travelled := Vector3.ZERO
var _fog_drift := Vector2.ZERO
var _rain_amount: float = 0.0
var _lightning: float = 0.0
var _wind: float = 1.0
var _detail: float = 1.0
var _next_splash: int = 0
var _clock: float = 0.0
var _until_strike: float = 3.0
var _since_strike: float = 100.0
var _random := RandomNumberGenerator.new()
var _roofs: Array[Projection] = [] # Buildings close by, where nothing falls.
var _until_roofs: float = 0.0


func _ready() -> void:
	top_level = true
	_random.randomize()
	_rain_look = _falling_look(0, Vector3(30.0, 18.0, 30.0), Vector2(0.008, 0.7))
	_rain = make_swarm(self, QuadMesh.new(), RAIN_PIECES, _rain_look)
	_snow_look = _falling_look(1, Vector3(34.0, 18.0, 34.0), Vector2(0.055, 0.055))
	_snow = make_swarm(self, QuadMesh.new(), SNOW_PIECES, _snow_look)
	_splash_look = PaintKit.bare_material(SPLASH, {&"life": SPLASH_LIFE})
	_splashes = make_swarm(self, QuadMesh.new(), SPLASHES, _splash_look)
	for index in SPLASHES:
		_splashes.multimesh.set_instance_custom_data(index, Color(-10.0, 0.0, 0.0, 0.0))

	for swarm: MultiMeshInstance3D in [_rain, _snow, _splashes]:
		swarm.layers = WaterMirror.UNREFLECTED

	_fog = FogVolume.new()
	_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_fog.size = Vector3(380.0, 36.0, 380.0)
	_fog_look = PaintKit.bare_material(FOG_BANKS, {&"noise": PaintKit.NOISE})
	_fog.material = _fog_look
	add_child(_fog)

	_bolt_look = PaintKit.bare_material(LIGHTNING)
	_bolt = PaintKit.add_mesh(self, null, _bolt_look)
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.hide()
	show_weather(Weather.new(), 1.0, 1.0)


## Many copies of one shape, each with its own random numbers for the shader to use.
static func make_swarm(parent: Node3D, mesh: Mesh, count: int, look: Material, colors: Array[Color] = []) -> MultiMeshInstance3D:
	var random := RandomNumberGenerator.new()
	random.seed = count
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = not colors.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = count
	for index in count:
		multimesh.set_instance_transform(index, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(index, Color(random.randf(), random.randf(), random.randf(), random.randf()))
		if not colors.is_empty():
			multimesh.set_instance_color(index, colors[random.randi() % colors.size()].srgb_to_linear())
	var swarm := MultiMeshInstance3D.new()
	swarm.multimesh = multimesh
	swarm.material_override = look
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves the pieces, so never skip drawing them.
	swarm.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	parent.add_child(swarm)
	return swarm


## `detail` is 0 to 1 and follows the graphics quality.
func show_weather(weather: Weather, wind: float, detail: float) -> void:
	_wind = wind
	_detail = detail
	_rain_amount = weather.rain
	_lightning = weather.lightning
	_rain.visible = weather.rain > 0.01
	_rain.multimesh.visible_instance_count = int(RAIN_PIECES * clampf(weather.rain, 0.0, 1.0) * detail)
	_rain_look.set_shader_parameter(&"strength", 0.5 + 0.1 * weather.rain)
	_rain_look.set_shader_parameter(&"direction", _rain_velocity().normalized())
	_splashes.visible = _rain.visible
	_snow.visible = weather.snow > 0.01
	_snow.multimesh.visible_instance_count = int(SNOW_PIECES * clampf(weather.snow, 0.0, 1.0) * detail)
	_snow_look.set_shader_parameter(&"strength", 0.9)
	_fog.visible = weather.fog_banks > 0.01
	_fog_look.set_shader_parameter(&"amount", weather.fog_banks * 0.17)


## Colors falling things to match the light around them.
func show_light(light: Color, haze: Color) -> void:
	var rain_tint := light.lerp(haze, 0.4).lightened(0.42).srgb_to_linear()
	var snow_tint := light.lightened(0.35).srgb_to_linear()
	_rain_look.set_shader_parameter(&"tint", Vector3(rain_tint.r, rain_tint.g, rain_tint.b))
	_splash_look.set_shader_parameter(&"tint", Vector3(rain_tint.r, rain_tint.g, rain_tint.b))
	_snow_look.set_shader_parameter(&"tint", Vector3(snow_tint.r, snow_tint.g, snow_tint.b))
	_fog_look.set_shader_parameter(&"color", haze.lerp(Color.WHITE, 0.55))


## Rain catches the lightning too.
func brighten(amount: float) -> void:
	_rain_look.set_shader_parameter(&"flash", amount)


func follow(place: Vector3) -> void:
	_fog.global_position = place + Vector3.UP * 10.0
	_fog_look.set_shader_parameter(&"ground", place.y)


## Throws a bolt down somewhere far off, usually where the camera is looking.
func strike() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var ahead := -camera.global_basis.z
	var turn := _random.randf_range(-0.45, 0.45)
	if _random.randf() < 0.25:
		turn = _random.randf_range(-PI, PI)
	flash_direction = Vector3(ahead.x, 0.0, ahead.z).normalized().rotated(Vector3.UP, turn)
	var away := _random.randf_range(550.0, 1100.0)
	var foot := camera.global_position + flash_direction * away
	foot.y -= 75.0
	_bolt.mesh = _bolt_mesh(foot + Vector3.UP * away * 1.05, foot, flash_direction.cross(Vector3.UP), away * 0.0085)
	_since_strike = 0.0
	_until_strike = _random.randf_range(strike_gap.x, strike_gap.y)
	struck.emit(flash_direction, away)


func _process(delta: float) -> void:
	_clock += delta
	_rain_travelled = (_rain_travelled + _rain_velocity() * delta).posmodv(Vector3(30.0, 18.0, 30.0))
	_snow_travelled += (Vector3.DOWN * snow_speed + WIND * _wind * 1.3) * delta
	_fog_drift -= Vector2(WIND.x, WIND.z) * delta * 0.004 * (0.5 + _wind)
	_rain_look.set_shader_parameter(&"travelled", _rain_travelled)
	_snow_look.set_shader_parameter(&"travelled", _snow_travelled)
	_fog_look.set_shader_parameter(&"drift", _fog_drift)
	_splash_look.set_shader_parameter(&"now", _clock)
	_until_roofs -= delta
	if _until_roofs <= 0.0 and (_rain.visible or _snow.visible):
		_until_roofs = 0.25
		_find_roofs()

	if _lightning > 0.5:
		_until_strike -= delta
		if _until_strike <= 0.0:
			strike()
	_since_strike += delta
	# One leading flash and one softer echo: dramatic, but never a rapid strobe.
	flash = exp(-_since_strike * 7.0)
	if _since_strike > 0.42:
		flash += 0.55 * exp(-(_since_strike - 0.42) * 4.0)
	if _since_strike > 2.5:
		flash = 0.0
	_bolt.visible = flash > 0.02
	_bolt_look.set_shader_parameter(&"brightness", minf(flash * 1.3, 1.0))


## Finds where a few raindrops land, so splashes sit on stones and ground alike.
func _physics_process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if _rain_amount < 0.05 or camera == null:
		return
	var space := get_world_3d().direct_space_state
	var ahead := -camera.global_basis.z
	var middle := camera.global_position + Vector3(ahead.x, 0.0, ahead.z).normalized() * 7.0
	for drop in ceili(18.0 * minf(_rain_amount, 1.0) * _detail):
		var spread := Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * 11.0
		var top := middle + Vector3(spread.x, 9.0, spread.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 30.0))
		if hit.is_empty():
			continue
		var place: Vector3 = hit["position"]
		if _is_indoors(place):
			continue
		_splashes.multimesh.set_instance_transform(_next_splash, Transform3D(Basis(), place + Vector3.UP * 0.02))
		_splashes.multimesh.set_instance_custom_data(_next_splash, Color(_clock + _random.randf() * 0.05, _random.randf(), 0.0, 0.0))
		_next_splash = (_next_splash + 1) % SPLASHES


## Keeps rain and snow out of the buildings around the camera.
func _find_roofs() -> void:
	_roofs.clear()
	var camera := get_viewport().get_camera_3d()
	var buildings := get_tree().get_first_node_in_group(&"roofs") as MapBuildings
	if camera != null and buildings != null:
		for space in buildings.nearest_dry(camera.global_position, MOST_ROOFS):
			_roofs.append(Projection(space.affine_inverse()))
	for look: ShaderMaterial in [_rain_look, _snow_look]:
		look.set_shader_parameter(&"roof_count", _roofs.size())
		if not _roofs.is_empty():
			look.set_shader_parameter(&"roofs", _roofs)


func _is_indoors(place: Vector3) -> bool:
	for roof in _roofs:
		var within := (roof * Vector4(place.x, place.y, place.z, 1.0)).abs()
		if maxf(within.x, maxf(within.y, within.z)) < 0.499:
			return true
	return false


func _rain_velocity() -> Vector3:
	return Vector3.DOWN * rain_speed + WIND * _wind * 2.4


func _falling_look(kind: int, box: Vector3, piece: Vector2) -> ShaderMaterial:
	return PaintKit.bare_material(FALLING, {&"kind": kind, &"box": box, &"piece": piece, &"noise": PaintKit.NOISE})


## A jagged main bolt with a few thinner branches, as flat ribbons facing the camera.
func _bolt_mesh(top: Vector3, foot: Vector3, across: Vector3, width: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := _jagged(top, foot, across, 26, 0.05)
	_ribbon(tool, path, across, width, 1.0)
	for branch in 5:
		var from := path[_random.randi_range(4, 18)]
		var reach := (foot - top) * _random.randf_range(0.12, 0.3)
		reach += across * reach.length() * _random.randf_range(0.5, 1.0) * (1.0 if branch % 2 == 0 else -1.0)
		_ribbon(tool, _jagged(from, from + reach, across, 9, 0.08), across, width * 0.45, 0.55)
	return tool.commit()


func _jagged(from: Vector3, to: Vector3, across: Vector3, steps: int, wander: float) -> PackedVector3Array:
	var path := PackedVector3Array()
	var length := from.distance_to(to)
	var lean := 0.0
	for step in steps + 1:
		var share := step / float(steps)
		lean = lean * 0.75 + _random.randf_range(-1.0, 1.0) * length * wander
		path.append(from.lerp(to, share) + across * lean * minf(share * 4.0, 1.0))
	return path


func _ribbon(tool: SurfaceTool, path: PackedVector3Array, across: Vector3, width: float, bright: float) -> void:
	for step in path.size() - 1:
		var wide_a := across * width * (1.0 - 0.5 * step / path.size())
		var wide_b := across * width * (1.0 - 0.5 * (step + 1) / path.size())
		tool.set_color(Color(bright, bright, bright))
		for point: Array in [
				[path[step] - wide_a, 0.0], [path[step] + wide_a, 1.0], [path[step + 1] + wide_b, 1.0],
				[path[step] - wide_a, 0.0], [path[step + 1] + wide_b, 1.0], [path[step + 1] - wide_b, 0.0]]:
			tool.set_uv(Vector2(point[1], 0.5))
			tool.add_vertex(point[0])
