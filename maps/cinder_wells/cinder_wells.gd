class_name CinderWellsMap
extends UndercityMap
## A salvage town at a crossroads in the desert, and the wide plains around it. The same people as in
## the undercity build here, with the same scrap, so this map borrows its homes, stalls and props.
## The city they left stands on the horizon to the north, on its great steel plate.

const MOTORCYCLE: String = "res://vehicles/motorcycle/motorcycle.tscn"
const GROUND: Shader = preload("res://maps/cinder_wells/desert_ground.gdshader")
const PLASTER: Array[Color] = [Color("c99a6c"), Color("b98460"), Color("d6b489"), Color("a8745a"), Color("c4a684")]
const TIMBER := Color("5c4433")
const SAGE: Array[Color] = [Color("7c8255"), Color("6c7a50"), Color("8f8a58")]
const CITY := Vector3(-150.0, 0.0, -1080.0)
const CHUNK: int = 34 # Squares along each side of a piece of ground.

## Dust blowing over the ground around the player.
@export_range(0.0, 2.0, 0.1) var blowing_dust: float = 1.0

var _land: CinderWellsLand
var _walls := ScrapBuilder.new() # Plaster, which needs a material of its own.
var _bone_look: ShaderMaterial
var _dust: Array[GPUParticles3D] = []
var _devils: Array[GPUParticles3D] = []
var _time: float = 0.0


func _make_land() -> MapLand:
	_land = CinderWellsLand.new(map_seed)
	return _land


func _build_landmarks() -> void:
	_random.seed = map_seed
	_add_looks(_scrap)
	_walls.add_look("paint", PaintKit.paint(Color.WHITE, PaintKit.Surface.STONE))
	_model_props()
	_model_desert_props()
	_build_town()
	for ramp in CinderWellsLand.RAMPS: # Nothing may grow or lie where riders take off and land.
		for step in 10:
			var spot := Vector2(ramp.x, ramp.y) + Vector2(-sin(ramp.z), -cos(ramp.z)) * (step * 10.0 - 50.0)
			terrain.keep_clear(spot, 9.0, 6.0)
	_build_roads()
	_build_rocks()
	_build_titan(Vector2(CinderWellsLand.TITAN.x, CinderWellsLand.TITAN.z), CinderWellsLand.TITAN.y)
	_build_airship(Vector2(128.0, 52.0), 0.7)
	_build_pipeline()
	_build_fuel_stop(Vector2(_land.road_x(196.0) - 13.0, 196.0))
	_build_railway()
	_build_machines()
	_scatter_desert()
	_build_city()
	for builder: ScrapBuilder in [_scrap, _walls]:
		builder.finish(self)
	_build_dust()
	_build_probe()
	_park_motorcycle()


func _process(delta: float) -> void:
	super(delta)
	_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for dust in _dust:
		dust.global_position = Vector3(camera.global_position.x, camera.global_position.y - 1.0, camera.global_position.z)
	for index in _devils.size():
		var turn := _time * 0.018 + index * 2.4
		var spot := Vector2(cos(turn) * (150.0 + index * 45.0), sin(turn * 1.3 + index) * (170.0 + index * 20.0))
		_devils[index].position = terrain.ground(spot)


## The ground in pieces, so that what is behind the camera is not drawn. Several threads share the work.
func _build_ground() -> void:
	_shore.lay(terrain)
	var step := CinderWellsLand.STEP
	var count := terrain.size_x / step
	var pieces := count / CHUNK
	var heights := PackedFloat32Array()
	var rows: Array[PackedFloat32Array] = []
	rows.resize(count + 1)
	var measure := func(row: int) -> void:
		var line := PackedFloat32Array()
		for column in count + 1:
			line.append(terrain.height_at(column * step - terrain.size_x * 0.5, row * step - terrain.size_z * 0.5))
		rows[row] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, count + 1, -1, true))
	for row in rows:
		heights.append_array(row)
	var meshes: Array[ArrayMesh] = []
	meshes.resize(pieces * pieces)
	var shape_piece := func(index: int) -> void:
		meshes[index] = _ground_piece(heights, count, Vector2i(index % pieces, index / pieces) * CHUNK)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(shape_piece, meshes.size(), -1, true))
	var look := PaintKit.material(GROUND, {
		&"surfaces": PaintKit.SURFACES, &"bumps": PaintKit.BUMPS,
		&"rim_amount": 0.12, &"surface_kind": ground_surface, &"blends_ground": true, &"earth_color": colors.earth_color, &"bank_kind": bank_surface})
	var body := StaticBody3D.new()
	body.name = "Ground"
	for mesh in meshes:
		PaintKit.add_mesh(body, mesh, look).layers = WaterMirror.UNREFLECTED
	# The shape's points are always a metre apart, so it is measured small and then scaled up.
	var shape := HeightMapShape3D.new()
	shape.map_width = count + 1
	shape.map_depth = count + 1
	for index in heights.size():
		heights[index] /= step
	shape.map_data = heights
	PaintKit.add_shape(body, shape, Transform3D(Basis.from_scale(Vector3.ONE * step), Vector3.ZERO))
	add_child(body)
	PaintKit.add_mesh(self, terrain.build_far_mesh(colors), look)


func _ground_piece(heights: PackedFloat32Array, count: int, corner: Vector2i) -> ArrayMesh:
	var step := CinderWellsLand.STEP
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tones := PackedColorArray()
	var soft := PackedVector2Array()
	var hard := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in range(corner.y, corner.y + CHUNK + 1):
		for column in range(corner.x, corner.x + CHUNK + 1):
			var index := row * (count + 1) + column
			var normal := Vector3(
				heights[index - 1 if column > 0 else index] - heights[index + 1 if column < count else index], 2.0 * step,
				heights[index - count - 1 if row > 0 else index] - heights[index + count + 1 if row < count else index]).normalized()
			var x := column * step - terrain.size_x * 0.5
			var z := row * step - terrain.size_z * 0.5
			points.append(Vector3(x, heights[index], z))
			normals.append(normal)
			var tone := terrain.color_at(x, z, heights[index], normal.y, colors).srgb_to_linear()
			tone.a = 1.0 - terrain.loose_at(x, z)
			tones.append(tone)
			var mix := terrain.ground_mix(x, z, normal.y)
			soft.append(Vector2(mix.x, mix.y))
			hard.append(Vector2(mix.z, terrain.clay_at(x, z)))
			if row < corner.y + CHUNK and column < corner.x + CHUNK:
				var here := (row - corner.y) * (CHUNK + 1) + column - corner.x
				indices.append_array([here, here + 1, here + CHUNK + 1, here + 1, here + CHUNK + 2, here + CHUNK + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tones
	arrays[Mesh.ARRAY_TEX_UV] = soft
	arrays[Mesh.ARRAY_TEX_UV2] = hard
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## No walls here: an unseen fence stands on top of the rim.
func _lay_cliffs(_cliffs: MapCliffs) -> void:
	add_fence(terrain.trace(terrain.edge_distance, 0.975, 8.0)[0])


# --- Things that repeat ---

func _model_desert_props() -> void:
	var tool := ScrapBuilder.new()
	tool.whole = true
	tool.stuff = Vector2(0.0, 0.9)
	# A ribbed cactus with two raised arms, 3.4 m tall.
	var up := Vector3.UP
	tool.pipe(up * -0.3, up * 2.9, 0.23, Color.WHITE, 9, "paint", 0.2)
	tool.pipe(up * 2.9, up * 3.2, 0.2, Color.WHITE, 9, "paint", 0.05)
	for arm: Array in [[1.0, 1.15, 1.1], [-1.0, 1.65, 0.75]]:
		var side: float = arm[0]
		var elbow := Vector3(side * 0.62, float(arm[1]) + 0.14, 0.0)
		tool.pipe(Vector3(0.0, arm[1], 0.0), elbow, 0.13, Color(0.94, 0.94, 0.94), 7)
		tool.pipe(elbow - up * 0.07, elbow + up * float(arm[2]), 0.14, Color(0.97, 0.97, 0.97), 8, "paint", 0.12)
		tool.pipe(elbow + up * float(arm[2]), elbow + up * (float(arm[2]) + 0.18), 0.12, Color.WHITE, 8, "paint", 0.03)
	_scrap.make_prop("cactus", tool.take_mesh(), 320.0)
	# A dead, wind-bent tree.
	for limb: Array in [[Vector3(0, -0.3, 0), Vector3(0.25, 1.5, 0.1), 0.16, 0.11], [Vector3(0.25, 1.5, 0.1), Vector3(0.9, 2.7, 0.0), 0.11, 0.05],
			[Vector3(0.25, 1.5, 0.1), Vector3(-0.5, 2.5, 0.4), 0.08, 0.03], [Vector3(0.6, 2.15, 0.05), Vector3(1.5, 2.5, -0.4), 0.06, 0.02],
			[Vector3(0.9, 2.7, 0.0), Vector3(1.1, 3.5, 0.3), 0.05, 0.015], [Vector3(-0.2, 2.1, 0.28), Vector3(-0.5, 2.9, -0.1), 0.04, 0.012],
			[Vector3(0.9, 2.7, 0.0), Vector3(1.6, 3.2, -0.1), 0.04, 0.012]]:
		tool.pipe(limb[0], limb[1], limb[2], Color.WHITE, 7, "paint", limb[3])
	_scrap.make_prop("deadwood", tool.take_mesh(), 260.0)
	# A stiff tuft of thorns.
	for twig in 13:
		var way := Vector3(cos(twig * 2.4), 0.55 + (twig % 4) * 0.35, sin(twig * 2.4)).normalized()
		tool.pipe(Vector3.ZERO, way * (0.35 + (twig % 3) * 0.13), 0.014, Color.WHITE.darkened(twig % 3 * 0.12), 3, "paint", 0.003)
	_scrap.make_prop("thorn", tool.take_mesh(), 85.0)
	# A flat stone.
	tool.pipe(up * -0.05, up * 0.07, 0.2, Color.WHITE, 6, "paint", 0.13)
	_scrap.make_prop("stone", tool.take_mesh(), 70.0)
	# A post with a crossbar and two glass cups, for the wires along the roads.
	tool.stuff = ScrapBuilder.WOOD
	tool.pipe(up * -0.5, up * 7.2, 0.13, Color.WHITE, 7, "paint", 0.09)
	tool.box(Transform3D(Basis(), up * 6.6), Vector3(1.9, 0.13, 0.12), Color(0.9, 0.9, 0.9))
	for cup: float in [-0.8, 0.8]:
		tool.pipe(Vector3(cup, 6.66, 0.0), Vector3(cup, 6.86, 0.0), 0.055, Color(0.5, 0.75, 0.7), 6)
	_scrap.make_prop("wirepost", tool.take_mesh(), 420.0)


# --- The town ---

func _build_town() -> void:
	# The main street.
	for side: float in [-1.0, 1.0]:
		var z := 52.0
		while z > -50.0:
			var wide := _random.randf_range(5.0, 8.0)
			var middle := z - wide * 0.5
			if absf(middle) > 15.0:
				var deep := _random.randf_range(4.6, 6.4)
				var x := _land.road_x(middle) + side * (_random.randf_range(5.4, 6.6) + deep * 0.5)
				if _random.randf() < 0.62:
					_adobe(Vector2(x, middle), -side * PI * 0.5, wide, deep, 1 if _random.randf() < 0.6 else 2)
				else:
					_home(x, middle, side, wide * 0.85, deep * 0.85, 1 if _random.randf() < 0.6 else 2)
			z -= wide + _random.randf_range(0.5, 2.6)
	# Looser rows behind it, facing every way.
	for count in 46:
		var angle := _random.randf() * TAU
		var spot := Vector2(cos(angle), sin(angle)) * _random.randf_range(22.0, 55.0)
		if _land.from_road(spot.x, spot.y) < 17.0 or not terrain.is_clear(spot, MapLand.Growth.TREE):
			continue
		if _random.randf() < 0.55:
			_adobe(spot, _random.randi_range(0, 3) * PI * 0.5 + _random.randf_range(-0.3, 0.3), _random.randf_range(4.5, 7.5), _random.randf_range(4.0, 6.0), 1 if _random.randf() < 0.75 else 2)
		else:
			_home(spot.x, spot.y, 1.0 if _random.randf() < 0.5 else -1.0, _random.randf_range(4.0, 6.0), _random.randf_range(3.6, 4.8), 1)
	_water_tower(Vector2(-13.5, -7.5))
	_well(Vector2(6.5, 6.5))
	_stall(Vector2(-8.0, 8.5), 0.5)
	_stall(Vector2(10.0, -9.5), -0.6)
	_stall(Vector2(-6.5, 1.0), 1.2)
	_console(Vector2(4.8, -11.0))
	_radio_mast(Vector2(-31.0, 21.0))
	add_light(MapLights.Kind.CAMPFIRE, Vector2(0.5, 11.0))
	for fire: Vector2 in [Vector2(3.4, 41.0), Vector2(-3.6, -29.0), Vector2(26.0, -20.0)]:
		_barrel_fire(Vector2(fire.x + (_land.road_x(fire.y) if absf(fire.x) < 6.0 else 0.0), fire.y))
	for lamp: Vector2 in [Vector2(-4.4, 55.0), Vector2(4.4, 30.0), Vector2(-4.4, 20.0), Vector2(4.4, -19.0), Vector2(-4.4, -40.0), Vector2(4.4, -54.0)]:
		add_light(MapLights.Kind.LANTERN, Vector2(_land.road_x(lamp.y) + lamp.x, lamp.y), 0.0 if lamp.x < 0.0 else 180.0)
	for lamp: Vector2 in [Vector2(29.0, 5.6), Vector2(48.0, -5.6)]:
		add_light(MapLights.Kind.LANTERN, lamp, 90.0 if lamp.y > 0.0 else -90.0)
	_town_gate(59.0, "CINDER WELLS")
	_town_gate(-59.0, "SALT ROAD")
	# Wires, bulbs, washing and shade cloths over the street.
	var z := 50.0
	while z > -52.0:
		var x := _land.road_x(z)
		var half := 13.0 if absf(z) < 13.0 else 6.2
		var from := Vector3(x - half, _random.randf_range(3.9, 5.2), z)
		var to := Vector3(x + half, _random.randf_range(3.9, 5.2), z + _random.randf_range(-3.0, 3.0))
		var sag := _random.randf_range(0.3, 0.8)
		var use := _random.randf()
		if use < 0.42:
			_scrap.cable(from, to, sag, DARK, 0.016)
			for bulb in range(1, 8):
				var place := _along(from, to, sag, bulb / 8.0) - Vector3.UP * 0.1
				_scrap.pipe(place + Vector3.UP * 0.1, place + Vector3.UP * 0.03, 0.03, DARK, 6)
				_scrap.pipe(place + Vector3.UP * 0.03, place - Vector3.UP * 0.07, 0.045, Color.WHITE, 7, "bulb", 0.03)
			_lamp_light(_along(from, to, sag, 0.5) - Vector3.UP * 0.3, 1.4, 8.0)
		elif use < 0.72 and absf(z) > 13.0: # Shade over the street, as in every hot town.
			var cloth_wide := _random.randf_range(1.8, 3.4)
			_scrap.cloth([from, to, to + Vector3(0.0, 0.2, -cloth_wide), from + Vector3(0.0, -0.2, -cloth_wide)], 0.7, _pick(CLOTHS).lightened(0.25))
		elif use < 0.9:
			_scrap.cable(from, to, sag, DARK, 0.016)
			for piece in _random.randi_range(3, 6):
				var share := 0.12 + piece * 0.13
				var one := _along(from, to, sag, share)
				var two := _along(from, to, sag, share + 0.08)
				var drop := Vector3.DOWN * _random.randf_range(0.5, 1.0)
				_scrap.cloth([one, two, two + drop, one + drop], 0.02, _pick(CLOTHS).lightened(_random.randf() * 0.3))
		z -= _random.randf_range(4.0, 7.5)
	for heap in 60: # Things people keep in front of their houses.
		var along := _random.randf_range(-52.0, 52.0)
		if absf(along) > 13.0:
			_clutter(Vector2(_land.road_x(along) + (1.0 if heap % 2 == 0 else -1.0) * _random.randf_range(4.3, 5.4), along))
	for heap in 70:
		var angle := _random.randf() * TAU
		_clutter(Vector2(cos(angle), sin(angle)) * _random.randf_range(9.0, 58.0))
	for piece in int(900 * litter):
		var angle := _random.randf() * TAU
		var spot := Vector2(cos(angle), sin(angle)) * sqrt(_random.randf()) * 66.0
		if _land.from_road(spot.x, spot.y) > 3.0:
			_loose(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * _random.randf_range(0.5, 1.0)), terrain.ground(spot)))


## Boards, drums and heaps keep off the roads here, and away from doors.
func _clutter(spot: Vector2) -> void:
	if _land.from_road(spot.x, spot.y) < 4.2 or not terrain.can_stand(spot.x, spot.y):
		return
	var foot := terrain.ground(spot)
	var turn := Basis(Vector3.UP, _random.randf() * TAU)
	match _random.randi() % 4:
		0:
			for drum in _random.randi_range(1, 3):
				_scrap.put("drum", Transform3D(turn, foot + turn * Vector3(0.62 * (drum % 2), -0.05, 0.6 * (drum / 2))), _pick(RUST))
		1:
			for crate in _random.randi_range(1, 3):
				_scrap.put("crate", Transform3D(turn * Basis(Vector3.UP, crate * 0.35), foot + turn * Vector3(0.0 if crate != 1 else 0.85, 0.7 if crate == 2 else -0.03, 0.0)), _pick(BOARDS).lightened(0.15))
		2:
			for tire in _random.randi_range(2, 5):
				_scrap.put("tire", Transform3D(turn, foot + Vector3(_random.randf_range(-0.07, 0.07), tire * 0.215, _random.randf_range(-0.07, 0.07))), Color("38373c"))
		3:
			for piece in 12:
				_loose(Transform3D(Basis.from_euler(Vector3(_random.randf_range(-0.5, 0.5), _random.randf() * TAU, _random.randf_range(-0.5, 0.5))),
						foot + Vector3(_random.randfn(0.0, 0.45), _random.randf() * 0.25, _random.randfn(0.0, 0.45))))
			return
	_scrap.wall(Transform3D(turn, foot + Vector3.UP * 0.4), Vector3(0.85, 1.0, 0.85))


## A plaster house with a flat roof, thick uneven walls and roof beams that poke out, patched with scrap.
func _adobe(spot: Vector2, turn: float, wide: float, deep: float, floors: int) -> void:
	var foot := terrain.ground(spot)
	foot.y -= 0.1
	terrain.keep_clear(spot, maxf(wide, deep) * 0.5 + 3.6, 4.0)
	var base := Transform3D(Basis(Vector3.UP, turn + _random.randf_range(-0.04, 0.04)), foot)
	var paint := _pick(PLASTER).darkened(_random.randf() * 0.12)
	var up := 0.0
	var w := wide
	var d := deep
	var shift := 0.0
	for level in floors:
		var tall := _random.randf_range(2.9, 3.4)
		var here := base * Transform3D(Basis(), Vector3(shift, up, -(deep - d) * 0.5))
		_walls.box(here * Transform3D(Basis(), Vector3(0.0, tall * 0.5, 0.0)), Vector3(w, tall, d), paint)
		_walls.box(here * Transform3D(Basis(), Vector3(0.0, 0.22, 0.0)), Vector3(w + 0.22, 0.45, d + 0.22), paint.darkened(0.22))
		for wall in 4: # A low wall around the roof, worn down in places.
			var length := w if wall % 2 == 0 else d
			var face := (d if wall % 2 == 0 else w) * 0.5
			var x := -length * 0.5
			while x < length * 0.5 - 0.1:
				var piece := minf(_random.randf_range(0.8, 1.8), length * 0.5 - x)
				var rise := _random.randf_range(0.28, 0.5)
				_walls.box(here * Transform3D(Basis(Vector3.UP, wall * PI * 0.5), Vector3.ZERO) * Transform3D(Basis(), Vector3(x + piece * 0.5, tall + rise * 0.5 - 0.02, face - 0.13)), Vector3(piece, rise, 0.3), paint.lightened(0.05))
				x += piece
		for beam in int(w / 0.95):
			var x := (beam + 0.5) * 0.95 - int(w / 0.95) * 0.475
			_scrap.stuff = ScrapBuilder.WOOD
			_scrap.pipe(here * Vector3(x, tall - 0.28, d * 0.5 - 0.1), here * Vector3(x, tall - 0.3, d * 0.5 + _random.randf_range(0.28, 0.45)), 0.075, TIMBER, 7)
			_scrap.stuff = ScrapBuilder.METAL
		_adobe_front(here, w, tall, d, level, paint)
		for side: float in [-1.0, 1.0]: # Windows in the side walls.
			if _random.randf() < 0.6:
				_deep_window(here * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * w * 0.5, 1.6, _random.randf_range(-0.2, 0.2) * d)), paint)
		if _random.randf() < 0.45: # Tin over a hole in the plaster.
			_scrap.sheet(here * Transform3D(Basis(Vector3.BACK, _random.randf_range(-0.2, 0.2)), Vector3(_random.randf_range(-0.35, 0.35) * w, tall * 0.8, d * 0.5 + 0.07)), 0.9, 0.7, _pick(RUST))
		up += tall
		if level < floors - 1:
			# Steps up the outside, to the roof of the lower floor.
			for step in 9:
				_walls.box(base * Transform3D(Basis(), Vector3(-wide * 0.5 - 0.5, (step + 1) * tall / 18.0, deep * 0.5 - 0.3 - step * 0.4)), Vector3(1.0, (step + 1) * tall / 9.0, 0.42), paint.darkened(0.08))
			shift = _random.randf_range(0.05, 0.16) * wide
			w *= 0.62
			d *= 0.8
	_scrap.wall(base * Transform3D(Basis(), Vector3(0.0, up * 0.5, 0.0)), Vector3(wide, up + 0.8, deep))
	var top := base * Transform3D(Basis(), Vector3(shift, up, 0.0))
	match _random.randi() % 5:
		0:
			_scrap.put("drum", top * Transform3D(Basis(), Vector3(0.4, 0.0, -0.3)), _pick(RUST))
		1: # A dish pointed at the city.
			var hub := top * Vector3(0.0, 1.3, 0.0)
			_scrap.pipe(top * Vector3.ZERO, hub, 0.04, DARK, 6)
			_scrap.pipe(hub, hub + Vector3(-0.1, 0.12, -0.28), 0.12, Color("a9a294"), 14, "paint", 0.62)
		2: # A room of poles and cloth on the roof.
			var corners: Array[Vector3] = []
			for post: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var place := top * Vector3(post.x * w * 0.36, 0.0, post.y * d * 0.34)
				_pole(place, place + Vector3.UP * 2.0)
				corners.append(place + Vector3.UP * _random.randf_range(1.75, 2.0))
			_scrap.cloth(corners, 0.3, _pick(CLOTHS).lightened(0.2))
		3:
			_scrap.pipe(top * Vector3(0.3, 0.0, 0.0), top * Vector3(0.42, 2.9, 0.0), 0.022, DARK, 4)
			for bar in 4:
				_scrap.pipe(top * Vector3(-0.15 + bar * 0.05, 1.9 + bar * 0.25, 0.0), top * Vector3(0.95 - bar * 0.06, 1.9 + bar * 0.25, 0.0), 0.012, DARK, 4)


func _adobe_front(here: Transform3D, w: float, tall: float, d: float, level: int, paint: Color) -> void:
	var door := _random.randf_range(-0.26, 0.26) * w
	var face := d * 0.5
	_scrap.stuff = ScrapBuilder.WOOD
	# A dark, deep doorway under a heavy beam.
	_scrap.box(here * Transform3D(Basis(), Vector3(door, 1.05, face)), Vector3(1.05, 2.1, 0.06), Color("1c1614"))
	_scrap.box(here * Transform3D(Basis(), Vector3(door, 2.2, face + 0.06)), Vector3(1.6, 0.2, 0.22), TIMBER)
	for side: float in [-0.58, 0.58]:
		_scrap.box(here * Transform3D(Basis(), Vector3(door + side, 1.05, face + 0.05)), Vector3(0.12, 2.1, 0.16), TIMBER.darkened(0.1))
	_scrap.stuff = ScrapBuilder.METAL
	if _random.randf() < 0.5:
		var top := here * Vector3(door - 0.5, 2.06, face + 0.07)
		var end := here * Vector3(door + 0.5, 2.06, face + 0.07)
		_scrap.cloth([top, end, end - Vector3.UP * 1.85, top - Vector3.UP * 1.8], 0.04, _pick(CLOTHS).lightened(0.1))
	else:
		_scrap.planks(here * Transform3D(Basis(), Vector3(door, 1.02, face + 0.06)), 0.98, 2.0, _pick(BOARDS), _random)
	for side: float in [-1.0, 1.0]:
		var x := door + side * _random.randf_range(1.45, 1.8)
		if absf(x) < w * 0.5 - 0.6:
			_deep_window(here * Transform3D(Basis(), Vector3(x, 1.6, face)), paint)
	if level == 0 and _random.randf() < 0.55: # Shade along the front.
		var out := _random.randf_range(1.6, 2.4)
		var corners: Array[Vector3] = [here * Vector3(-w * 0.46, 2.75, face), here * Vector3(w * 0.46, 2.75, face), here * Vector3(w * 0.46, 2.35, face + out), here * Vector3(-w * 0.46, 2.35, face + out)]
		if _random.randf() < 0.5:
			_scrap.cloth(corners, 0.18, _pick(CLOTHS).lightened(0.2))
		else:
			var middle := (corners[0] + corners[2]) * 0.5
			_scrap.sheet(Transform3D(here.basis * Basis(Vector3.RIGHT, -PI * 0.5 + 0.2), middle), w * 0.94, out * 1.05, _pick(RUST))
		for post in [2, 3]:
			_pole(Vector3(corners[post].x, here.origin.y - 0.2, corners[post].z), corners[post] + Vector3.UP * 0.08)


## `place` lies on the wall, facing out.
func _deep_window(place: Transform3D, paint: Color) -> void:
	var size := Vector2(_random.randf_range(0.65, 0.95), _random.randf_range(0.75, 1.0))
	windows.add_window(place.translated_local(Vector3.BACK * 0.03), size)
	_walls.box(place * Transform3D(Basis(), Vector3(0.0, -size.y * 0.5 - 0.12, 0.08)), Vector3(size.x + 0.4, 0.12, 0.28), paint.lightened(0.08))
	if _random.randf() < 0.4: # Shutters, faded by the sun.
		var color: Color = [Color("5f7f80"), Color("7a8a62"), Color("93604a")][_random.randi() % 3]
		for side: float in [-1.0, 1.0]:
			_scrap.planks(place * Transform3D(Basis(Vector3.UP, side * -0.25), Vector3(side * (size.x * 0.75 + 0.1), 0.0, 0.1)), size.x * 0.5, size.y + 0.1, color, _random)


## The tallest thing in town: a banded tank on braced legs, with a ladder and a dripping spout.
func _water_tower(spot: Vector2) -> void:
	var foot := terrain.ground(spot)
	terrain.keep_clear(spot, 7.0, 4.0)
	var legs: Array[Vector3] = []
	for corner in 4:
		var way := Vector3(1.0 if corner in [0, 3] else -1.0, 0.0, 1.0 if corner < 2 else -1.0)
		legs.append(foot + way * 2.5)
		_scrap.pipe(foot + way * 2.5 - Vector3.UP * 0.5, foot + way * 1.75 + Vector3.UP * 9.0, 0.16, STEEL, 8)
	for corner in 4:
		var next := (corner + 1) % 4
		for band in 3:
			var low := lerpf(0.0, 1.0, band / 3.0)
			var high := (band + 1) / 3.0
			var a := legs[corner].lerp(foot + (legs[corner] - foot) * 0.7 + Vector3.UP * 9.0, low)
			var b := legs[next].lerp(foot + (legs[next] - foot) * 0.7 + Vector3.UP * 9.0, high)
			var c := legs[next].lerp(foot + (legs[next] - foot) * 0.7 + Vector3.UP * 9.0, low)
			var e := legs[corner].lerp(foot + (legs[corner] - foot) * 0.7 + Vector3.UP * 9.0, high)
			_scrap.pipe(a, b, 0.045, STEEL.darkened(0.2), 5)
			_scrap.pipe(c, e, 0.045, STEEL.darkened(0.2), 5)
			_scrap.pipe(e, b, 0.07, STEEL, 6)
	var tank := foot + Vector3.UP * 9.0
	_scrap.stuff = ScrapBuilder.WOOD
	_scrap.pipe(tank, tank + Vector3.UP * 0.25, 3.2, BOARDS[0], 20)
	_scrap.stuff = ScrapBuilder.METAL
	_scrap.pipe(tank + Vector3.UP * 0.25, tank + Vector3.UP * 4.2, 2.6, Color("8a5f48"), 24)
	_scrap.pipe(tank + Vector3.UP * 4.2, tank + Vector3.UP * 5.4, 2.85, Color("6a4a3c"), 24, "paint", 0.2)
	for band: float in [0.5, 1.7, 2.9, 4.0]:
		_scrap.pipe(tank + Vector3.UP * band, tank + Vector3.UP * (band + 0.12), 2.68, DARK, 24)
	_scrap.pipe(tank + Vector3(0.0, 0.2, 2.4), tank + Vector3(0.0, -6.3, 2.4), 0.12, BRASS, 8)
	_ladder(foot + Vector3(2.9, 0.0, 0.0), tank + Vector3(2.9, 4.0, 0.0), Vector3.BACK)
	_drips(tank + Vector3(0.0, -6.3, 2.4))
	for leg in legs:
		_scrap.wall(Transform3D(Basis(), leg + Vector3.UP * 2.0), Vector3(0.45, 5.0, 0.45))
	_scrap.box(Transform3D(Basis(), foot + Vector3(0.0, 0.3, 2.4)), Vector3(2.2, 0.7, 1.1), Color("56696a"))
	_scrap.wall(Transform3D(Basis(), foot + Vector3(0.0, 0.3, 2.4)), Vector3(2.2, 0.9, 1.1))
	_halo(tank + Vector3.UP * 5.6, RED, 1.6, 0.1)
	_scrap.pipe(tank + Vector3.UP * 5.3, tank + Vector3.UP * 5.6, 0.09, Color.WHITE, 8, "red")


func _well(spot: Vector2) -> void:
	var foot := terrain.ground(spot)
	terrain.keep_clear(spot, 5.0, 3.0)
	for stone in 14:
		var turn := Basis(Vector3.UP, -stone * TAU / 14.0)
		for course in 3:
			_walls.box(Transform3D(turn, foot + turn * Vector3(1.35, course * 0.3 + 0.1, 0.0)), Vector3(0.42, 0.28, 0.6), PLASTER[(stone + course) % 5].darkened(0.25))
	_scrap.pipe(foot + Vector3.UP * 0.2, foot + Vector3.UP * 0.25, 1.2, Color("15120f"), 14)
	for side: float in [-1.0, 1.0]:
		_pole(foot + Vector3(side * 1.4, -0.2, 0.0), foot + Vector3(side * 1.4, 2.6, 0.0))
	_scrap.pipe(foot + Vector3(-1.5, 2.3, 0.0), foot + Vector3(1.7, 2.3, 0.0), 0.09, TIMBER, 8)
	_scrap.pipe(foot + Vector3(0.0, 2.3, 0.0), foot + Vector3(0.0, 1.15, 0.0), 0.02, Color("a08a60"), 5)
	_scrap.pipe(foot + Vector3(0.0, 0.85, 0.0), foot + Vector3(0.0, 1.15, 0.0), 0.15, Color("7a6248"), 10, "paint", 0.18)
	_scrap.wall(Transform3D(Basis(), foot + Vector3.UP * 0.5), Vector3(2.7, 1.2, 2.7))


## A lattice mast with loop aerials: the town's one link to the world.
func _radio_mast(spot: Vector2) -> void:
	var foot := terrain.ground(spot)
	terrain.keep_clear(spot, 5.0, 3.0)
	for level in 11:
		for corner in 3:
			var one := Vector3(cos(corner * TAU / 3.0), 0.0, sin(corner * TAU / 3.0)) * (1.1 - level * 0.085)
			var two := Vector3(cos((corner + 1) * TAU / 3.0), 0.0, sin((corner + 1) * TAU / 3.0)) * (1.1 - (level + 1) * 0.085)
			var above := Vector3(cos(corner * TAU / 3.0), 0.0, sin(corner * TAU / 3.0)) * (1.1 - (level + 1) * 0.085)
			var low := foot + Vector3.UP * level * 2.0
			_scrap.pipe(low + one, low + above + Vector3.UP * 2.0, 0.05, RUST[1], 5)
			_scrap.pipe(low + one, low + two + Vector3.UP * 2.0, 0.028, RUST[1], 4)
			_scrap.pipe(low + above + Vector3.UP * 2.0, low + two + Vector3.UP * 2.0, 0.028, RUST[1], 4)
	var top := foot + Vector3.UP * 22.0
	for part in 16:
		var a := Vector3(cos(part * TAU / 16.0), sin(part * TAU / 16.0), 0.0) * 1.3
		var b := Vector3(cos((part + 1) * TAU / 16.0), sin((part + 1) * TAU / 16.0), 0.0) * 1.3
		_scrap.pipe(top + a + Vector3.UP * 1.3, top + b + Vector3.UP * 1.3, 0.045, BRASS, 5)
	_scrap.pipe(top, top + Vector3.UP * 5.0, 0.03, DARK, 5)
	_scrap.pipe(top + Vector3.UP * 5.0, top + Vector3.UP * 5.2, 0.09, Color.WHITE, 8, "red")
	_halo(top + Vector3.UP * 5.1, RED, 2.0, 0.12)
	for guy in 3:
		var out := Vector3(cos(guy * TAU / 3.0 + 0.5), 0.0, sin(guy * TAU / 3.0 + 0.5)) * 9.0
		_scrap.cable(foot + Vector3.UP * 17.0, terrain.ground(spot + Vector2(out.x, out.z)), 0.4, DARK, 0.015)
	_scrap.wall(Transform3D(Basis(), foot + Vector3.UP * 3.0), Vector3(1.8, 8.0, 1.8))


## Two scrap towers with a beam across, and the name on boards.
func _town_gate(z: float, title: String) -> void:
	var middle := terrain.ground(Vector2(_land.road_x(z), z))
	for side: float in [-1.0, 1.0]:
		var foot := terrain.ground(Vector2(middle.x + side * 5.6, z))
		for corner: Vector2 in [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]:
			_pole(foot + Vector3(corner.x, -0.4, corner.y), foot + Vector3(corner.x * 0.8, 7.2, corner.y * 0.8))
		for wall in 4:
			var turn := Basis(Vector3.UP, wall * PI * 0.5)
			for patch in 3:
				_scrap.sheet(Transform3D(turn * Basis(Vector3.BACK, _random.randf_range(-0.07, 0.07)), foot + turn * Vector3(0.0, 0.9 + patch * 1.7, 0.85)), 1.75, 1.8, _pick(RUST))
		_scrap.planks(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), foot + Vector3.UP * 5.9), 2.2, 2.2, _pick(BOARDS), _random)
		_scrap.sheet(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.15), foot + Vector3.UP * 7.5), 2.6, 2.5, _pick(RUST))
		_scrap.wall(Transform3D(Basis(), foot + Vector3.UP * 3.0), Vector3(1.9, 7.0, 1.9))
		# A crooked fence runs off from each tower.
		for post in 7:
			var spot := Vector2(foot.x + side * (2.2 + post * 2.3), z - signf(z) * post * post * 0.32)
			var at := terrain.ground(spot)
			_scrap.sheet(Transform3D(Basis(Vector3.UP, side * signf(z) * post * 0.09) * Basis(Vector3.BACK, _random.randf_range(-0.08, 0.08)), at + Vector3.UP * 1.0), 2.3, _random.randf_range(1.9, 2.8), _pick(RUST))
			_scrap.wall(Transform3D(Basis(), at + Vector3.UP), Vector3(2.4, 3.0, 0.6))
	_scrap.pipe(middle + Vector3(-5.6, 6.4, 0.0), middle + Vector3(5.6, 6.4, 0.0), 0.16, STEEL, 8)
	var wide := 0.42 * title.length() + 0.6
	_scrap.planks(Transform3D(Basis(Vector3.BACK, PI * 0.5), middle + Vector3(0.0, 5.5, 0.0)), 1.05, wide, Color("6a5640"), _random)
	for side: float in [-1.0, 1.0]:
		_scrap.cable(middle + Vector3(side * wide * 0.4, 6.4, 0.0), middle + Vector3(side * wide * 0.4, 5.9, 0.0), 0.0, DARK, 0.02)
		_letters(title, Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), middle + Vector3(0.0, 5.5, side * 0.05)), 0.0115)


func _letters(text: String, place: Transform3D, size: float) -> void:
	var letters := Label3D.new()
	letters.text = text
	letters.font_size = 64
	letters.outline_size = 0
	letters.pixel_size = size
	letters.modulate = Color("d9c9a0")
	letters.shaded = true
	letters.double_sided = false
	letters.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	letters.transform = place
	add_child(letters)


# --- The plains ---

func _build_roads() -> void:
	# Wires follow the roads.
	for road in 3:
		var before: Array[Vector3] = []
		var away := 72.0
		while away < 285.0:
			var spot: Vector2 = [Vector2(_land.road_x(away) + 7.5, away), Vector2(_land.road_x(-away) - 7.5, -away), Vector2(away, _land.road_z(away) - 7.5)][road]
			var turn := Basis(Vector3.UP, 0.0 if road < 2 else PI * 0.5) * Basis(Vector3.BACK, _random.randf_range(-0.05, 0.05))
			var foot := terrain.ground(spot)
			if terrain.can_stand(spot.x, spot.y) and _land.from_bed(spot.x, spot.y) > 9.0:
				_scrap.put("wirepost", Transform3D(turn, foot), Color("7a6350"))
				_scrap.wall(Transform3D(Basis(), foot + Vector3.UP * 1.5), Vector3(0.3, 4.0, 0.3))
				var cups: Array[Vector3] = [foot + turn * Vector3(-0.8, 6.84, 0.0), foot + turn * Vector3(0.8, 6.84, 0.0)]
				if not before.is_empty() and not (road == 1 and _random.randf() < 0.15):
					for wire in 2:
						_scrap.cable(before[wire], cups[wire], 0.9, DARK, 0.018)
				before = cups
			away += 26.0
	_bridge()


## A deck of plates and boards over the dry riverbed.
func _bridge() -> void:
	var z := -118.0
	for step in 20:
		z = _land.bed_z(_land.road_x(z))
	var half := CinderWellsLand.BANKS + 2.0
	var from := terrain.ground(Vector2(_land.road_x(z + half), z + half))
	var to := terrain.ground(Vector2(_land.road_x(z - half), z - half))
	var middle := (from + to) * 0.5
	var place := Transform3D(Basis.looking_at(to - from), middle + Vector3.UP * 0.04)
	var length := from.distance_to(to) + 1.0
	_scrap.wall(place * Transform3D(Basis(), Vector3(0.0, -0.15, 0.0)), Vector3(5.4, 0.36, length))
	_scrap.box(place * Transform3D(Basis(), Vector3(0.0, -0.18, 0.0)), Vector3(5.2, 0.24, length), DARK)
	var along := -length * 0.5
	while along < length * 0.5:
		var wide := _random.randf_range(0.5, 1.3)
		if _random.randf() < 0.6:
			_scrap.planks(place * Transform3D(Basis(Vector3.UP, _random.randf_range(-0.02, 0.02)) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, -0.03, along + wide * 0.5)), wide, 5.3, _pick(BOARDS), _random)
		else:
			_scrap.box(place * Transform3D(Basis(), Vector3(0.0, -0.04, along + wide * 0.5)), Vector3(5.2, 0.05, wide - 0.03), _pick(RUST))
		along += wide
	for side: float in [-1.0, 1.0]:
		_scrap.pipe(place * Vector3(side * 2.7, 1.0, -length * 0.5), place * Vector3(side * 2.7, 1.0, length * 0.5), 0.05, STEEL, 6)
		_scrap.wall(place * Transform3D(Basis(), Vector3(side * 2.75, 0.5, 0.0)), Vector3(0.12, 1.2, length))
		for post in 9:
			var at := place * Vector3(side * 2.7, 0.0, (post / 8.0 - 0.5) * length)
			_scrap.pipe(at - Vector3.UP * 0.4, at + Vector3.UP * 1.05, 0.06, STEEL, 6)
			_scrap.pipe(at - Vector3.UP * 0.2, Vector3(at.x, terrain.height_at(at.x, at.z) - 0.5, at.z), 0.14, TIMBER, 7)


func _build_rocks() -> void:
	var rocks := DesertRocks.new(map_seed)
	for mesa in CinderWellsLand.MESAS:
		rocks.mesa(self, terrain.ground(Vector2(mesa.x, mesa.y)), mesa.z, mesa.w, 104 if mesa.z > 25.0 else 72)
	var gap := Vector2(104.0, -92.0)
	terrain.keep_clear(gap, 24.0, 6.0)
	rocks.arch(self, Transform3D(Basis(Vector3.UP, 0.5), terrain.ground(gap)), 13.0, 14.0, 3.0)
	var second := Vector2(-204.0, -28.0)
	terrain.keep_clear(second, 18.0, 5.0)
	rocks.arch(self, Transform3D(Basis(Vector3.UP, -0.9), terrain.ground(second)), 8.5, 8.0, 1.9)
	# A crowd of thin spires.
	for count in 34:
		var spot := Vector2(-112.0, 148.0) + Vector2(_random.randfn(0.0, 19.0), _random.randfn(0.0, 17.0))
		if _land.is_open(spot, 1.0):
			var wide := _random.randf_range(0.8, 2.3)
			rocks.spire(self, terrain.ground(spot), wide, wide * _random.randf_range(3.0, 5.2))
			terrain.keep_clear(spot, wide * 2.0 + 2.6, wide + 1.0)
	# Boulders heaped along the rim, and mesas marching off beyond it.
	for count in 150:
		var way := Vector2.from_angle(_random.randf() * TAU)
		var spot := way * CinderWellsLand.RADIUS * _random.randf_range(0.93, 1.06)
		if _land.from_road(spot.x, spot.y) < 10.0:
			continue
		rocks.spire(self, terrain.ground(spot) - Vector3.UP * 0.6, _random.randf_range(1.2, 3.6), _random.randf_range(1.6, 4.6))
	for count in 30:
		var angle := count * TAU / 30.0 + _random.randf_range(-0.09, 0.09)
		var away := _random.randf_range(460.0, 1700.0)
		if absf(angle_difference(angle, atan2(CITY.z, CITY.x))) < 0.34:
			continue # Leave the city in view.
		var spot := Vector2.from_angle(angle) * away
		var size := _random.randf_range(0.6, 1.3) * lerpf(1.0, 2.6, away / 1700.0)
		rocks.mesa(self, terrain.ground(spot) - Vector3.UP * 6.0, 46.0 * size, 52.0 * size * _random.randf_range(0.7, 1.4), 56, false)


## The bones of something that was far too large to live here, sculpted in art/models/titan.
## It lies on its belly along the old riverbank, half swallowed by the sand. `turn` 0 points its head north.
func _build_titan(spot: Vector2, turn: float) -> void:
	for step in 9:
		terrain.keep_clear(spot + Vector2(0.0, step * 9.0 - 36.0).rotated(-turn), 15.0, 3.0)
	var pieces: Dictionary[String, Mesh] = {}
	var model := (load("res://maps/cinder_wells/models/titan.glb") as PackedScene).instantiate()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		pieces[String(part.name)] = part.mesh
	model.free()
	var base := Basis(Vector3.UP, turn)
	var middle := Vector3(spot.x, 0.0, spot.y)
	# Puts a bone at x, z along the body, `high` above the sand, turned by `lean` (in the body's directions).
	var lay := func(piece: String, x: float, high: float, z: float, lean: Basis, size: float = 1.0, mirrored: bool = false) -> void:
		var at := middle + base * Vector3(x, 0.0, z)
		at.y = terrain.height_at(at.x, at.z) + high
		var turned := base * lean * Basis.from_scale(Vector3(-size if mirrored else size, size, size))
		_lay_bone(pieces[piece], Transform3D(turned, at))
	# The skull rests on its chin and leans to one side. Its jaw has come away and lies beside it.
	lay.call("Skull", 0.6, -0.75, -27.0, Basis(Vector3.UP, 0.16) * Basis(Vector3.BACK, 0.13) * Basis(Vector3.RIGHT, 0.03), 1.12)
	lay.call("Jaw", -7.2, 0.35, -26.0, Basis(Vector3.UP, -0.5) * Basis(Vector3.BACK, -0.3), 1.12)
	# The back rises over the ribs, dips at the hips and trails off into the sand.
	var line: Array[Vector3] = []
	for step in 48:
		var z := -20.5 + step * 1.72
		var share := step / 47.0
		var high := 1.0 + 5.6 * pow(sin(clampf((share - 0.02) / 0.52, 0.0, 1.0) * PI), 0.75) if share < 0.54 else lerpf(1.3, -0.75, (share - 0.54) / 0.46)
		line.append(Vector3(sin(share * 5.0) * 1.1 + maxf(share - 0.6, 0.0) * maxf(share - 0.6, 0.0) * 46.0, high, z))
	for step in line.size() - 1:
		if step in [27, 33, 40, 41]:
			continue # Gone.
		var way := (line[step + 1] - line[maxi(step - 1, 0)]).normalized()
		var fallen := step in [4, 25, 30, 37]
		var along := Basis.looking_at(-way)
		along = along * Basis(Vector3.BACK, _random.randf_range(-0.09, 0.09) + (1.3 if fallen else 0.0)) * Basis(Vector3.UP, _random.randf_range(-0.05, 0.05))
		var size := 1.06 if step < 26 else lerpf(1.0, 0.42, (step - 26) / 21.0)
		if step < 5:
			size = lerpf(0.8, 1.05, step / 5.0)
		lay.call("Spine3" if step < 5 or step > 30 else ("Spine1" if step % 3 != 1 else "Spine2"), line[step].x + (2.2 if fallen else 0.0), minf(line[step].y, 0.25) if fallen else line[step].y, line[step].z, along, size)
	# Ribs, longest in the middle. Some have snapped, and a few have dropped into the sand.
	for rib in 10:
		var step := 6 + rib * 2
		var reach := 0.62 + 0.4 * sin((rib + 1.0) / 11.0 * PI)
		for side in 2:
			var right := side == 1
			var how := (rib * 7 + side * 5) % 11
			if how == 3:
				lay.call("Rib2", (7.5 if right else -7.5), 0.1, line[step].z + 1.2, Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5 + 0.12) , reach * 0.9, right)
				continue
			var lean := Basis(Vector3.UP, _random.randf_range(-0.09, 0.09)) * Basis(Vector3.BACK, (0.05 if right else -0.05) + _random.randf_range(-0.06, 0.06)) * Basis(Vector3.RIGHT, _random.randf_range(-0.05, 0.05))
			lay.call("Rib3" if how in [1, 6] else ("Rib1" if rib % 2 == 0 else "Rib2"), line[step].x + (0.25 if right else -0.25), line[step].y - 0.15, line[step].z, lean, reach, not right)
	# One arm reaches forward, claws dug in. The other has fallen apart.
	lay.call("Blade", 5.4, 1.9, -11.0, Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, -0.5) * Basis(Vector3.RIGHT, 0.35), 1.15)
	lay.call("Bone", 6.0, 1.5, -13.4, Basis(Vector3.UP, -0.75) * Basis(Vector3.RIGHT, -0.12), 1.1)
	lay.call("Bone", 9.6, 0.65, -16.6, Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, -0.06), 0.95)
	lay.call("Bone", 10.5, 0.5, -16.5, Basis(Vector3.UP, 0.04), 0.86)
	for finger in 4:
		var spread := 0.42 - finger * 0.27
		var from := Vector3(10.1, 0.0, -21.3) + Vector3((finger - 1.5) * 0.55, 0.0, 0.0)
		for joint in 3:
			lay.call("Finger", from.x, 0.42 - joint * 0.06, from.z, Basis(Vector3.UP, spread), 1.15 - joint * 0.14)
			from += Basis(Vector3.UP, spread) * Vector3(0.0, 0.0, -1.62 + joint * 0.16)
		lay.call("Claw", from.x, 0.2, from.z, Basis(Vector3.UP, spread), 0.95)
	lay.call("Blade", -6.6, 0.3, -9.0, Basis(Vector3.UP, 2.3) * Basis(Vector3.BACK, 1.3), 1.15)
	lay.call("Bone", -9.5, 0.3, -13.0, Basis(Vector3.UP, 1.1), 1.1)
	lay.call("Bone", -8.2, 0.12, -17.5, Basis(Vector3.UP, -0.4) * Basis(Vector3.BACK, 0.6), 0.9)
	lay.call("Claw", -11.4, 0.1, -19.0, Basis(Vector3.UP, 2.0) * Basis(Vector3.BACK, 1.4), 0.95)
	# Hips and hind legs.
	for side: float in [-1.0, 1.0]:
		lay.call("Blade", side * 2.0, 1.5, 24.0, Basis(Vector3.UP, side * 0.5 + PI) * Basis(Vector3.BACK, side * 0.7), 1.2)
		lay.call("Bone", side * 3.0, 0.9, 23.0, Basis(Vector3.UP, -side * 1.0) * Basis(Vector3.RIGHT, -0.1), 1.25)
		lay.call("Bone", side * 7.2, 0.3, 20.5, Basis(Vector3.UP, side * (1.9 + _random.randf() * 0.4)), 1.05)


## One bone, solid, with sand clinging to whatever lies near the ground.
func _lay_bone(piece: Mesh, place: Transform3D) -> void:
	var arrays := piece.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var shape := PackedVector3Array()
	var foot := terrain.height_at(place.origin.x, place.origin.z)
	var sand := terrain.color_at(place.origin.x, place.origin.z, foot, 1.0, colors).srgb_to_linear()
	var wide := piece.get_aabb().size.length() > 5.0
	for index in points.size():
		var at := place * points[index]
		var ground := foot
		if wide and at.y < foot + 3.0:
			ground = terrain.surface_at(at.x, at.z)
		var buried := 1.0 - smoothstep(0.02, 0.65, at.y - ground + terrain.detail_noise(at.x * 9.0, at.z * 9.0) * 0.6)
		var bleached := Color(tones[index].r * 1.38, tones[index].g * 1.28, tones[index].b * 1.08)
		tones[index] = bleached.lerp(sand, buried * 0.85)
	arrays[Mesh.ARRAY_COLOR] = tones
	arrays[Mesh.ARRAY_TANGENT] = null
	if place.basis.determinant() < 0.0: # A mirrored bone would be inside out.
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for index in points.size():
			points[index].x = -points[index].x
			normals[index].x = -normals[index].x
		for index in range(0, indices.size(), 3):
			var kept := indices[index]
			indices[index] = indices[index + 1]
			indices[index + 1] = kept
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		place.basis = place.basis * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _bone_look == null:
		_bone_look = PaintKit.material(PaintKit.PAINT, {&"surface_kind": PaintKit.Surface.BONE, &"surface_scale": 1.7, &"rim_amount": 0.3})
	var body := StaticBody3D.new()
	body.transform = Transform3D(place.basis.orthonormalized(), place.origin)
	var size := Basis.from_scale(place.basis.get_scale())
	PaintKit.add_mesh(body, mesh, _bone_look, Transform3D(size, Vector3.ZERO))
	for corner in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
		shape.append(size * points[corner])
	var solid := ConcavePolygonShape3D.new()
	solid.backface_collision = true
	solid.set_faces(shape)
	PaintKit.add_shape(body, solid)
	add_child(body)


## A cloth-skinned airship that came down long ago and broke its back.
func _build_airship(spot: Vector2, turn: float) -> void:
	terrain.keep_clear(spot, 32.0, 6.0)
	var foot := terrain.ground(spot)
	var sides := 14
	for half in 2:
		# The two halves lie at an angle, the front one nose down.
		var base := Transform3D(Basis(Vector3.UP, turn + half * 0.38) * Basis(Vector3.RIGHT, -0.07 if half == 0 else 0.1) * Basis(Vector3.BACK, 0.3 * half), foot + Vector3(0.0, 2.8, 0.0))
		var way := -1.0 if half == 0 else 1.0
		var before := PackedVector3Array()
		for ring in 8:
			var share := ring / 7.0
			var radius := 7.4 * sqrt(maxf(1.0 - pow(share, 2.3), 0.006))
			var row := PackedVector3Array()
			for side in sides:
				var angle := side * TAU / sides
				row.append(base * Vector3(cos(angle) * radius, sin(angle) * radius, way * (2.5 + share * 30.0)))
			for side in sides:
				var next := (side + 1) % sides
				_scrap.pipe(row[side], row[next], 0.11, STEEL.lightened(0.1), 5)
				if ring == 0:
					continue
				_scrap.pipe(before[side], row[side], 0.07, STEEL, 4)
				var high := maxf(row[side].y, before[next].y)
				if high > foot.y + 0.5 and _random.randf() < (0.62 if half == 1 else 0.45):
					var skin: Array[Vector3] = [before[side], before[next], row[next], row[side]]
					_scrap.cloth(skin, _random.randf_range(0.02, 0.35), Color("b8a07c").darkened(_random.randf() * 0.25))
			before = row
		for block in 5: # Keeps people and riders out of the ribs near the ground.
			_scrap.wall(base * Transform3D(Basis(), Vector3(0.0, -0.4, way * (6.0 + block * 5.6))), Vector3(12.0 - block * 2.0, 6.0, 5.6))
		if half == 0: # Tail fins.
			for fin in 4:
				var roll := Basis(Vector3.BACK, fin * PI * 0.5 + 0.4)
				_scrap.box(base * Transform3D(roll, roll * Vector3(0.0, 5.0, -29.5)), Vector3(0.25, 6.0, 5.0), Color("8a3d2c"))
	# The cabin, torn off, and an engine with bent blades.
	var cabin := Transform3D(Basis(Vector3.UP, turn + 0.9) * Basis(Vector3.BACK, 0.16), terrain.ground(spot + Vector2(13.0, 9.0)) + Vector3.UP * 1.0)
	_scrap.box(cabin, Vector3(3.0, 2.5, 8.5), Color("56696a"))
	_scrap.box(cabin * Transform3D(Basis(), Vector3(0.0, 1.35, 0.0)), Vector3(3.3, 0.2, 8.9), RUST[2])
	for window in 4:
		for side: float in [-1.0, 1.0]:
			windows.add_window(cabin * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * 1.53, 0.35, window * 1.9 - 2.85)), Vector2(1.1, 0.8), MapWindows.Room.EMPTY, 3.0)
	_scrap.wall(cabin, Vector3(3.2, 3.0, 8.8))
	var hub := terrain.ground(spot + Vector2(-9.0, 14.0)) + Vector3.UP * 1.2
	_scrap.pipe(hub, hub + Vector3(2.2, 0.3, 1.0), 0.9, RUST[4], 14, "paint", 0.7)
	for blade in 3:
		var out := Basis(Vector3.RIGHT, blade * TAU / 3.0 + 0.4) * Vector3(-0.1, 2.3, 0.0)
		_scrap.pipe(hub, hub + out, 0.16, BRASS, 6, "paint", 0.05)
	_scrap.wall(Transform3D(Basis(), hub), Vector3(2.0, 2.4, 2.0))


## Once it carried water to the town. Now it ends in midair.
func _build_pipeline() -> void:
	var before := Vector3.INF
	for post in 17:
		var x := 72.0 + post * 13.0
		var spot := Vector2(x, -44.0 - sin(x * 0.012) * 16.0)
		var foot := terrain.ground(spot)
		var top := foot + Vector3.UP * 4.3
		if post == 7 or post == 8: # Fallen in.
			if post == 7:
				var end := terrain.ground(spot + Vector2(7.0, 2.0)) + Vector3.UP * 0.7
				_scrap.pipe(before, end, 0.95, Color("7d5140"), 14)
				_scrap.wall(Transform3D(Basis(), end), Vector3(4.0, 2.0, 2.0))
			before = Vector3.INF
			continue
		for side: float in [-1.0, 1.0]:
			_scrap.pipe(foot + Vector3(0.0, -0.5, side * 1.7), top + Vector3(0.0, -0.6, side * 0.8), 0.14, STEEL, 7)
			_scrap.wall(Transform3D(Basis(), foot + Vector3(0.0, 1.5, side * 1.4)), Vector3(0.5, 4.0, 0.5))
		_scrap.box(Transform3D(Basis(), top - Vector3.UP * 0.95), Vector3(0.4, 0.25, 2.6), STEEL)
		_scrap.pipe(top - Vector3.RIGHT * 0.2, top + Vector3.RIGHT * 0.2, 1.12, BRASS.darkened(0.3), 14)
		if before != Vector3.INF:
			_scrap.pipe(before, top, 0.95, _pick([Color("7d5140"), Color("8a6a50"), Color("6a4a3c")]), 14)
		before = top


## A place to fill up, on the road south: a tin roof over two pumps, and a hut.
func _build_fuel_stop(spot: Vector2) -> void:
	var foot := terrain.ground(spot)
	terrain.keep_clear(spot, 15.0, 6.0)
	_adobe(spot + Vector2(-7.0, 0.0), PI * 0.5, 7.5, 5.0, 1)
	for post: Vector2 in [Vector2(-2.6, -4.0), Vector2(3.4, -4.0), Vector2(-2.6, 4.0), Vector2(3.4, 4.0)]:
		var at := terrain.ground(spot + post)
		_scrap.pipe(at - Vector3.UP * 0.4, Vector3(at.x, foot.y + 4.1, at.z), 0.12, STEEL, 8)
		_scrap.wall(Transform3D(Basis(), at + Vector3.UP * 1.5), Vector3(0.35, 4.0, 0.35))
	_scrap.box(Transform3D(Basis(Vector3.BACK, 0.04), foot + Vector3(0.4, 4.25, 0.0)), Vector3(7.6, 0.3, 10.0), Color("8a3d2c"))
	_scrap.box(Transform3D(Basis(Vector3.BACK, 0.04), foot + Vector3(0.4, 4.45, 0.0)), Vector3(7.8, 0.1, 10.2), RUST[3])
	_walls.box(Transform3D(Basis(), foot + Vector3(0.6, 0.08, 0.0)), Vector3(1.6, 0.3, 6.4), Color("a59a88"))
	for pump: float in [-1.7, 1.7]:
		var at := foot + Vector3(0.6, 0.2, pump)
		_scrap.box(Transform3D(Basis(), at + Vector3.UP * 0.75), Vector3(0.6, 1.5, 0.75), Color("8a3d2c"))
		_scrap.box(Transform3D(Basis(), at + Vector3.UP * 1.25), Vector3(0.64, 0.36, 0.55), Color("cfc4a4"))
		_scrap.pipe(at + Vector3.UP * 1.5, at + Vector3.UP * 1.95, 0.27, Color("cfc4a4"), 14)
		_scrap.cable(at + Vector3(0.3, 1.2, 0.3), at + Vector3(0.42, 0.9, -0.35), 0.45, DARK, 0.025)
		_scrap.wall(Transform3D(Basis(), at + Vector3.UP * 0.8), Vector3(0.7, 1.9, 0.8))
	var sign_at := terrain.ground(spot + Vector2(7.6, 9.0))
	_scrap.pipe(sign_at - Vector3.UP * 0.5, sign_at + Vector3.UP * 7.0, 0.12, STEEL, 8)
	_scrap.box(Transform3D(Basis(), sign_at + Vector3.UP * 6.4), Vector3(2.6, 1.3, 0.16), Color("8a3d2c"))
	for side: float in [-1.0, 1.0]:
		_letters("FUEL", Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), sign_at + Vector3(0.0, 6.4, side * 0.1)), 0.014)
	_scrap.wall(Transform3D(Basis(), sign_at + Vector3.UP * 2.0), Vector3(0.4, 5.0, 0.4))
	_lamp_light(foot + Vector3(0.6, 3.9, 0.0), 1.6, 11.0)
	_scrap.pipe(foot + Vector3(0.6, 4.1, 0.0), foot + Vector3(0.6, 3.95, 0.0), 0.12, Color.WHITE, 8, "bulb")
	for heap in 5:
		_clutter(spot + Vector2(_random.randf_range(-10.0, -3.0), _random.randf_range(6.0, 11.0)))


## Rails half under the sand, and a train that never arrived.
func _build_railway() -> void:
	var before: Array[Vector3] = []
	for tie in 150:
		var z := 214.0 - tie * 1.35
		var x := -78.0 - z * 0.12 + sin(z * 0.02) * 7.0
		var foot := terrain.ground(Vector2(x, z))
		if _land.from_bed(x, z) < 18.0:
			continue
		var sunk := smoothstep(0.1, 0.35, terrain.detail_noise(x * 0.8, z * 0.8)) * 0.3
		if _random.randf() < 0.85:
			_scrap.stuff = ScrapBuilder.WOOD
			_scrap.box(Transform3D(Basis(Vector3.UP, _random.randf_range(-0.06, 0.06)), foot + Vector3.UP * (0.03 - sunk)), Vector3(2.4, 0.14, 0.28), TIMBER)
			_scrap.stuff = ScrapBuilder.METAL
		var rails: Array[Vector3] = [foot + Vector3(-0.75, 0.14 - sunk, 0.0), foot + Vector3(0.75, 0.14 - sunk, 0.0)]
		if not before.is_empty():
			for rail in 2:
				_scrap.pipe(before[rail], rails[rail], 0.055, Color("6b4a3c"), 4)
		before = rails
	for car: float in [96.0, 82.0]:
		_train(Vector2(-78.0 - car * 0.12 + sin(car * 0.02) * 7.0, car), 0.06 if car > 90.0 else -0.13)


## Wind pumps that still turn, and an oil derrick with its nodding pump.
func _build_machines() -> void:
	for spot: Vector2 in [Vector2(46.0, 84.0), Vector2(-86.0, 26.0), Vector2(84.0, 118.0), Vector2(40.0, -168.0), Vector2(-40.0, 262.0), Vector2(236.0, -70.0)]:
		if not _land.is_open(spot, 0.0):
			continue
		var foot := terrain.ground(spot)
		terrain.keep_clear(spot, 5.0, 2.0)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var next := Vector2(-corner.y, corner.x)
			_scrap.pipe(foot + Vector3(corner.x * 1.3, -0.5, corner.y * 1.3), foot + Vector3(corner.x * 0.25, 9.6, corner.y * 0.25), 0.07, STEEL, 6)
			for band in 4:
				var low := lerpf(1.3, 0.25, band / 4.0)
				var high := lerpf(1.3, 0.25, (band + 1) / 4.0)
				_scrap.pipe(foot + Vector3(corner.x * low, band * 2.4, corner.y * low), foot + Vector3(next.x * high, band * 2.4 + 2.4, next.y * high), 0.028, STEEL, 4)
		_scrap.box(Transform3D(Basis(Vector3.RIGHT, 0.0), foot + Vector3(0.0, 9.9, -1.9)), Vector3(0.05, 1.1, 1.7), Color("8a3d2c"))
		_scrap.pipe(foot + Vector3(0.0, 9.9, 0.7), foot + Vector3(0.0, 9.9, -1.6), 0.07, DARK, 6)
		_scrap.wall(Transform3D(Basis(), foot + Vector3.UP * 1.5), Vector3(2.6, 4.0, 2.6))
		_sails(foot + Vector3(0.0, 9.9, 0.8))
		_scrap.pipe(terrain.ground(spot + Vector2(3.2, 0.0)) - Vector3.UP * 0.2, terrain.ground(spot + Vector2(3.2, 0.0)) + Vector3.UP * 0.7, 1.4, RUST[5], 16)
		_scrap.wall(Transform3D(Basis(), terrain.ground(spot + Vector2(3.2, 0.0)) + Vector3.UP * 0.3), Vector3(2.2, 1.2, 2.2))
	var well := Vector2(150.0, -118.0)
	if _land.is_open(well, 0.0):
		var foot := terrain.ground(well)
		terrain.keep_clear(well, 9.0, 3.0)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var next := Vector2(-corner.y, corner.x)
			_scrap.pipe(foot + Vector3(corner.x * 2.6, -0.5, corner.y * 2.6), foot + Vector3(corner.x * 0.7, 19.0, corner.y * 0.7), 0.13, RUST[0], 6)
			for band in 7:
				var low := lerpf(2.6, 0.7, band / 7.0)
				var high := lerpf(2.6, 0.7, (band + 1) / 7.0)
				var y := band * 19.0 / 7.0
				_scrap.pipe(foot + Vector3(corner.x * low, y, corner.y * low), foot + Vector3(next.x * high, y + 2.71, next.y * high), 0.05, RUST[1], 4)
				_scrap.pipe(foot + Vector3(corner.x * high, y + 2.71, corner.y * high), foot + Vector3(next.x * high, y + 2.71, next.y * high), 0.06, RUST[1], 5)
		_scrap.box(Transform3D(Basis(), foot + Vector3.UP * 19.2), Vector3(2.4, 0.4, 2.4), DARK)
		_scrap.wall(Transform3D(Basis(), foot + Vector3.UP * 2.0), Vector3(5.2, 5.0, 5.2))


## The turning wheel of a wind pump.
func _sails(hub: Vector3) -> void:
	var wheel := Node3D.new()
	wheel.position = hub
	wheel.set_meta(&"speed", _random.randf_range(0.7, 1.5))
	add_child(wheel)
	var parts := ScrapBuilder.new()
	parts.whole = true
	_add_looks(parts, true)
	for sail in 14:
		var turn := Basis(Vector3.BACK, sail * TAU / 14.0)
		if sail == 5:
			continue # Lost in a storm.
		parts.box(Transform3D(turn * Basis(Vector3.UP, 0.5), turn * Vector3(0.0, 1.25, 0.0)), Vector3(0.42, 1.25, 0.03), _pick(RUST).lightened(0.12))
		parts.pipe(Vector3.ZERO, turn * Vector3(0.0, 1.8, 0.0), 0.02, DARK, 4)
	parts.pipe(Vector3(0.0, 0.0, -0.15), Vector3(0.0, 0.0, 0.15), 0.18, DARK, 10)
	parts.finish(wheel)
	_turning.append(wheel)


func _scatter_desert() -> void:
	for count in 420:
		var spot := _somewhere()
		if not _land.is_open(spot, 1.0) or _land.salt(spot.x, spot.y) > 0.1 or _land.dunes(spot.x, spot.y) > 0.4 or _land.from_bed(spot.x, spot.y) < 14.0:
			continue
		var size := _random.randf_range(0.6, 1.5)
		var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(size, size * _random.randf_range(0.8, 1.25), size)), terrain.ground(spot))
		if terrain.detail_noise(spot.x * 0.4, spot.y * 0.4 + 900.0) > -0.05:
			_scrap.put("cactus", place, SAGE[_random.randi() % 3])
			_scrap.wall(Transform3D(Basis(), place.origin + Vector3.UP), Vector3(0.45, 3.0, 0.45) * size)
		elif _random.randf() < 0.45:
			_scrap.put("deadwood", place, Color("8a705a"))
			_scrap.wall(Transform3D(Basis(), place.origin + Vector3.UP), Vector3(0.4, 2.4, 0.4) * size)
	for count in 3600:
		var spot := _somewhere()
		if terrain.edge_distance(spot.x, spot.y) > 1.0 or spot.length() < CinderWellsLand.TOWN or _land.from_road(spot.x, spot.y) < 4.0 or _land.salt(spot.x, spot.y) > 0.4:
			continue
		var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * _random.randf_range(0.6, 1.9))
		if _random.randf() < 0.4 and _land.dunes(spot.x, spot.y) < 0.5:
			_scrap.put("thorn", Transform3D(turn, terrain.ground(spot)), Color("9a7f58").darkened(_random.randf() * 0.25))
		else:
			_scrap.put("stone", Transform3D(turn, terrain.ground(spot)), Color("a8704e").lerp(Color("c99a72"), _random.randf()))


func _somewhere() -> Vector2:
	return Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * 300.0


# --- Far away ---

## The plate city, seen from outside: a slab on pillars, towers on top, the reactor's glow beneath.
func _build_city() -> void:
	var city := Node3D.new()
	city.name = "City"
	add_child(city)
	var parts := ScrapBuilder.new()
	_add_looks(parts)
	var foot := CITY + Vector3.UP * (terrain.height_at(CITY.x, CITY.z) - 10.0)
	var deck := 215.0
	parts.pipe(foot + Vector3.UP * deck, foot + Vector3.UP * (deck + 26.0), 440.0, STEEL, 40, "paint", 462.0)
	parts.pipe(foot + Vector3.UP * (deck - 34.0), foot + Vector3.UP * deck, 300.0, DARK, 40, "paint", 440.0)
	parts.pipe(foot + Vector3.UP * (deck + 11.0), foot + Vector3.UP * (deck + 14.0), 453.0, Color.WHITE, 40, "window", 453.5)
	for pillar in 9:
		var way := Vector3(cos(pillar * TAU / 9.0), 0.0, sin(pillar * TAU / 9.0)) * 330.0
		parts.pipe(foot + way - Vector3.UP * 30.0, foot + way + Vector3.UP * deck, 26.0, STEEL.lightened(0.06), 12, "paint", 40.0)
		parts.pipe(foot + way + Vector3.UP * 90.0, foot + way + Vector3.UP * 94.0, 34.5, Color.WHITE, 12, "window")
	parts.pipe(foot, foot + Vector3.UP * deck, 88.0, STEEL.darkened(0.1), 20, "paint", 120.0)
	for ring: float in [60.0, 110.0, 160.0]:
		parts.pipe(foot + Vector3.UP * ring, foot + Vector3.UP * (ring + 10.0), 112.0, Color.WHITE, 20, "mako")
	for tower in 130:
		var spot := Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * 420.0
		var tall := _random.randf_range(30.0, 95.0) * lerpf(2.4, 0.7, spot.length() / 420.0)
		var wide := _random.randf_range(20.0, 46.0)
		var at := foot + Vector3(spot.x, deck + 26.0, spot.y)
		parts.box(Transform3D(Basis(Vector3.UP, _random.randf()), at + Vector3.UP * tall * 0.5), Vector3(wide, tall, wide), STEEL.lerp(Color("7a6a62"), _random.randf()))
		if _random.randf() < 0.5:
			parts.box(Transform3D(Basis(), at + Vector3.UP * (tall + 14.0)), Vector3(4.0, 30.0, 4.0), DARK)
		if _random.randf() < 0.6:
			parts.box(Transform3D(Basis(), at + Vector3(0.0, tall * _random.randf_range(0.4, 0.9), wide * 0.72)), Vector3(wide * 0.7, 3.0, 2.0), Color.WHITE, "window")
	for reactor in 3:
		var at := foot + Vector3(-250.0 + reactor * 250.0, deck + 26.0, 250.0 - absf(reactor - 1.0) * 90.0)
		parts.pipe(at, at + Vector3.UP * 84.0, 40.0, STEEL.darkened(0.2), 16, "paint", 24.0)
		parts.pipe(at + Vector3.UP * 84.0, at + Vector3.UP * 88.0, 25.0, Color.WHITE, 16, "mako")
	parts.finish(city)
	city.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.8), foot * 0.2)
	for part: Node in city.get_children():
		if part is MeshInstance3D:
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo(foot + Vector3(0.0, 90.0, 380.0), MAKO, 420.0, 0.16)


# --- Air ---

func _build_dust() -> void:
	if blowing_dust <= 0.0:
		return
	var spot := GradientTexture2D.new()
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	spot.width = 64
	spot.height = 64
	spot.gradient = Gradient.new()
	spot.gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.35), Color(1.0, 1.0, 1.0, 0.0)])
	spot.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	# Veils of sand that streak low over the ground.
	var veil := _emitter(int(90 * blowing_dust), 5.0, Vector3(34.0, 1.2, 34.0), Color(0.87, 0.66, 0.46, 0.085), 5.0)
	_soften(veil, spot, Vector3(5.0, 0.1, 1.6), 5.5)
	_dust.append(veil)
	for devil in 3:
		var swirl := _emitter(int(70 * blowing_dust), 3.6, Vector3(0.6, 0.2, 0.6), Color(0.84, 0.62, 0.42, 0.16), 3.2)
		_soften(swirl, spot, Vector3(0.0, 1.0, 0.0), 4.2)
		var how := swirl.process_material as ParticleProcessMaterial
		how.orbit_velocity_min = 0.35
		how.orbit_velocity_max = 0.6
		how.radial_velocity_min = 0.35
		how.radial_velocity_max = 0.9
		swirl.visibility_aabb = AABB(Vector3(-9.0, -2.0, -9.0), Vector3(18.0, 24.0, 18.0))
		_devils.append(swirl)


## Soft, slowly fading puffs instead of specks.
func _soften(puffs: GPUParticles3D, picture: Texture2D, way: Vector3, speed: float) -> void:
	var how := puffs.process_material as ParticleProcessMaterial
	how.direction = way.normalized()
	how.spread = 8.0
	how.gravity = Vector3.ZERO
	how.initial_velocity_min = speed * 0.6
	how.initial_velocity_max = speed * 1.2
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	how.color_ramp = fade
	var look := (puffs.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = picture
	look.vertex_color_use_as_albedo = true
	look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 1.5
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 1.0
	look.distance_fade_max_distance = 6.0
	puffs.visibility_aabb = AABB(Vector3(-50.0, -10.0, -50.0), Vector3(100.0, 24.0, 100.0))


## One picture of the surroundings, for the town's metal to mirror.
func _build_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.position = terrain.ground(Vector2(0.0, 2.0)) + Vector3.UP * 3.0
	probe.size = Vector3(130.0, 40.0, 130.0)
	probe.blend_distance = 10.0
	probe.max_distance = 220.0
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
	_probes.append(probe)


func _park_motorcycle() -> void:
	if not ResourceLoader.exists(MOTORCYCLE):
		return
	var bike := (load(MOTORCYCLE) as PackedScene).instantiate() as Node3D
	add_child(bike)
	var spot := Vector2(_land.road_x(77.0) + 0.6, 77.0)
	bike.transform = Transform3D(Basis(Vector3.UP, 0.35), terrain.ground(spot) + Vector3.UP * 0.05)
