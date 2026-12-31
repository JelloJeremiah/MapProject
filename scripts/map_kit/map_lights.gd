class_name MapLights
extends Node3D
## Every torch, campfire, lantern, crystal and shaft of light on a map.
## Maps place them with `GameMap.add_light`. Only the few nearest the camera cast shadows,
## because each shadow is costly; the shadows fade in and out so nobody sees the change.

## HANGING is a lamp on a ceiling, `height` metres above `place`. Buildings add them with `add_lamp`.
enum Kind { TORCH, CAMPFIRE, LANTERN, CRYSTAL, SHAFT, HANGING }

const FLAME: Shader = preload("res://shaders/flame.gdshader")
const EMBERS: Shader = preload("res://shaders/embers.gdshader")
const HALO: Shader = preload("res://shaders/halo.gdshader")
const BEAM: Shader = preload("res://shaders/light_shaft.gdshader")
const FIRELIGHT := Color(1.0, 0.56, 0.22)
const LAMPLIGHT := Color(1.0, 0.72, 0.38)
const DAYLIGHT := Color(0.78, 0.88, 1.0)
## Lights fade out beyond this many metres.
const SIGHT: float = 70.0


## One placed light and how it behaves.
class Lit:
	var light: Light3D
	var energy: float
	var flicker: float
	var luck: float
	var may_shade: bool = true
	var shade: float = 0.0 # How visible its shadows are.


## A soft shine around something that glows, with or without a real light.
class Halo:
	var node: Node3D
	var color: Color
	var size: float


var lit: Array[Lit] = []
var halos: Array[Halo] = []

var _map: GameMap
var _random := RandomNumberGenerator.new()
var _shadow_count: int = 4
var _nearest: Array[Lit] = []
var _until_sort: float = 0.0
var _clock: float = 0.0


func build(map: GameMap) -> void:
	_map = map
	_random.seed = map.map_seed + 80
	add_to_group(&"map_lights")


## How many lights may cast shadows at once. Used by the graphics quality setting.
func set_shadow_count(count: int) -> void:
	_shadow_count = count
	_until_sort = 0.0


## Builds a light standing at `place`, turned by `turn` radians. `color` replaces a crystal's or
## shaft's own color. A shaft ends at `place` and comes from `height` metres above it.
func add(kind: Kind, place: Vector3, turn: float, color: Color, height: float) -> Node3D:
	var holder := StaticBody3D.new()
	holder.name = "%s%d" % [(Kind.keys()[kind] as String).capitalize(), lit.size()]
	holder.position = place
	holder.rotation.y = turn
	add_child(holder)
	match kind:
		Kind.TORCH:
			_build_torch(holder)
			_map.add_sound("fire_small", place + Vector3.UP * 1.6, 0.6, 9.0)
		Kind.CAMPFIRE:
			_build_campfire(holder)
			_map.add_sound("fire", place + Vector3.UP * 0.3, 0.9, 18.0)
		Kind.LANTERN:
			_build_lantern(holder)
		Kind.CRYSTAL:
			_build_crystal(holder, color)
		Kind.SHAFT:
			_build_shaft(holder, color, height)
		Kind.HANGING:
			_build_hanging(holder, height)
	# Metal, stones and logs this close to the flame would throw huge shadows over the ground.
	for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if part.name != &"Post":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder


func _process(delta: float) -> void:
	_clock += delta
	_until_sort -= delta
	if _until_sort <= 0.0:
		_until_sort = 0.4
		_choose_shadows()
	for one in lit:
		# Several slow waves that never line up look like fire. Only the brightness changes:
		# a light that moved would need its shadows drawn again every frame.
		var t := _clock + one.luck * 50.0
		var wave := sin(t * 7.3) * 0.4 + sin(t * 11.9 + 1.3) * 0.3 + sin(t * 3.1 + 0.7) * 0.5
		one.light.light_energy = one.energy * (1.0 + wave * one.flicker)
		var goal := 1.0 if one in _nearest else 0.0
		if one.shade != goal:
			one.shade = move_toward(one.shade, goal, delta * 1.5)
			one.light.shadow_enabled = one.shade > 0.0
			one.light.shadow_opacity = one.shade


func _choose_shadows() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var able: Array[Lit] = lit.filter(func(one: Lit) -> bool:
		return one.may_shade and one.light.global_position.distance_to(eye) < 40.0)
	able.sort_custom(func(a: Lit, b: Lit) -> bool:
		# Those already casting shadows keep them until another is clearly nearer.
		return (a.light.global_position.distance_to(eye) - a.shade * 2.0
				< b.light.global_position.distance_to(eye) - b.shade * 2.0))
	_nearest.assign(able.slice(0, _shadow_count))


func _build_torch(holder: StaticBody3D) -> void:
	var wood := PaintKit.paint(Timber.kind(_map.colors.trunk_color, Timber.number_at(holder.position.round() * 0.13)), PaintKit.Surface.WOOD, PaintKit.Grain.Y)
	var iron := PaintKit.metal(Color(0.2, 0.19, 0.22), 0.3, PaintKit.Grain.Y)
	var lean := Basis(Vector3.BACK, _random.randf_range(-0.05, 0.05))
	PaintKit.add_mesh(holder, Timber.pole(0.045, 0.065, 2.1, 7), wood, Transform3D(lean, Vector3.UP * 0.85)).name = "Post"
	PaintKit.add_mesh(holder, _cone(0.14, 0.07, 0.24, 8), iron, Transform3D(lean, lean * Vector3.UP * 1.95))
	_add_post_shape(holder, 0.12, 2.0)
	var top := lean * Vector3.UP * 2.0
	_add_flame(holder, top, Vector2(0.62, 0.95))
	_add_embers(holder, top + Vector3.UP * 0.3, 12, FIRELIGHT, 2.0, 0.1)
	_add_glow(holder, top + Vector3.UP * 0.35, FIRELIGHT, 1.7, 0.2)
	_add_omni(holder, top + Vector3.UP * 0.45, FIRELIGHT, 3.2, 13.0, 0.13)


func _build_campfire(holder: StaticBody3D) -> void:
	var stone := PaintKit.paint(_map.colors.stone_color.darkened(0.25), PaintKit.Surface.ROCK)
	var wood := PaintKit.paint(_map.colors.trunk_color.darkened(0.35), PaintKit.Surface.BARK)
	PaintKit.add_mesh(holder, _cone(0.75, 0.95, 0.06, 14), PaintKit.paint(Color(0.17, 0.15, 0.15)), Transform3D(Basis(), Vector3.UP * 0.02))
	for index in 9:
		var angle := index * TAU / 9.0 + _random.randf_range(-0.1, 0.1)
		var turn := Basis.from_euler(Vector3(_random.randf(), _random.randf() * TAU, _random.randf()) * 0.5)
		var place := Vector3(cos(angle) * 0.72, 0.08, sin(angle) * 0.72)
		PaintKit.add_block(holder, Vector3(0.34, 0.26, 0.28) * _random.randf_range(0.8, 1.2), Transform3D(turn, place), stone, _random, false)
	for index in 5:
		var turn := Basis(Vector3.UP, index * TAU / 5.0) * Basis(Vector3.BACK, 0.72)
		PaintKit.add_mesh(holder, _cone(0.05, 0.075, 0.95, 7), wood, Transform3D(turn, turn * Vector3(0.0, -0.08, 0.0) + Vector3.UP * 0.3))
	_add_post_shape(holder, 0.7, 0.35)
	for flame: Vector3 in [Vector3(0.0, 0.12, 0.0), Vector3(0.2, 0.08, 0.1), Vector3(-0.17, 0.08, -0.12)]:
		_add_flame(holder, flame, Vector2(0.95, 1.25) * (1.0 if flame.x == 0.0 else 0.62))
	_add_embers(holder, Vector3.UP * 0.5, 26, FIRELIGHT, 3.4, 0.28)
	_add_glow(holder, Vector3.UP * 0.6, FIRELIGHT, 2.8, 0.2)
	_add_omni(holder, Vector3.UP * 1.0, FIRELIGHT, 4.6, 17.0, 0.15)


func _build_lantern(holder: StaticBody3D) -> void:
	var wood := PaintKit.paint(Timber.kind(_map.colors.trunk_color, Timber.number_at(holder.position.round() * 0.13)), PaintKit.Surface.WOOD, PaintKit.Grain.Y)
	var iron := PaintKit.metal(Color(0.2, 0.19, 0.22), 0.3, PaintKit.Grain.Y)
	PaintKit.add_mesh(holder, Timber.pole(0.05, 0.075, 2.5, 7), wood, Transform3D(Basis(), Vector3.UP * 1.1)).name = "Post"
	PaintKit.add_mesh(holder, Timber.pole(0.035, 0.045, 0.62, 6), wood, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.24, 2.25, 0.0)))
	_add_post_shape(holder, 0.12, 2.4)
	var middle := Vector3(0.46, 1.88, 0.0)
	var glass := BoxMesh.new()
	glass.size = Vector3(0.17, 0.24, 0.17)
	var glow := PaintKit.glowing(LAMPLIGHT, 2.6)
	glow.set_shader_parameter(&"glow_up_close", 0.55)
	PaintKit.add_mesh(holder, glass, glow, Transform3D(Basis(), middle)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	PaintKit.add_mesh(holder, _cone(0.03, 0.17, 0.13, 4), iron, Transform3D(Basis(Vector3.UP, PI * 0.25), middle + Vector3.UP * 0.18))
	PaintKit.add_mesh(holder, _cone(0.14, 0.14, 0.04, 4), iron, Transform3D(Basis(Vector3.UP, PI * 0.25), middle - Vector3.UP * 0.14))
	PaintKit.add_mesh(holder, _cone(0.012, 0.012, 0.16, 5), iron, Transform3D(Basis(), middle + Vector3.UP * 0.31))
	_add_glow(holder, middle, LAMPLIGHT, 1.2, 0.26)
	_add_omni(holder, middle - Vector3.UP * 0.05, LAMPLIGHT, 2.4, 11.0, 0.025)


## A lantern on a chain, high enough to walk under.
func _build_hanging(holder: StaticBody3D, height: float) -> void:
	var iron := PaintKit.metal(Color(0.2, 0.19, 0.22), 0.3, PaintKit.Grain.Y)
	var middle := Vector3.UP * maxf(height - 0.5, 2.05)
	var glass := BoxMesh.new()
	glass.size = Vector3(0.17, 0.22, 0.17)
	var glow := PaintKit.glowing(LAMPLIGHT, 2.4)
	glow.set_shader_parameter(&"glow_up_close", 0.5)
	PaintKit.add_mesh(holder, glass, glow, Transform3D(Basis(), middle))
	PaintKit.add_mesh(holder, _cone(0.03, 0.17, 0.12, 4), iron, Transform3D(Basis(Vector3.UP, PI * 0.25), middle + Vector3.UP * 0.16))
	PaintKit.add_mesh(holder, _cone(0.14, 0.14, 0.03, 4), iron, Transform3D(Basis(Vector3.UP, PI * 0.25), middle - Vector3.UP * 0.12))
	var chain := maxf(height - middle.y - 0.2, 0.05)
	PaintKit.add_mesh(holder, _cone(0.012, 0.012, chain, 5), iron, Transform3D(Basis(), middle + Vector3.UP * (0.2 + chain * 0.5)))
	_add_glow(holder, middle, LAMPLIGHT, 0.9, 0.2)
	_add_omni(holder, middle - Vector3.UP * 0.2, LAMPLIGHT, 1.9, 8.0, 0.025)


func _build_crystal(holder: StaticBody3D, color: Color) -> void:
	var look := PaintKit.glowing(color.lerp(Color.WHITE, 0.1), 2.4)
	look.set_shader_parameter(&"glow_up_close", 0.3)
	for index in 6:
		var size := 1.0 if index == 0 else _random.randf_range(0.35, 0.7)
		var lean := Vector2.from_angle(index * TAU / 5.0) * (0.0 if index == 0 else 0.55)
		var turn := Basis.from_euler(Vector3(lean.x, _random.randf() * TAU, lean.y))
		var foot := Vector3(lean.y, 0.0, -lean.x) * -0.35
		PaintKit.add_mesh(holder, _shard(0.17 * size, 1.25 * size), look, Transform3D(turn, foot - Vector3.UP * 0.1)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_post_shape(holder, 0.35, 0.9)
	_add_embers(holder, Vector3.UP * 0.4, 10, color, 1.6, 0.3)
	_add_glow(holder, Vector3.UP * 0.6, color, 1.9, 0.22)
	_add_omni(holder, Vector3.UP * 1.3, color, 2.2, 11.0, 0.03)


func _build_shaft(holder: StaticBody3D, color: Color, height: float) -> void:
	var lean := Vector3(0.22, 1.0, 0.1)
	var opening := lean * height
	PaintKit.add_mesh(holder, QuadMesh.new(), PaintKit.bare_material(BEAM, {
		&"noise": PaintKit.NOISE, &"color": color, &"lean": lean, &"reach": opening.length(), &"width": 3.4,
	})).custom_aabb = AABB(Vector3(-4.0, 0.0, -4.0), Vector3(8.0 + opening.x, height, 8.0 + opening.z))
	# The bright hole the light comes through.
	var rim := PackedVector3Array()
	for index in 9:
		var out := Vector2.from_angle(index * TAU / 9.0) * _random.randf_range(0.9, 1.6)
		rim.append(Vector3(out.x, 0.0, out.y))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in 9:
		for point: Vector3 in [Vector3.ZERO, rim[index], rim[(index + 1) % 9]]:
			tool.set_normal(Vector3.DOWN)
			tool.add_vertex(point)
	var hole := PaintKit.add_mesh(holder, tool.commit(), PaintKit.glowing(color, 2.5), Transform3D(Basis(), opening - Vector3.UP * 0.25))
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spot := SpotLight3D.new()
	spot.spot_range = height * 1.6
	spot.spot_angle = clampf(rad_to_deg(atan(3.4 / height)), 10.0, 40.0)
	spot.spot_angle_attenuation = 0.6
	spot.spot_attenuation = 0.4
	holder.add_child(spot)
	spot.position = opening - Vector3.UP * 0.6
	spot.basis = Basis.looking_at(-lean, Vector3.RIGHT)
	_keep(spot, color, 7.0, 0.0)
	_add_embers(holder, Vector3.UP * 0.5, 14, color, 3.0, 0.8, 1.2)
	# The bright patch on the floor lights its surroundings too.
	var bounce := _add_omni(holder, Vector3.UP * 1.4, color, 0.9, 9.0, 0.0)
	bounce.may_shade = false


## The small light of a lamp that something else has modeled. It never casts shadows.
func add_lamp(holder: Node3D, place: Vector3, color: Color) -> void:
	_add_omni(holder, place, color, 0.9, 5.0, 0.03).may_shade = false


func _add_omni(holder: Node3D, place: Vector3, color: Color, energy: float, reach: float, flicker: float) -> Lit:
	var light := OmniLight3D.new()
	light.omni_range = reach
	light.omni_attenuation = 1.1
	# A lamp hangs above the ground, so the ground never shades its light, yet drawing it again for each lamp costs a lot.
	light.shadow_caster_mask = 0xffffffff & ~WaterMirror.UNREFLECTED
	light.position = place
	holder.add_child(light)
	return _keep(light, color, energy, flicker)


func _keep(light: Light3D, color: Color, energy: float, flicker: float) -> Lit:
	light.light_color = color
	light.light_energy = energy
	light.light_volumetric_fog_energy = 1.0
	light.shadow_blur = 1.6
	light.shadow_bias = 0.06
	light.distance_fade_enabled = true
	light.distance_fade_begin = SIGHT - 20.0
	light.distance_fade_length = 20.0
	var one := Lit.new()
	one.light = light
	one.energy = energy
	one.flicker = flicker
	one.luck = _random.randf()
	lit.append(one)
	return one


func _add_flame(holder: Node3D, place: Vector3, size: Vector2) -> void:
	var look := PaintKit.bare_material(FLAME, {&"noise": PaintKit.NOISE, &"size": size, &"luck": _random.randf()})
	var flame := PaintKit.add_mesh(holder, QuadMesh.new(), look, Transform3D(Basis(), place))
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.extra_cull_margin = 1.5


func _add_embers(holder: Node3D, place: Vector3, count: int, color: Color, rise: float, spread: float, energy: float = 5.0) -> void:
	var look := PaintKit.bare_material(EMBERS, {&"color": color, &"rise": rise, &"spread": spread, &"energy": energy})
	var swarm := WeatherEffects.make_swarm(holder, QuadMesh.new(), count, look)
	swarm.position = place
	swarm.layers = WaterMirror.UNREFLECTED
	swarm.custom_aabb = AABB(Vector3(-2.0, 0.0, -2.0), Vector3(4.0, rise * 1.6, 4.0))
	swarm.visibility_range_end = 45.0


func _add_glow(holder: Node3D, place: Vector3, color: Color, size: float, strength: float) -> void:
	var look := PaintKit.bare_material(HALO, {&"color": color, &"size": size, &"strength": strength})
	var halo := PaintKit.add_mesh(holder, QuadMesh.new(), look, Transform3D(Basis(), place))
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.extra_cull_margin = 6.0
	var one := Halo.new()
	one.node = halo
	one.color = color
	one.size = size
	halos.append(one)


func _add_post_shape(holder: StaticBody3D, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	PaintKit.add_shape(holder, shape, Transform3D(Basis(), Vector3.UP * height * 0.5))


func _cone(top: float, bottom: float, height: float, sides: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh


## A five-sided crystal that stands on its foot and ends in a point.
func _shard(radius: float, height: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for side in 5:
		var a := Vector3(cos(side * TAU / 5.0), 0.0, sin(side * TAU / 5.0)) * radius
		var b := Vector3(cos((side + 1) * TAU / 5.0), 0.0, sin((side + 1) * TAU / 5.0)) * radius
		var up := Vector3.UP * height
		for point: Vector3 in [a * 0.8, b + up * 0.7, b * 0.8, a * 0.8, a + up * 0.7, b + up * 0.7, a + up * 0.7, up, b + up * 0.7]:
			tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()
