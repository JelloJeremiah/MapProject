class_name UndercityMap
extends GameMap
## A settlement thrown together from scrap in the shadow of a city built on a giant steel plate.
## Homes of sheet metal, planks, containers and tarps, lit by bulbs, oil lamps and barrel fires.
## Behind the great gear gate, the reactor that feeds the city glows through the smog.

const SCRAP: Shader = preload("res://maps/undercity/scrap.gdshader")
const PUDDLE: Shader = preload("res://maps/undercity/puddle.gdshader")
const METAL_MAP: Texture2D = preload("res://maps/undercity/textures/metal_roughness.png")
const WOOD_MAP: Texture2D = preload("res://maps/undercity/textures/wood_roughness.png")
const CLOTH_MAP: Texture2D = preload("res://maps/undercity/textures/cloth_roughness.png")
const PLATE_HEIGHT: float = 64.0
const GATE_Z: float = -42.5
const REACTOR := Vector3(0.0, 0.0, -135.0)

const RUST: Array[Color] = [
	Color("7d5140"), Color("6a4a3c"), Color("8a6a50"), Color("5a5250"), Color("596064"),
	Color("56696a"), Color("8a877c"), Color("85754f"), Color("62504e")]
const BOARDS: Array[Color] = [Color("9a7850"), Color("85583c"), Color("a08d72"), Color("705844")]
const CLOTHS: Array[Color] = [Color("5f6a58"), Color("4f6070"), Color("7d5446"), Color("8c7c5c"), Color("6e6a66")]
const STEEL := Color("4a4f56")
const DARK := Color("2b2b30")
const BRASS := Color("a5824c")
const PIPE_COLORS: Array[Color] = [Color("7a5a48"), Color("a5824c"), Color("5a6464"), Color("4a4d54")]
const MAKO := Color("5fe0a0")
const LAMP := Color("ffb45c")
const RED := Color("d8452f")

## Loose scrap lying about. Lower it for slow computers.
@export_range(0.0, 2.0, 0.1) var litter: float = 1.0
## Drifting ash, sparks and drips.
@export_range(0.0, 2.0, 0.1) var particles: float = 1.0

var _scrap := ScrapBuilder.new()
var _random := RandomNumberGenerator.new()
var _turning: Array[Node3D] = [] # Gears. Each keeps its speed as "speed".
var _sparks: Array[GPUParticles3D] = []
var _stains: Array[Vector3] = [] # Oil: x, z and width.
var _until_spark: float = 2.0
var _probes: Array[ReflectionProbe] = []
var _seen_light: Color


func _make_land() -> MapLand:
	return UndercityLand.new(map_seed)


func _build_landmarks() -> void:
	_random.seed = map_seed
	_add_looks(_scrap)
	_model_props()
	_build_street()
	var before := _random.state # So changes to the buildings never rearrange the rest.
	UndercityBuildings.new().build(self, _scrap)
	UndercityHouses.new().build(self, _scrap)
	_random.state = before
	_build_plaza()
	_build_gate()
	_build_south_end()
	_scatter_scrap()
	_build_reactor()
	_build_plate()
	_build_far_slums()
	_scrap.finish(self)
	_build_air()
	_build_reflections()


func _process(delta: float) -> void:
	for wheel in _turning:
		wheel.rotate_object_local(Vector3.BACK, delta * float(wheel.get_meta(&"speed")))
	_until_spark -= delta
	if _until_spark <= 0.0 and not _sparks.is_empty():
		_until_spark = randf_range(1.5, 6.0)
		var spark: GPUParticles3D = _sparks.pick_random()
		spark.restart()
		SoundKit.play("things/spark", spark.global_position, -8.0, 1.0, 1.0, 3.0)
	# Reflections are drawn once, and again only when the mood has changed the light.
	var light := get_world_3d().environment.ambient_light_color if get_world_3d().environment != null else Color.BLACK
	if not light.is_equal_approx(_seen_light) and _until_spark < 1.0:
		_seen_light = light
		for probe in _probes:
			probe.position.y += 0.002 # Moving a probe is what makes it draw again.


func _add_looks(builder: ScrapBuilder, moves: bool = false) -> void:
	builder.add_look("paint", PaintKit.material(SCRAP, {
		&"moves": moves, &"metal_map": METAL_MAP, &"wood_map": WOOD_MAP, &"cloth_map": CLOTH_MAP, &"surfaces": PaintKit.SURFACES, &"fabrics": PaintKit.FABRICS}))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.07, 0.085, 0.09)
	glass.roughness = 0.14
	glass.metallic = 0.35
	builder.add_look("glass", glass)
	builder.add_look("window", _glow(Color("d98a45"), 0.75, 0.8))
	builder.add_look("bulb", _glow(LAMP, 2.4, 0.6))
	builder.add_look("mako", _glow(MAKO, 1.2, 0.6))
	builder.add_look("red", _glow(RED, 1.6, 0.6))


func _glow(color: Color, energy: float, up_close: float) -> ShaderMaterial:
	var look := PaintKit.glowing(color, energy)
	look.set_shader_parameter(&"glow_up_close", up_close)
	return look


# --- Things that repeat: modeled once, drawn many times ---

func _model_props() -> void:
	var tool := ScrapBuilder.new()
	tool.whole = true
	var up := Vector3.UP
	# A dented drum with rolled hoops.
	tool.pipe(Vector3.ZERO, up * 0.88, 0.29, Color.WHITE, 14)
	for hoop: float in [0.0, 0.28, 0.57, 0.84]:
		tool.pipe(up * hoop, up * (hoop + 0.04), 0.31, Color(0.8, 0.8, 0.8), 14)
	tool.pipe(Vector3(0.12, 0.88, 0.1), Vector3(0.12, 0.92, 0.1), 0.05, Color(0.5, 0.5, 0.5), 6)
	_scrap.make_prop("drum", tool.take_mesh(), 90.0)
	# A crate of slats.
	tool.stuff = ScrapBuilder.WOOD
	tool.box(Transform3D(Basis(), up * 0.35), Vector3(0.66, 0.66, 0.66), Color(0.45, 0.45, 0.45))
	for slat in 4:
		var y := 0.09 + slat * 0.175
		tool.box(Transform3D(Basis(), up * y), Vector3(0.72, 0.13, 0.72), Color.WHITE.darkened(slat % 3 * 0.1))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		tool.box(Transform3D(Basis(), Vector3(corner.x * 0.34, 0.35, corner.y * 0.34)), Vector3(0.09, 0.72, 0.09), Color(0.85, 0.85, 0.85))
	_scrap.make_prop("crate", tool.take_mesh(), 90.0)
	# A tire: an outer band, two sloping sides and a dark middle.
	tool.stuff = ScrapBuilder.CLOTH
	tool.pipe(up * 0.04, up * 0.18, 0.36, Color.WHITE, 14)
	tool.pipe(up * 0.18, up * 0.215, 0.36, Color.WHITE, 14, "paint", 0.29)
	tool.pipe(up * 0.04, up * 0.0, 0.36, Color.WHITE, 14, "paint", 0.29)
	tool.pipe(up * -0.003, up * 0.219, 0.2, Color(0.25, 0.25, 0.25), 12)
	_scrap.make_prop("tire", tool.take_mesh(), 90.0)
	# A bent offcut, a stub of pipe, a brick, a board and a bolt head.
	tool.stuff = ScrapBuilder.METAL
	tool.box(Transform3D(Basis(Vector3.BACK, 0.25), Vector3(-0.2, 0.05, 0.0)), Vector3(0.45, 0.02, 0.5), Color.WHITE)
	tool.box(Transform3D(Basis(Vector3.BACK, -0.35), Vector3(0.19, 0.03, 0.04)), Vector3(0.42, 0.02, 0.42), Color(0.85, 0.85, 0.85))
	_scrap.make_prop("offcut", tool.take_mesh(), 45.0)
	tool.pipe(Vector3(-0.4, 0.06, 0.0), Vector3(0.35, 0.06, 0.0), 0.06, Color.WHITE, 8)
	tool.pipe(Vector3(0.35, 0.06, 0.0), Vector3(0.43, 0.06, 0.0), 0.085, Color(0.8, 0.8, 0.8), 8)
	_scrap.make_prop("stub", tool.take_mesh(), 45.0)
	tool.stuff = ScrapBuilder.DULL
	tool.box(Transform3D(Basis(), up * 0.045), Vector3(0.23, 0.1, 0.12), Color.WHITE)
	_scrap.make_prop("brick", tool.take_mesh(), 36.0)
	tool.stuff = ScrapBuilder.WOOD
	tool.box(Transform3D(Basis(), up * 0.03), Vector3(1.3, 0.035, 0.16), Color.WHITE)
	_scrap.make_prop("board", tool.take_mesh(), 45.0)
	tool.stuff = Vector2(1.0, 0.55)
	tool.pipe(Vector3.ZERO, Vector3(0.0, 0.0, 0.025), 0.035, Color.WHITE, 6, "paint", 0.022)
	_scrap.make_prop("bolt", tool.take_mesh(), 24.0)


# --- The street ---

func _build_street() -> void:
	var land := terrain as UndercityLand
	for side: float in [-1.0, 1.0]:
		var z := 39.0
		while z > -37.0:
			var wide := _random.randf_range(3.6, 6.4)
			var middle := z - wide * 0.5
			if absf(middle - UndercityLand.PLAZA.y) > 13.0 and not land.in_plot(Vector2(land.street(middle) + side * 6.5, middle), wide * 0.5 + 0.5):
				var deep := _random.randf_range(3.2, 4.8)
				# Nobody measured where the street should run.
				var back := _random.randf_range(4.0, 5.3)
				_home(land.street(middle) + side * (back + deep * 0.5), middle, side, wide, deep, 1 if _random.randf() < 0.55 else 2)
			z -= wide + _random.randf_range(0.3, 1.9)
		z = 40.0
		while z > -39.0:
			var wide := _random.randf_range(4.0, 7.0)
			_home(side * _random.randf_range(20.6, 21.8), z - wide * 0.5, side, wide, 4.8, _random.randi_range(1, 3))
			z -= wide + _random.randf_range(0.2, 1.4)
	# Boards, mats and plates thrown over the mud wherever somebody got stuck.
	for piece in 58:
		var z := _random.randf_range(-39.0, 41.0)
		var place := terrain.ground(Vector2(land.street(z) + _random.randf_range(-2.8, 2.8), z))
		if land.in_plot(Vector2(place.x, place.z), 1.2):
			continue
		if _random.randf() < 0.5:
			_scrap.planks(Transform3D(Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5), place + Vector3.UP * 0.02), _random.randf_range(0.6, 1.5), _random.randf_range(1.2, 2.2), _pick(BOARDS).darkened(0.25), _random)
		else:
			_scrap.box(Transform3D(Basis(Vector3.UP, _random.randf() * TAU), place + Vector3.UP * 0.01), Vector3(_random.randf_range(0.8, 1.7), 0.05, _random.randf_range(0.8, 1.9)), _pick(RUST).darkened(0.35))
	# Lines slung across: power, bulbs, and washing.
	var z := 37.0
	while z > -37.0:
		var x := land.street(z)
		var half := 12.0 if absf(z - UndercityLand.PLAZA.y) < 12.0 else 4.9
		var from := Vector3(x - half, _random.randf_range(3.4, 5.2), z)
		var to := Vector3(x + half, _random.randf_range(3.4, 5.2), z + _random.randf_range(-3.0, 3.0))
		var sag := _random.randf_range(0.3, 0.8)
		_scrap.cable(from, to, sag, DARK, 0.016)
		var use := _random.randf()
		if use < 0.36:
			for bulb in range(1, 6):
				if _random.randf() < 0.25:
					continue # Burnt out long ago.
				var place := _along(from, to, sag, bulb / 6.0) - Vector3.UP * 0.1
				_scrap.pipe(place + Vector3.UP * 0.1, place + Vector3.UP * 0.03, 0.03, DARK, 6)
				_scrap.pipe(place + Vector3.UP * 0.03, place - Vector3.UP * 0.07, 0.045, Color.WHITE, 7, "bulb", 0.03)
			_lamp_light(_along(from, to, sag, 0.5) - Vector3.UP * 0.3, 1.5, 8.0)
		elif use < 0.68:
			for piece in _random.randi_range(3, 6):
				var share := 0.12 + piece * 0.13
				var one := _along(from, to, sag, share)
				var two := _along(from, to, sag, share + 0.09)
				var drop := Vector3.DOWN * _random.randf_range(0.5, 1.0) + Vector3(0.0, 0.0, _random.randf_range(-0.12, 0.12))
				_scrap.cloth([one, two, two + drop, one + drop * _random.randf_range(0.8, 1.0)], 0.02, _pick(CLOTHS).lightened(_random.randf() * 0.2))
		z -= _random.randf_range(2.6, 4.6)
	_painted_sign("PARTS", Vector2(land.street(9.0) + 3.0, 9.0), -0.3)
	for lamp: Vector2 in [Vector2(-3.3, 36.0), Vector2(3.9, 24.0), Vector2(-3.2, 11.0), Vector2(-3.2, -24.0), Vector2(-3.2, -35.0)]:
		add_light(MapLights.Kind.LANTERN, Vector2(land.street(lamp.y) + lamp.x, lamp.y), 0.0 if lamp.x < 0.0 else 180.0)
	for lamp: Vector2 in [Vector2(-14.6, 30.0), Vector2(14.6, 26.0), Vector2(14.2, 9.0), Vector2(-14.6, -23.0)]:
		add_light(MapLights.Kind.LANTERN, lamp, 0.0 if lamp.x < 0.0 else 180.0)
	for fire: Vector2 in [Vector2(2.4, 31.5), Vector2(-15.0, 10.0), Vector2(0.4, -20.5), Vector2(17.2, -29.0)]:
		_barrel_fire(Vector2(fire.x + (land.street(fire.y) if absf(fire.x) < 6.0 else 0.0), fire.y))
	for crossing: float in [10.5, -20.0]:
		_pipe_bridge(crossing)
	for vent: Vector2 in [Vector2(3.2, 25.5), Vector2(-3.0, -23.0)]:
		_steam(terrain.ground(Vector2(land.street(vent.y) + vent.x, vent.y)), 0.42)
	for heap in 40:
		var where := _random.randf_range(-38.0, 40.0)
		if absf(where - UndercityLand.PLAZA.y) > 13.0:
			_clutter(Vector2(land.street(where) + (3.6 if _random.randf() < 0.5 else -3.6), where))
	for heap in 46:
		_clutter(Vector2(_random.randf_range(12.0, 17.0) * (1.0 if _random.randf() < 0.5 else -1.0), _random.randf_range(-36.0, 38.0)))


func _pick(colors_from: Array[Color]) -> Color:
	return colors_from[_random.randi() % colors_from.size()]


func _along(from: Vector3, to: Vector3, sag: float, share: float) -> Vector3:
	return from.lerp(to, share) - Vector3.UP * sag * 4.0 * share * (1.0 - share)


## Fat pipes from house to house, with brass collars, a valve wheel and a leak.
func _pipe_bridge(z: float) -> void:
	var land := terrain as UndercityLand
	var middle := terrain.ground(Vector2(land.street(z), z)) + Vector3.UP * _random.randf_range(5.2, 5.8)
	var reach := 5.6
	for line in 3:
		var radius: float = [0.3, 0.19, 0.1][line]
		var here := middle + Vector3(0.0, line * 0.12, line * 0.55)
		var lean := Vector3(reach, 0.25 - line * 0.2, 0.0)
		_scrap.pipe(here - lean, here + lean, radius, PIPE_COLORS[line], 12)
		for side: float in [-1.0, 1.0]:
			var bend := here + lean * side * 0.76
			if line < 2:
				_scrap.pipe(bend, Vector3(bend.x, terrain.height_at(bend.x, bend.z) - 0.2, bend.z), radius * 0.9, PIPE_COLORS[line], 10)
			for collar: float in [0.25, 0.62]:
				_scrap.pipe(here + lean * side * collar, here + lean * side * (collar + 0.03), radius * 1.28, BRASS, 12)
	var hub := middle + Vector3(0.0, 0.0, -0.5)
	_scrap.pipe(middle, hub, 0.05, DARK, 6)
	for part in 12:
		var one := hub + Vector3(cos(part * TAU / 12.0), sin(part * TAU / 12.0), 0.0) * 0.34
		var two := hub + Vector3(cos((part + 1) * TAU / 12.0), sin((part + 1) * TAU / 12.0), 0.0) * 0.34
		_scrap.pipe(one, two, 0.035, Color("7a3a30"), 5)
		if part % 3 == 0:
			_scrap.pipe(hub, one, 0.025, Color("7a3a30"), 5)
	_steam(middle + Vector3(2.4, 0.2, 0.0), 0.28)
	_drips(middle + Vector3(-1.3, -0.3, 0.0))


func _steam(place: Vector3, size: float) -> void:
	var look := PaintKit.bare_material(MapRiver.SPRAY, {&"noise": PaintKit.NOISE, &"drops": false, &"size": size, &"strength": 0.4})
	var cloud := WeatherEffects.make_swarm(self, QuadMesh.new(), 12, look)
	cloud.position = place
	cloud.custom_aabb = AABB(Vector3(-6.0, -1.0, -6.0) * size, Vector3(12.0, 12.0, 12.0) * size)
	cloud.visibility_range_end = 50.0
	add_sound("steam", place, 0.35, 11.0)


## One home, made of whatever was found. `side` is -1 west of the street and 1 east; the front faces the street.
func _home(x: float, z: float, side: float, wide: float, deep: float, floors: int) -> void:
	var turn := Basis(Vector3.UP, -side * PI * 0.5 + _random.randf_range(-0.13, 0.13))
	var foot := terrain.ground(Vector2(x, z))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		foot.y = minf(foot.y, terrain.height_at(x + corner.x * deep * 0.35, z + corner.y * wide * 0.35) + 0.1)
	terrain.keep_clear(Vector2(x, z), 6.0, 4.0)
	var base := Transform3D(turn, foot)
	var up := 0.0
	var w := wide
	var d := deep
	for level in floors:
		var tall := _random.randf_range(2.25, 2.9)
		var lean := Basis(Vector3.BACK, _random.randf_range(-0.035, 0.035)) * Basis(Vector3.RIGHT, _random.randf_range(-0.025, 0.025))
		var here := base * Transform3D(lean * Basis(Vector3.UP, 0.0 if level == 0 else _random.randf_range(-0.16, 0.16)),
				Vector3(0.0 if level == 0 else _random.randf_range(-0.5, 0.5), up, 0.0 if level == 0 else _random.randf_range(-0.3, 0.25)))
		if _random.randf() < 0.24:
			_container(here, w, tall, d, level)
		else:
			_shed(here, w, tall, d, level)
		up += tall
		if level < floors - 1:
			# A shaky landing, held up by poles, with a ladder to it.
			_scrap.planks(here * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, tall, d * 0.5 + 0.25)), w * 0.95, 0.9, _pick(BOARDS), _random)
			for post: float in [-0.42, 0.42]:
				_pole(here * Vector3(w * post, -0.3, d * 0.5 + 0.62), here * Vector3(w * post + _random.randf_range(-0.15, 0.15), tall + _random.randf_range(0.1, 1.1), d * 0.5 + 0.55))
			_ladder(here * Vector3(w * 0.3, 0.0, d * 0.5 + 1.15), here * Vector3(w * 0.3, tall + 0.5, d * 0.5 + 0.66), here.basis.x)
			w *= _random.randf_range(0.62, 0.92)
			d *= _random.randf_range(0.75, 0.95)
	_scrap.wall(base * Transform3D(Basis(), Vector3(0.0, up * 0.5, 0.0)), Vector3(wide, up + 1.0, deep))
	_roof(base * Transform3D(Basis(), Vector3(0.0, up, 0.0)), w, d)
	if _random.randf() < 0.55: # An awning of old tarp.
		var high := base * Vector3(-wide * 0.45, 2.3, deep * 0.5 + 0.05)
		var far := base * Vector3(wide * _random.randf_range(0.1, 0.45), 2.45, deep * 0.5 + 0.05)
		var out := base.basis * Vector3(0.0, -_random.randf_range(0.15, 0.5), _random.randf_range(1.0, 1.6))
		_scrap.cloth([high, far, far + out, high + out], 0.16, _pick(CLOTHS))
		for end: Vector3 in [far + out, high + out]:
			_pole(Vector3(end.x, terrain.height_at(end.x, end.z) - 0.1, end.z), end + Vector3.UP * 0.12)


## Mismatched sheets, boards and cloth nailed to a leaning frame.
func _shed(here: Transform3D, w: float, tall: float, d: float, level: int) -> void:
	_scrap.stuff = ScrapBuilder.WOOD
	_scrap.box(here * Transform3D(Basis(), Vector3(0.0, tall * 0.5 - 0.15, 0.0)), Vector3(w - 0.12, tall + 0.3, d - 0.12), Color("2e2825"))
	_scrap.stuff = ScrapBuilder.METAL
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_pole(here * Vector3(corner.x * w * 0.5, -0.4, corner.y * d * 0.5), here * Vector3(corner.x * w * 0.5 + _random.randf_range(-0.06, 0.06), tall + _random.randf_range(0.0, 0.35), corner.y * d * 0.5))
	for wall in 4:
		var turn := Basis(Vector3.UP, wall * PI * 0.5)
		var length := w if wall % 2 == 0 else d
		var face := (d if wall % 2 == 0 else w) * 0.5
		var x := -length * 0.5
		while x < length * 0.5 - 0.2:
			var piece := minf(_random.randf_range(0.7, 1.7), length * 0.5 - x)
			var high := tall * _random.randf_range(0.82, 1.1)
			var tilt := Basis(Vector3.BACK, _random.randf_range(-0.05, 0.05))
			var place := here * Transform3D(turn, Vector3.ZERO) * Transform3D(tilt, Vector3(x + piece * 0.5, high * 0.5 - 0.12, face + _random.randf_range(0.0, 0.06)))
			var kind := _random.randf()
			if kind < 0.5:
				_scrap.sheet(place, piece + 0.12, high, _pick(RUST).darkened(_random.randf() * 0.2))
			elif kind < 0.78:
				_scrap.planks(place, piece + 0.05, high, _pick(BOARDS), _random)
			else: # A flat plate with bolts around its rim.
				_scrap.box(place, Vector3(piece + 0.08, high, 0.04), _pick(RUST))
				if wall == 0:
					for bolt in 8:
						var at := Vector3((piece * 0.44) * (1.0 if bolt % 2 == 0 else -1.0), ((bolt / 2) / 3.0 - 0.5) * high * 0.88, 0.02)
						_scrap.put("bolt", place * Transform3D(Basis(), at), STEEL.lightened(0.2))
			x += piece
		# Patches over the holes.
		if _random.randf() < 0.7:
			var size := Vector2(_random.randf_range(0.5, 1.1), _random.randf_range(0.4, 0.9))
			_scrap.sheet(here * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(Vector3.BACK, _random.randf_range(-0.3, 0.3)), Vector3(_random.randf_range(-0.3, 0.3) * length, _random.randf_range(0.6, tall - 0.4), face + 0.11)), size.x, size.y, _pick(RUST))
	_openings(here, w, tall, d * 0.5 + 0.1, level)


## Half a shipping container, dragged here somehow.
func _container(here: Transform3D, w: float, tall: float, d: float, level: int) -> void:
	var color: Color = [Color("6f4438"), Color("4c6062"), Color("7c6f4c"), Color("5c6656")][_random.randi() % 4]
	_scrap.box(here * Transform3D(Basis(), Vector3(0.0, tall * 0.5 - 0.1, 0.0)), Vector3(w - 0.14, tall + 0.1, d - 0.14), color.darkened(0.35))
	for wall in 4:
		var length := w if wall % 2 == 0 else d
		var face := (d if wall % 2 == 0 else w) * 0.5
		_scrap.sheet(here * Transform3D(Basis(Vector3.UP, wall * PI * 0.5), Vector3.ZERO) * Transform3D(Basis(), Vector3(0.0, tall * 0.5, face - 0.03)), length - 0.1, tall - 0.2, color)
		for edge: float in [0.05, tall - 0.05]:
			_scrap.box(here * Transform3D(Basis(Vector3.UP, wall * PI * 0.5), Vector3.ZERO) * Transform3D(Basis(), Vector3(0.0, edge, face)), Vector3(length + 0.06, 0.14, 0.1), color.darkened(0.2))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_scrap.box(here * Transform3D(Basis(), Vector3(corner.x * w * 0.5, tall * 0.5, corner.y * d * 0.5)), Vector3(0.15, tall + 0.05, 0.15), color.darkened(0.2))
	_openings(here, w, tall, d * 0.5 + 0.06, level)


## A doorway with a curtain or a sheet across it, or a small window that may be lit.
func _openings(here: Transform3D, w: float, tall: float, face: float, level: int) -> void:
	var x := _random.randf_range(-0.28, 0.28) * w
	if level == 0:
		_scrap.box(here * Transform3D(Basis(), Vector3(x, 0.95, face)), Vector3(1.0, 2.0, 0.08), Color("1c1817"))
		if _random.randf() < 0.55:
			var top := here * Vector3(x - 0.48, 1.95, face + 0.08)
			var end := here * Vector3(x + 0.4, 1.95, face + 0.08)
			_scrap.cloth([top, end, end - Vector3.UP * 1.7 + here.basis.z * 0.12, top - Vector3.UP * 1.8], 0.03, _pick(CLOTHS))
		else:
			_scrap.planks(here * Transform3D(Basis(Vector3.UP, -0.35), Vector3(x + 0.1, 0.95, face + 0.2)), 0.85, 1.85, _pick(BOARDS), _random)
		for board: Vector3 in [Vector3(-0.56, 0.95, 2.1), Vector3(0.56, 0.95, 2.1)]:
			_pole(here * Vector3(x + board.x, -0.1, face + 0.05), here * Vector3(x + board.x, 2.0, face + 0.05))
		x += 1.35 * (-1.0 if x > 0.0 else 1.0)
	var size := Vector2(_random.randf_range(0.4, 0.75), _random.randf_range(0.35, 0.65))
	var place := here * Transform3D(Basis(Vector3.BACK, _random.randf_range(-0.09, 0.09)), Vector3(x, _random.randf_range(1.35, 1.65), face + 0.05))
	_random.randf() # Kept, so the rest of the slum stays where it was.
	windows.add_window(place.translated_local(Vector3.BACK * 0.03), size, MapWindows.Room.ANY, 1.0, Color.TRANSPARENT)
	_scrap.stuff = ScrapBuilder.WOOD
	var frame := _pick(BOARDS).darkened(0.3)
	for edge: float in [-0.5, 0.5]:
		_scrap.box(place * Transform3D(Basis(), Vector3(0.0, edge * size.y, 0.03)), Vector3(size.x + 0.2, 0.09, 0.07), frame)
		_scrap.box(place * Transform3D(Basis(), Vector3(edge * size.x, 0.0, 0.03)), Vector3(0.09, size.y + 0.12, 0.07), frame)
	_scrap.box(place * Transform3D(Basis(Vector3.BACK, _random.randf_range(-0.5, 0.5)), Vector3(0.0, 0.0, 0.05)), Vector3(size.x * 1.1, 0.07, 0.03), frame)
	_scrap.stuff = ScrapBuilder.METAL


## Overlapping sheets held down by tires and bricks, with a flue, a rain drum or an aerial.
func _roof(top: Transform3D, w: float, d: float) -> void:
	var pitch := _random.randf_range(0.05, 0.16)
	var strips := maxi(int(w / 1.1), 2)
	for strip in strips:
		var x := ((strip + 0.5) / strips - 0.5) * w
		var turn := Basis(Vector3.UP, _random.randf_range(-0.07, 0.07)) * Basis(Vector3.RIGHT, PI * 0.5 + pitch + _random.randf_range(-0.03, 0.03))
		_scrap.sheet(top * Transform3D(turn, Vector3(x, 0.22 + strip % 2 * 0.05, 0.15)), w / strips + 0.3, d * _random.randf_range(1.12, 1.35), _pick(RUST).darkened(0.1))
		if _random.randf() < 0.45:
			var spot := Vector3(x, 0.3, _random.randf_range(-0.25, 0.25) * d)
			if _random.randf() < 0.5:
				_scrap.put("tire", top * Transform3D(Basis(Vector3.RIGHT, pitch), spot), Color("35343a"))
			else:
				for brick in 2:
					_scrap.put("brick", top * Transform3D(Basis(Vector3.UP, _random.randf() * TAU), spot + Vector3(brick * 0.2, 0.02, 0.0)), Color("7d5a4c"))
	var pick := _random.randf()
	var spot := Vector3(_random.randf_range(-0.25, 0.25) * w, 0.2, _random.randf_range(-0.2, 0.1) * d)
	if pick < 0.4:
		var tip := spot + Vector3(_random.randf_range(-0.15, 0.15), _random.randf_range(0.9, 1.8), 0.0)
		_scrap.pipe(top * spot, top * tip, 0.09, _pick(PIPE_COLORS), 8)
		_scrap.pipe(top * (tip + Vector3.UP * 0.1), top * (tip + Vector3.UP * 0.25), 0.2, DARK, 8, "paint", 0.02)
	elif pick < 0.6:
		_scrap.put("drum", top * Transform3D(Basis(), spot + Vector3.UP * 0.1), _pick(RUST))
		_scrap.pipe(top * (spot + Vector3(0.0, 0.2, 0.3)), top * Vector3(spot.x, 0.0, d * 0.62), 0.03, DARK, 5)
	elif pick < 0.85:
		_scrap.pipe(top * spot, top * (spot + Vector3(0.15, 2.4, 0.0)), 0.02, DARK, 4)
		for bar in 3:
			_scrap.pipe(top * (spot + Vector3(-0.35 + bar * 0.08, 1.7 + bar * 0.25, 0.0)), top * (spot + Vector3(0.6 - bar * 0.06, 1.75 + bar * 0.22, 0.0)), 0.012, DARK, 4)


func _pole(from: Vector3, to: Vector3) -> void:
	_scrap.stuff = ScrapBuilder.WOOD
	_scrap.pipe(from, to, 0.05, _pick(BOARDS).darkened(0.2), 6, "paint", 0.04)
	_scrap.stuff = ScrapBuilder.METAL


func _ladder(foot: Vector3, top: Vector3, across: Vector3) -> void:
	for side: float in [-0.2, 0.2]:
		_pole(foot + across * side, top + across * side)
	var rungs := int(foot.distance_to(top) / 0.32)
	for rung in range(1, rungs):
		var middle := foot.lerp(top, rung / float(rungs))
		_pole(middle - across * 0.24, middle + across * 0.24)


## Drums, crates, tires and heaps of offcuts.
func _clutter(spot: Vector2) -> void:
	if not terrain.can_stand(spot.x, spot.y) or spot.distance_to(UndercityLand.GARDEN) < 6.0 or (terrain as UndercityLand).in_plot(spot, 1.6):
		return
	var foot := terrain.ground(spot)
	var turn := Basis(Vector3.UP, _random.randf() * TAU)
	match _random.randi() % 4:
		0:
			for drum in _random.randi_range(1, 3):
				var at := foot + turn * Vector3(0.62 * (drum % 2), 0.0, 0.55 * (drum / 2))
				var fallen := drum == 2
				_scrap.put("drum", Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5) if fallen else turn, at + Vector3.UP * (0.28 if fallen else -0.05)), _pick(RUST))
			_scrap.wall(Transform3D(turn, foot + Vector3(0.0, 0.4, 0.0)), Vector3(0.8, 1.0, 0.8))
		1:
			for crate in _random.randi_range(1, 3):
				var size := _random.randf_range(0.8, 1.15)
				var at := Vector3(0.0 if crate != 1 else 0.85, 0.72 if crate == 2 else -0.03, 0.0)
				_scrap.put("crate", Transform3D(turn * Basis(Vector3.UP, crate * 0.35).scaled(Vector3.ONE * size), foot + turn * at), _pick(BOARDS).lightened(0.1))
			_scrap.wall(Transform3D(turn, foot + Vector3.UP * 0.4), Vector3(0.85, 0.9, 0.85))
		2:
			for tire in _random.randi_range(2, 5):
				_scrap.put("tire", Transform3D(turn, foot + Vector3(_random.randf_range(-0.07, 0.07), tire * 0.215, _random.randf_range(-0.07, 0.07))), Color("38373c"))
			_scrap.wall(Transform3D(turn, foot + Vector3.UP * 0.4), Vector3(0.65, 0.9, 0.65))
		3:
			for piece in 14:
				var out := Vector3(_random.randfn(0.0, 0.45), _random.randf() * 0.3, _random.randfn(0.0, 0.45))
				var tilt := Basis.from_euler(Vector3(_random.randf_range(-0.6, 0.6), _random.randf() * TAU, _random.randf_range(-0.6, 0.6)))
				_loose(Transform3D(tilt, foot + out))


func _loose(place: Transform3D) -> void:
	var kind: String = ["offcut", "offcut", "stub", "board", "brick"][_random.randi() % 5]
	_scrap.put(kind, place, _pick(BOARDS) if kind == "board" else (Color("7d5a4c") if kind == "brick" else _pick(RUST)))


## Small scrap everywhere, and great heaps of it against the walls that close off the settlement.
func _scatter_scrap() -> void:
	var land := terrain as UndercityLand
	for piece in int(1500 * litter):
		var spot := Vector2(_random.randf_range(-24.0, 24.0), _random.randf_range(-42.0, 43.0))
		var from_street := absf(spot.x - land.street(spot.y))
		if not terrain.can_stand(spot.x, spot.y) or (from_street < 2.6 and _random.randf() < 0.8) or spot.distance_to(UndercityLand.GARDEN) < 4.2 or land.in_plot(spot, 0.8):
			continue
		var size := _random.randf_range(0.5, 1.0)
		_loose(Transform3D(Basis.from_euler(Vector3(_random.randf_range(-0.15, 0.15), _random.randf() * TAU, 0.0)).scaled(Vector3.ONE * size), terrain.ground(spot)))
	for piece in int(2600 * litter):
		var angle := _random.randf() * TAU
		var spot := Vector2(cos(angle) * 33.0, sin(angle) * 56.0)
		var near := Vector2(cos(angle) * 20.0, sin(angle) * 38.0)
		spot = near.lerp(spot, _random.randf())
		var climb := terrain.edge_distance(spot.x, spot.y)
		if climb < 0.91 or climb > 1.14 or absf(spot.x) < 8.0:
			continue
		var tilt := Basis.from_euler(Vector3(_random.randf_range(-1.0, 1.0), _random.randf() * TAU, _random.randf_range(-1.0, 1.0)))
		var place := terrain.ground(spot) + Vector3.UP * _random.randf_range(0.1, 0.8)
		var kind := _random.randf()
		if kind < 0.12:
			_scrap.put("drum", Transform3D(tilt.scaled(Vector3.ONE * 1.3), place), _pick(RUST))
		elif kind < 0.22:
			_scrap.put("tire", Transform3D(tilt.scaled(Vector3.ONE * 1.5), place), Color("38373c"))
		elif kind < 0.3:
			_scrap.sheet(Transform3D(tilt, place), _random.randf_range(1.2, 2.6), _random.randf_range(1.4, 3.0), _pick(RUST))
		else:
			_loose(Transform3D(tilt.scaled(Vector3.ONE * _random.randf_range(1.8, 3.6)), place))


## Letters daubed on a board that hangs from two bits of rope. It gives no light of its own.
func _painted_sign(text: String, spot: Vector2, turn: float) -> void:
	var wide := 0.24 * text.length() + 0.35
	var place := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 0.05), terrain.ground(spot) + Vector3.UP * 2.7)
	_scrap.planks(place * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), 0.6, wide, Color("6a5640"), _random)
	for side: float in [-1.0, 1.0]:
		_pole(place * Vector3(side * wide * 0.46, -3.0, -0.06), place * Vector3(side * wide * 0.46, 0.5, -0.06))
		var letters := Label3D.new()
		letters.text = text
		letters.font_size = 64
		letters.outline_size = 0
		letters.pixel_size = 0.006
		letters.modulate = Color("c9b98f")
		letters.shaded = true
		letters.double_sided = false
		letters.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		letters.transform = place * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0.0, 0.0, side * 0.045))
		add_child(letters)


## Goes through the kit's own lights, so it dims and fades like the rest. It never casts shadows.
func _colored_light(place: Vector3, color: Color, energy: float, reach: float) -> void:
	lights._add_omni(self, place, color, energy, reach, 0.02).may_shade = false


func _lamp_light(place: Vector3, energy: float, reach: float) -> void:
	_colored_light(place, LAMP, energy, reach)
	_halo(place, LAMP, 1.6, 0.05)


func _halo(place: Vector3, color: Color, size: float, strength: float) -> void:
	lights._add_glow(self, place, color, size, strength)


## A fire in an old drum. Its light casts shadows when it is one of the nearest.
func _barrel_fire(spot: Vector2) -> void:
	var foot := terrain.ground(spot)
	terrain.keep_clear(spot, 3.0, 1.0)
	add_sound("fire", foot + Vector3.UP * 0.9, 0.85, 15.0)
	_scrap.put("drum", Transform3D(Basis(Vector3.UP, 1.0), foot - Vector3.UP * 0.05), Color("5a4138"))
	_scrap.pipe(foot + Vector3.UP * 0.8, foot + Vector3.UP * 0.86, 0.25, Color.WHITE, 12, "bulb")
	_scrap.wall(Transform3D(Basis(), foot + Vector3.UP * 0.4), Vector3(0.6, 1.0, 0.6))
	lights._add_flame(self, foot + Vector3.UP * 0.8, Vector2(0.75, 1.0))
	lights._add_embers(self, foot + Vector3.UP * 1.0, 18, MapLights.FIRELIGHT, 2.8, 0.2)
	_halo(foot + Vector3.UP * 1.3, MapLights.FIRELIGHT, 2.0, 0.14)
	lights._add_omni(self, foot + Vector3.UP * 1.7, MapLights.FIRELIGHT, 3.4, 13.0, 0.14)


# --- Air and reflections ---

func _build_air() -> void:
	if particles <= 0.0:
		return
	# Ash sinks slowly from the city above.
	var ash := _emitter(int(420 * particles), 16.0, Vector3(23.0, 6.0, 42.0), Color(0.62, 0.55, 0.48), 0.035)
	ash.position = Vector3(0.0, 7.0, 0.0)
	ash.preprocess = 16.0
	var drift := ash.process_material as ParticleProcessMaterial
	drift.gravity = Vector3(0.012, -0.03, 0.02)
	drift.initial_velocity_min = 0.05
	drift.initial_velocity_max = 0.22
	drift.spread = 180.0
	drift.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	for title: String in UndercityLand.PLOTS: # Roofs keep it out.
		var plot: Rect2 = UndercityLand.PLOTS[title]
		var shelter := GPUParticlesCollisionBox3D.new()
		shelter.size = Vector3(plot.size.x, 5.2, plot.size.y)
		shelter.position = Vector3(plot.get_center().x, 2.6, plot.get_center().y)
		add_child(shelter)
	ash.visibility_aabb = AABB(Vector3(-28.0, -12.0, -48.0), Vector3(56.0, 24.0, 96.0))
	# Bad wiring spits now and then.
	for place: Vector2 in [Vector2(-4.0, 6.5), Vector2(-11.0, -15.5)]:
		var land := terrain as UndercityLand
		var x := place.x + (land.street(place.y) if absf(place.x) < 6.0 else 0.0)
		_spitting_wire(Vector3(x, terrain.height_at(x, place.y) + 3.3, place.y))


## Bursts into sparks now and then, one place at a time.
func _spitting_wire(place: Vector3) -> void:
	add_sound("neon", place, 0.3, 9.0)
	if particles > 0.0:
		var spit := _emitter(int(26 * particles), 0.9, Vector3.ONE * 0.03, Color(1.0, 0.66, 0.25) * 4.0, 0.022)
		spit.position = place
		spit.one_shot = true
		spit.emitting = false
		spit.explosiveness = 0.85
		var burst := spit.process_material as ParticleProcessMaterial
		burst.direction = Vector3.DOWN
		burst.spread = 75.0
		burst.initial_velocity_min = 0.8
		burst.initial_velocity_max = 3.2
		burst.gravity = Vector3(0.0, -7.0, 0.0)
		spit.visibility_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
		_sparks.append(spit)


func _drips(place: Vector3) -> void:
	var drops := _emitter(maxi(int(5 * particles), 1), 1.0, Vector3(0.9, 0.0, 0.05), Color(0.5, 0.52, 0.5), 0.03)
	drops.position = place
	(drops.process_material as ParticleProcessMaterial).gravity = Vector3(0.0, -9.8, 0.0)
	drops.visibility_aabb = AABB(Vector3(-1.5, -7.0, -1.5), Vector3(3.0, 8.0, 3.0))


func _emitter(count: int, life: float, spread: Vector3, color: Color, size: float) -> GPUParticles3D:
	var made := GPUParticles3D.new()
	made.amount = maxi(count, 1)
	made.lifetime = life
	made.randomness = 0.5
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = spread
	how.scale_min = 0.5
	how.scale_max = 1.3
	made.process_material = how
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE * size
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.albedo_color = color
	speck.material = look
	made.draw_pass_1 = speck
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.layers = WaterMirror.UNREFLECTED
	add_child(made)
	return made


## Three pictures of the surroundings, for metal and puddles to mirror, and the puddles themselves.
func _build_reflections() -> void:
	for z: float in [28.0, -4.0, -33.0]:
		var probe := ReflectionProbe.new()
		probe.position = terrain.ground(Vector2((terrain as UndercityLand).street(z), z)) + Vector3.UP * 2.4
		probe.size = Vector3(50.0, 30.0, 40.0)
		probe.blend_distance = 6.0
		probe.max_distance = 110.0
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		probe.intensity = 1.5
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		add_child(probe)
		_probes.append(probe)
	var look := PaintKit.bare_material(PUDDLE, {&"noise": PaintKit.NOISE})
	for index in 26:
		var z := _random.randf_range(-37.0, 39.0)
		var spot := Vector2((terrain as UndercityLand).street(z) + _random.randf_range(-3.0, 3.0), z)
		if spot.distance_to(UndercityLand.GARDEN) < 6.0 or (terrain as UndercityLand).in_plot(spot, 2.2):
			continue
		PaintKit.add_mesh(self, _puddle_mesh(spot, _random.randf_range(2.2, 4.8)), look).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


	for stain in _stains: # Oil on the garage floor, just above its slabs.
		PaintKit.add_mesh(self, _puddle_mesh(Vector2(stain.x, stain.y), stain.z), look, Transform3D(Basis(), Vector3.UP * 0.03)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A thin skin that follows the ground.
func _puddle_mesh(spot: Vector2, wide: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 9:
		for column in 9:
			var share := Vector2(column, row) / 8.0
			var at := spot + (share - Vector2.ONE * 0.5) * wide
			tool.set_uv(share)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(terrain.ground(at) + Vector3.UP * 0.025)
	for row in 8:
		for column in 8:
			var first := row * 9 + column
			for step: int in [0, 1, 9, 1, 10, 9]:
				tool.add_index(first + step)
	return tool.commit()


# --- The plaza ---

func _build_plaza() -> void:
	var middle := UndercityLand.PLAZA
	var garden := terrain.ground(UndercityLand.GARDEN)
	# One gap in the plate, far overhead, lets a beam of daylight down onto a patch of flowers.
	terrain.keep_clear(UndercityLand.GARDEN, 6.0, 0.0)
	lights.add(MapLights.Kind.SHAFT, garden, 0.0, Color(1.0, 0.9, 0.68), PLATE_HEIGHT - 4.0)
	_colored_light(garden + Vector3.UP * 3.2, Color(1.0, 0.88, 0.62), 3.4, 8.5)
	_halo(garden + Vector3.UP * 0.8, Color(1.0, 0.85, 0.55), 4.5, 0.1)
	for flower in 90:
		var spot := UndercityLand.GARDEN + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * 3.2
		var root := terrain.ground(spot)
		var head := root + Vector3(_random.randf_range(-0.1, 0.1), _random.randf_range(0.4, 0.68), _random.randf_range(-0.1, 0.1))
		_scrap.pipe(root, head, 0.012, Color("4f7d42"), 4)
		var petal := Color("ffd84a") if _random.randf() < 0.7 else Color("fff4dc")
		_scrap.pipe(head, head + Vector3(_random.randf_range(-0.06, 0.06), 0.13, _random.randf_range(-0.06, 0.06)), 0.02, petal, 6, "paint", 0.11)
	for index in 13:
		var angle := index * TAU / 13.0
		if index == 5 or index == 6:
			continue # The way in.
		var out := Vector3(cos(angle), 0.0, sin(angle)) * 4.0
		var place := terrain.ground(UndercityLand.GARDEN + Vector2(out.x, out.z))
		PaintKit.add_block(self, Vector3(1.6, _random.randf_range(0.5, 0.9), 0.4), Transform3D(Basis(Vector3.UP, PI * 0.5 - angle), place + Vector3.UP * 0.2), PaintKit.paint(colors.stone_color), _random)
	add_light(MapLights.Kind.CAMPFIRE, middle + Vector2(-3.0, 5.5))
	add_light(MapLights.Kind.LANTERN, middle + Vector2(4.5, 9.0), 90.0)
	_train(Vector2(-12.2, -10.0), 0.12)
	_stall(Vector2(8.5, 0.5), -0.5)
	_stall(Vector2(-6.5, 3.8), 0.75)
	_stall(Vector2(2.5, -18.5), 0.2)
	_barrel_fire(middle + Vector2(5.5, 4.0))
	for heap in 9:
		var angle := _random.randf() * TAU
		_clutter(middle + Vector2(cos(angle), sin(angle)) * _random.randf_range(8.5, 11.0))
	_console(middle + Vector2(-5.6, -8.0))


## A derelict train car that somebody lives in.
func _train(spot: Vector2, turn: float) -> void:
	var base := Transform3D(Basis(Vector3.UP, turn), terrain.ground(spot))
	var body := Color("4d6560")
	terrain.keep_clear(spot, 9.0, 6.0)
	for rail: float in [-0.75, 0.75]:
		_scrap.box(base * Transform3D(Basis(), Vector3(rail, 0.1, 0.0)), Vector3(0.09, 0.16, 17.0), Color("6b5a50"))
	for tie in 14:
		_scrap.box(base * Transform3D(Basis(), Vector3(0.0, 0.02, tie * 1.25 - 8.1)), Vector3(2.4, 0.12, 0.3), Color("3f322c"))
	_scrap.box(base * Transform3D(Basis(), Vector3(0.0, 0.95, 0.0)), Vector3(2.6, 0.3, 13.0), DARK)
	_scrap.box(base * Transform3D(Basis(), Vector3(0.0, 2.15, 0.0)), Vector3(2.7, 2.2, 13.0), body)
	_scrap.box(base * Transform3D(Basis(), Vector3(0.0, 3.35, 0.0)), Vector3(2.35, 0.3, 12.8), body.darkened(0.3))
	_scrap.box(base * Transform3D(Basis(), Vector3(0.0, 3.6, 0.0)), Vector3(1.2, 0.25, 11.0), DARK)
	for side: float in [-1.0, 1.0]:
		_scrap.box(base * Transform3D(Basis(), Vector3(side * 1.36, 1.55, 0.0)), Vector3(0.04, 0.2, 13.0), BRASS)
		for window in 8:
			var z := window * 1.5 - 5.25
			if window == 2 or window == 5:
				_scrap.box(base * Transform3D(Basis(), Vector3(side * 1.37, 2.05, z)), Vector3(0.06, 2.0, 1.0), body.darkened(0.45))
				continue
			_scrap.box(base * Transform3D(Basis(), Vector3(side * 1.36, 2.45, z)), Vector3(0.06, 0.95, 1.15), DARK)
			var lit := window != 4 and window != 7
			windows.add_window(base * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * 1.415, 2.45, z)), Vector2(0.98, 0.78),
					MapWindows.Room.HOME, 1.0, Color.TRANSPARENT, Vector2i(2, 1), 1.0 if lit else 0.0)
		for axle: float in [-4.8, -3.6, 3.6, 4.8]:
			_scrap.pipe(base * Vector3(side * 0.65, 0.5, axle), base * Vector3(side * 0.85, 0.5, axle), 0.42, Color("4a3a34"), 14)
	for lamp: float in [-0.8, 0.8]:
		_scrap.pipe(base * Vector3(lamp, 1.5, 6.5), base * Vector3(lamp, 1.5, 6.62), 0.17, Color.WHITE, 10, "window")
	_scrap.wall(base * Transform3D(Basis(), Vector3(0.0, 1.8, 0.0)), Vector3(2.8, 3.8, 13.0))
	_colored_light(base * Vector3(2.4, 2.2, 1.0), LAMP, 1.3, 8.0)


## A market stall: a tarp on poles over boards laid across two drums, with a lamp hung in the middle.
func _stall(spot: Vector2, turn: float) -> void:
	var base := Transform3D(Basis(Vector3.UP, turn), terrain.ground(spot))
	var tops: Array[Vector3] = []
	for post: Vector3 in [Vector3(-1.5, 2.3, -1.0), Vector3(1.4, 2.6, -1.1), Vector3(1.5, 2.1, 1.2), Vector3(-1.4, 2.35, 1.1)]:
		_pole(base * Vector3(post.x * 1.04, -0.2, post.z), base * (post + Vector3.UP * 0.15))
		tops.append(base * post)
	_scrap.cloth(tops, 0.22, _pick(CLOTHS))
	for drum: float in [-0.85, 0.85]:
		_scrap.put("drum", base * Transform3D(Basis(), Vector3(drum, -0.05, 0.45)), _pick(RUST))
	_scrap.planks(base * Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.88, 0.45)), 0.8, 2.6, _pick(BOARDS), _random)
	for good in 9:
		var kind: String = ["brick", "stub", "offcut"][_random.randi() % 3]
		_scrap.put(kind, base * Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * 0.7), Vector3(good * 0.27 - 1.1, 0.91, 0.45 + _random.randf_range(-0.22, 0.22))), _pick(RUST).lightened(0.2))
	_scrap.put("crate", base * Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.75, 0.0, 0.2)), _pick(BOARDS))
	_scrap.pipe(base * Vector3(0.0, 2.1, 0.2), base * Vector3(0.0, 1.8, 0.2), 0.012, DARK, 4)
	_scrap.pipe(base * Vector3(0.0, 1.8, 0.2), base * Vector3(0.0, 1.66, 0.2), 0.05, Color.WHITE, 8, "bulb")
	_scrap.wall(base * Transform3D(Basis(), Vector3(0.0, 0.5, 0.45)), Vector3(2.6, 1.1, 0.8))
	_lamp_light(base * Vector3(0.0, 1.6, 0.6), 1.3, 7.0)


## The one newer thing here: a public terminal that still works, bolted into the mud.
func _console(spot: Vector2) -> void:
	var base := Transform3D(Basis(Vector3.UP, 0.5), terrain.ground(spot))
	_scrap.box(base * Transform3D(Basis(), Vector3(0.0, 1.2, 0.0)), Vector3(1.3, 2.6, 0.7), Color("50585f"))
	_scrap.box(base * Transform3D(Basis(), Vector3(0.0, 1.75, 0.34)), Vector3(1.05, 0.8, 0.06), DARK)
	_scrap.box(base * Transform3D(Basis(), Vector3(0.0, 1.75, 0.38)), Vector3(0.95, 0.7, 0.03), Color.WHITE, "mako")
	for line in 4:
		_scrap.box(base * Transform3D(Basis(), Vector3(-0.1 + line * 0.04, 1.97 - line * 0.15, 0.4)), Vector3(0.6 - line * 0.08, 0.05, 0.02), DARK)
	_scrap.box(base * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 1.08, 0.45)), Vector3(1.1, 0.08, 0.45), STEEL)
	_scrap.wall(base * Transform3D(Basis(), Vector3(0.0, 1.2, 0.0)), Vector3(1.3, 2.6, 0.8))
	_colored_light(base * Vector3(0.0, 1.8, 1.0), MAKO, 0.6, 4.5)
	add_sound("current", base * Vector3(0.0, 1.5, 0.4), 0.35, 8.0)


# --- Both ends of the street ---

## A round pressure door in a steel bulkhead, worked by great brass gears.
func _build_gate() -> void:
	var land := terrain as UndercityLand
	var middle := Vector3(0.0, terrain.height_at(0.0, -39.0), GATE_Z)
	for side: float in [-1.0, 1.0]:
		_scrap.box(Transform3D(Basis(), middle + Vector3(side * 12.0, 7.0, -0.6)), Vector3(12.5, 16.0, 2.2), STEEL)
		for rib in 5:
			_scrap.box(Transform3D(Basis(), middle + Vector3(side * (6.6 + rib * 2.7), 7.0, 0.7)), Vector3(0.5, 16.0, 0.6), STEEL.darkened(0.25))
		for bundle in 3:
			var x := side * (8.0 + bundle * 0.75)
			_scrap.pipe(middle + Vector3(x, -0.5, 1.4), middle + Vector3(x, 14.0, 1.4), 0.26, PIPE_COLORS[bundle], 9)
			for clamp: float in [3.0, 7.0, 11.0]:
				_scrap.pipe(middle + Vector3(x, clamp, 1.4), middle + Vector3(x, clamp + 0.3, 1.4), 0.33, BRASS, 9)
	_scrap.box(Transform3D(Basis(), middle + Vector3(0.0, 12.8, -0.6)), Vector3(12.0, 4.4, 2.2), STEEL)
	_scrap.box(Transform3D(Basis(), middle + Vector3(0.0, 5.0, -1.0)), Vector3(12.0, 12.0, 1.0), DARK)
	_scrap.wall(Transform3D(Basis(), middle + Vector3(0.0, 7.0, -0.6)), Vector3(40.0, 18.0, 2.4))
	var hub := middle + Vector3(0.0, 5.2, 0.3)
	_gear(hub, 4.4, 20, 0.5, BRASS.darkened(0.25), 0.05)
	_gear(hub + Vector3(0.0, 0.0, 0.45), 2.5, 12, 0.4, Color("7a4630"), -0.12)
	_gear(hub + Vector3(6.3, 5.4, 0.55), 2.1, 12, 0.35, BRASS, -0.11)
	_gear(hub + Vector3(-6.6, 4.6, 0.55), 1.7, 10, 0.35, Color("7a4630"), -0.14)
	_scrap.pipe(hub, hub + Vector3(0.0, 0.0, 1.1), 0.7, DARK, 16)
	_scrap.pipe(hub + Vector3(0.0, 0.0, 1.0), hub + Vector3(0.0, 0.0, 1.16), 0.5, Color.WHITE, 16, "mako")
	_colored_light(hub + Vector3(0.0, 0.0, 3.0), MAKO, 1.5, 13.0)
	add_sound("neon_low", hub + Vector3(0.0, 0.0, 1.2), 0.6, 24.0)
	_halo(hub + Vector3(0.0, 0.0, 1.2), MAKO, 2.6, 0.1)
	# Raw energy has crept up through the ground here and hardened.
	for spot: Vector2 in [Vector2(-6.2, -37.5), Vector2(6.8, -36.6)]:
		var place := Vector2(land.street(spot.y) * 0.3 + spot.x, spot.y)
		if not land.in_plot(place, 0.8):
			add_light(MapLights.Kind.CRYSTAL, place, 0.0, MAKO)


func _gear(place: Vector3, radius: float, teeth: int, thick: float, color: Color, speed: float, turned: Basis = Basis()) -> void:
	var wheel := Node3D.new()
	wheel.transform = Transform3D(turned, place)
	wheel.set_meta(&"speed", speed)
	add_child(wheel)
	var parts := ScrapBuilder.new()
	parts.whole = true
	_add_looks(parts, true)
	for tooth in teeth:
		var angle := tooth * TAU / teeth
		var turn := Basis(Vector3.BACK, angle)
		parts.box(Transform3D(turn, turn * Vector3(radius, 0.0, 0.0)), Vector3(radius * 0.17, radius * PI / teeth, thick), color)
		parts.box(Transform3D(turn, turn * Vector3(radius * 0.85, 0.0, 0.0)), Vector3(radius * 0.18, radius * TAU / teeth, thick * 0.9), color)
	for spoke in 5:
		var turn := Basis(Vector3.BACK, spoke * TAU / 5.0)
		parts.box(Transform3D(turn, turn * Vector3(radius * 0.45, 0.0, 0.0)), Vector3(radius * 0.8, radius * 0.13, thick * 0.6), color.darkened(0.15))
	parts.pipe(Vector3(0.0, 0.0, -thick * 0.5), Vector3(0.0, 0.0, thick * 0.5), radius * 0.22, color.darkened(0.2), 12)
	parts.finish(wheel)
	_turning.append(wheel)


## A sealed tunnel mouth behind the start.
func _build_south_end() -> void:
	var middle := Vector3(0.0, terrain.height_at(0.0, 42.0), 44.0)
	_scrap.box(Transform3D(Basis(), middle + Vector3(0.0, 5.5, 0.6)), Vector3(34.0, 13.0, 2.0), STEEL.darkened(0.1))
	_scrap.wall(Transform3D(Basis(), middle + Vector3(0.0, 5.5, 0.6)), Vector3(38.0, 15.0, 2.0))
	for slat in 9:
		_scrap.box(Transform3D(Basis(), middle + Vector3(0.0, 0.4 + slat * 0.55, -0.5)), Vector3(6.4, 0.48, 0.2), Color("93773f") if slat % 2 == 0 else DARK)
	for side: float in [-1.0, 1.0]:
		_scrap.box(Transform3D(Basis(), middle + Vector3(side * 3.6, 2.6, -0.7)), Vector3(0.7, 5.6, 0.7), DARK)
		_scrap.box(Transform3D(Basis(), middle + Vector3(side * 3.6, 5.6, -0.7)), Vector3(0.35, 0.35, 0.8), Color.WHITE, "red")
	_halo(middle + Vector3(0.0, 5.6, -1.2), RED, 2.0, 0.1)


# --- Above and beyond ---

## The reactor that feeds the city, and one of the pillars that hold it up.
func _build_reactor() -> void:
	var foot := REACTOR + Vector3.UP * 4.0
	_scrap.pipe(foot, foot + Vector3.UP * 22.0, 25.0, STEEL, 20, "paint", 17.0)
	_scrap.pipe(foot + Vector3.UP * 22.0, foot + Vector3.UP * 62.0, 13.0, STEEL.lightened(0.05), 20, "paint", 15.0)
	for ring: float in [21.0, 34.0, 47.0]:
		_scrap.pipe(foot + Vector3.UP * ring, foot + Vector3.UP * (ring + 2.4), 18.0, BRASS.darkened(0.4), 20)
		_scrap.pipe(foot + Vector3.UP * (ring + 2.7), foot + Vector3.UP * (ring + 3.6), 15.2, Color.WHITE, 20, "mako")
	for fin in 10:
		var turn := Basis(Vector3.UP, fin * TAU / 10.0)
		_scrap.box(Transform3D(turn, foot + turn * Vector3(0.0, 11.0, 21.5)), Vector3(2.0, 22.0, 6.0), DARK)
		_scrap.box(Transform3D(turn, foot + turn * Vector3(4.0, 13.0, 21.6)), Vector3(2.4, 9.0, 1.2), Color.WHITE, "mako")
		_scrap.box(Transform3D(turn, foot + turn * Vector3(0.0, 42.0, 15.5)), Vector3(1.4, 38.0, 3.0), STEEL.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		for bundle in 3:
			var start := foot + Vector3(side * 14.0, 26.0 + bundle * 4.0, 4.0 + bundle * 2.0)
			_scrap.pipe(start, start + Vector3(side * 130.0, 10.0, 60.0 - bundle * 16.0), 1.5, PIPE_COLORS[bundle], 9)
	_halo(foot + Vector3(0.0, 24.0, 26.0), MAKO, 34.0, 0.1)
	_halo(foot + Vector3(0.0, 50.0, 20.0), MAKO, 22.0, 0.07)


## The underside of the city: slabs, girders, pipes and small lights. It hides when a plan is drawn,
## as cave ceilings do. It throws no shadow, because the surroundings already dim the sun.
func _build_plate() -> void:
	var plate := Node3D.new()
	plate.name = "Ceiling"
	add_child(plate)
	var parts := ScrapBuilder.new()
	_add_looks(parts)
	var size := 38.0
	for column in range(-8, 9):
		for row in range(-9, 8):
			var spot := Vector2(column, row) * size
			if spot.length() > 300.0:
				continue
			# Slabs are missing here and there, and the evening sky shows through.
			if (column == 1 and row == -2) or (column == -3 and row == -3) or (spot.length() > 90.0 and _random.randf() < 0.07):
				continue
			var height := PLATE_HEIGHT + _random.randf_range(0.0, 3.0)
			var tone := STEEL.darkened(_random.randf_range(0.1, 0.4))
			parts.box(Transform3D(Basis(), Vector3(spot.x, height + 3.0, spot.y)), Vector3(size - 0.8, 6.0, size - 0.8), tone)
			for beam: float in [-0.25, 0.25]:
				parts.box(Transform3D(Basis(), Vector3(spot.x + beam * size, height - 1.2, spot.y)), Vector3(1.6, 2.6, size), DARK)
			if _random.randf() < 0.6:
				parts.pipe(Vector3(spot.x - size * 0.5, height - 3.4, spot.y + 6.0), Vector3(spot.x + size * 0.5, height - 3.4, spot.y + 6.0), 1.1, PIPE_COLORS[_random.randi() % 4], 8)
			for lamp in _random.randi_range(1, 4):
				var at := Vector3(spot.x + _random.randf_range(-15.0, 15.0), height - 0.3, spot.y + _random.randf_range(-15.0, 15.0))
				var kind: String = ["window", "window", "window", "red", "window"][_random.randi() % 5]
				parts.box(Transform3D(Basis(), at), Vector3(0.9, 0.5, 0.9) if _random.randf() < 0.7 else Vector3(5.0, 0.3, 0.4), Color.WHITE, kind)
			if _random.randf() < 0.3: # Hanging machinery.
				var drop := _random.randf_range(4.0, 11.0)
				parts.box(Transform3D(Basis(), Vector3(spot.x + 8.0, height - drop * 0.5, spot.y - 7.0)), Vector3(6.0, drop, 6.0), tone.darkened(0.2))
				parts.box(Transform3D(Basis(), Vector3(spot.x + 8.0, height - drop + 0.6, spot.y - 7.0)), Vector3(6.2, 0.4, 6.2), Color.WHITE, _lamp_color())
	for pillar: Vector2 in [Vector2(-74.0, -48.0), Vector2(80.0, -30.0), Vector2(-68.0, 62.0), Vector2(76.0, 74.0), Vector2(-120.0, -170.0), Vector2(140.0, -150.0), Vector2(210.0, 20.0), Vector2(-210.0, 10.0)]:
		var foot := Vector3(pillar.x, 4.0, pillar.y)
		parts.pipe(foot, foot + Vector3.UP * (PLATE_HEIGHT - 3.0), 7.5, STEEL.lightened(0.04), 14)
		parts.pipe(foot + Vector3.UP * 50.0, foot + Vector3.UP * (PLATE_HEIGHT - 3.0), 7.5, STEEL, 14, "paint", 15.0)
		for band: float in [18.0, 32.0, 46.0]:
			parts.pipe(foot + Vector3.UP * band, foot + Vector3.UP * (band + 1.5), 8.4, DARK, 14)
			parts.pipe(foot + Vector3.UP * (band + 1.7), foot + Vector3.UP * (band + 2.1), 7.8, Color.WHITE, 14, "window")
	parts.finish(plate)
	for part: Node in plate.get_children():
		if part is MeshInstance3D:
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _lamp_color() -> String:
	return ["window", "red", "window"][_random.randi() % 3]


## Rows of stacked homes fading into the smog, above the scrap walls.
func _build_far_slums() -> void:
	for count in 240:
		var angle := _random.randf() * TAU
		var away := 34.0 + 210.0 * pow(_random.randf(), 1.4)
		var spot := Vector2(cos(angle) * away, sin(angle) * away * 1.15)
		if terrain.edge_distance(spot.x, spot.y) < 1.22 or (spot.y < -44.0 and absf(spot.x) < 24.0 and spot.y > -165.0):
			continue
		var foot := terrain.ground(spot)
		var to_middle := atan2(-spot.x, -spot.y)
		var up := 0.0
		for level in _random.randi_range(2, 5):
			var size := Vector3(_random.randf_range(5.0, 9.0), _random.randf_range(2.8, 5.0), _random.randf_range(5.0, 8.0))
			var here := Transform3D(Basis(Vector3.UP, to_middle + _random.randf_range(-0.25, 0.25)), foot + Vector3(_random.randf_range(-0.8, 0.8), up + size.y * 0.5 - 0.5, 0.0))
			_scrap.box(here, size + Vector3.UP, RUST[_random.randi() % RUST.size()].darkened(0.4))
			for window in _random.randi_range(0, 2):
				var at := Vector3(_random.randf_range(-0.38, 0.38) * size.x, _random.randf_range(-0.2, 0.25) * size.y, size.z * 0.5 + 0.07)
				windows.add_window(here * Transform3D(Basis(), at), Vector2(0.9, 0.8), MapWindows.Room.ANY, 1.0, Color.TRANSPARENT, Vector2i(2, 2), 1.0)
			up += size.y
		if _random.randf() < 0.4:
			_scrap.pipe(foot + Vector3.UP * up, foot + Vector3.UP * (up + _random.randf_range(3.0, 9.0)), 0.3, PIPE_COLORS[_random.randi() % 4], 7)
