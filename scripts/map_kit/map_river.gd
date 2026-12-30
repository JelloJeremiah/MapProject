class_name MapRiver
extends Node3D
## Draws the river a map describes in its RiverCourse: a brook and waterfall if it has them,
## the pool, the stream, and the long fall where it leaves over a cliff.

const WATERFALL: Shader = preload("res://shaders/waterfall.gdshader")
const SPRAY: Shader = preload("res://shaders/spray.gdshader")
const STEP: float = 0.5
const COLUMNS: int = 18
const TOP_CURRENT: float = 2.0 # Metres per second. Same as in river.gdshader.
const PEBBLES: int = 1500

var _terrain: MapLand
var _course: RiverCourse
var _map: GameMap
var _random := RandomNumberGenerator.new()
var _stones: Array[Vector3] = [] # Place on the ground plan, and size.
var _impact: Vector3 # Where the waterfall meets the pool, or a spring wells up.


func build(map: GameMap) -> void:
	_terrain = map.terrain
	_course = _terrain.river
	_map = map
	_random.seed = map.map_seed + 60
	var top := _course.fall_foot + 2.9
	var falls: Array[PackedVector3Array] = []
	_impact = Vector3(_course.pool.x, _course.level(_course.pool.y), _course.pool.y)
	if _course.has_source_fall:
		var lip := Vector3(_course.center(top), _brook_level(top), top)
		falls.append(_fall_path(lip, _course.level(_course.pool.y), 1.7))
		_impact = falls[0][falls[0].size() - 1]
		_add_spray(_impact, 1.0)
	_place_stones()

	var look := PaintKit.material(PaintKit.RIVER, {
		&"rim_amount": 0.0, &"glint": 1.1, &"murk": _map.river_murk, &"choppiness": _map.river_ripples})
	look.render_priority = -100 # After the paint pass (-128), before mist, rain and splashes.
	if _course.has_source_fall:
		_add_water(_strip(_course.brook_from, top, true), look)
	_add_water(_strip(_course.starts, _course.ends, false), look)
	_scatter_pebbles(_course.starts, _course.ends)
	var ripples := WaterRipples.new()
	ripples.name = "Ripples"
	add_child(ripples)
	ripples.watch(look, surface_at)
	var spots := PackedVector3Array()
	var z := _course.starts
	while z > _course.ends:
		for side: float in [-0.9, 0.0, 0.9]:
			spots.append(Vector3(_course.center(z) + side * _course.half_width(z), _course.level(z), z))
		z -= 2.0
	var mirror := WaterMirror.new()
	mirror.name = "Mirror"
	add_child(mirror)
	var reaches := PackedFloat32Array()
	reaches.resize(spots.size())
	reaches.fill(2.5)
	mirror.build(_course.plane(), look, spots, reaches)

	if _course.has_end_fall:
		var end := _course.ends
		var lip := Vector3(_course.center(end), _course.level(end), end)
		var path := _fall_path(lip, _terrain.height_at(lip.x, end - 13.0), 2.2)
		falls.append(path)
		_add_spray(path[path.size() - 1] + Vector3.UP, 2.6)
	for path in falls:
		# One full sheet, with narrower strands in front of it for depth.
		_add_fall(path, 0.0, 2.3, 0.0, 0.0)
		_add_fall(path, -0.75, 0.9, 0.3, 0.35)
		_add_fall(path, 0.95, 0.7, 0.4, 0.45)


## Stones in the stream and around the pool. The water foams around them.
func _place_stones() -> void:
	var look := PaintKit.paint(_map.colors.stone_color.darkened(0.12), PaintKit.Surface.STONE)
	var has_pool := _course.pool_radius > 0.0
	var z := _course.pool.y - 11.0 if has_pool else _course.starts
	while z > _course.ends and _terrain.from_drop(_course.center(z), z) > 5.0:
		for stone in _random.randi_range(1, 3):
			var side := _random.randf_range(-2.6, 2.6)
			_stones.append(Vector3(_course.center(z) + side, z + _random.randf_range(-1.5, 1.5), _random.randf_range(0.25, 0.7)))
		z -= _random.randf_range(3.0, 9.0) / maxf(_map.stream_stones, 0.05)
	for boulder in (15 if has_pool else 0):
		# All around the pool, except where the stream leaves it and where the water lands.
		var angle := lerpf(-0.95, PI + 0.95, boulder / 14.0) + _random.randf_range(-0.1, 0.1)
		if _course.has_source_fall and absf(angle - PI * 0.5) < 0.35:
			continue
		var spot := _course.pool + Vector2(cos(angle), sin(angle)) * (_course.pool_radius + _random.randf_range(1.1, 2.9))
		_stones.append(Vector3(spot.x, spot.y, _random.randf_range(0.6, 1.5)))
	# A few shapes are shared by all stones, turned and sized differently.
	var shapes: Array[PackedVector3Array] = []
	var meshes: Array[ArrayMesh] = []
	for variant in 6:
		var points := PackedVector3Array()
		for point in 14:
			var outward := Vector3(_random.randfn(), _random.randfn(), _random.randfn()).normalized()
			points.append(outward * Vector3(1.0, 0.65, 0.85) * _random.randf_range(0.85, 1.1))
		var whole := ConvexPolygonShape3D.new()
		whole.points = points
		shapes.append(points)
		meshes.append(PaintKit.faceted(whole))
	for index in _stones.size():
		var stone := _stones[index]
		var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * stone.z)
		var shape := ConvexPolygonShape3D.new()
		shape.points = Transform3D(turn, Vector3.ZERO) * shapes[index % 6]
		var body := StaticBody3D.new()
		body.position = Vector3(stone.x, _terrain.height_at(stone.x, stone.y) + 0.35 * stone.z, stone.y)
		PaintKit.add_shape(body, shape)
		PaintKit.add_mesh(body, meshes[index % 6], look, Transform3D(turn, Vector3.ZERO))
		add_child(body)


## Height of the water a character can wade in, or WaterRipples.DRY.
func surface_at(x: float, z: float) -> float:
	if z > _course.starts or z < _course.ends or absf(x - _course.center(z)) > _course.half_width(z):
		return WaterRipples.DRY
	return _course.level(z)


## Small stones on the bed, to be seen through the water.
func _scatter_pebbles(from: float, to: float) -> void:
	var kinds := 3
	var tones: Array[Color] = [_map.colors.stone_color, _map.colors.stone_color.darkened(0.35), _map.colors.shore_color.lightened(0.25), _map.colors.stone_color.lightened(0.2)]
	for kind in kinds:
		var points := PackedVector3Array()
		for point in 10:
			points.append(Vector3(_random.randfn(), _random.randfn(), _random.randfn()).normalized() * Vector3(1.0, 0.5, 0.8))
		var whole := ConvexPolygonShape3D.new()
		whole.points = points
		var pebbles := MultiMesh.new()
		pebbles.transform_format = MultiMesh.TRANSFORM_3D
		pebbles.use_colors = true
		pebbles.mesh = PaintKit.faceted(whole)
		pebbles.instance_count = floori(PEBBLES / float(kinds))
		for index in pebbles.instance_count:
			var z := _random.randf_range(to, from)
			var x := _course.center(z) + _random.randf_range(-0.7, 0.7) * _course.half_width(z)
			var size := lerpf(0.05, 0.2, _random.randf() ** 2.0)
			var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size)
			pebbles.set_instance_transform(index, Transform3D(turn, Vector3(x, _terrain.height_at(x, z) + size * 0.15, z)))
			pebbles.set_instance_color(index, tones[_random.randi() % tones.size()].srgb_to_linear())
		var scatter := MultiMeshInstance3D.new()
		scatter.multimesh = pebbles
		scatter.material_override = PaintKit.paint(Color.WHITE)
		scatter.layers = WaterMirror.UNREFLECTED
		scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(scatter)


## Speed and direction of the water, in metres per second east and south. It parts around stones.
func _current(x: float, z: float, depth: float, open: float, high: bool) -> Vector2:
	var bend := _course.center(z - 0.5) - _course.center(z + 0.5)
	var flow := Vector2(bend, -1.0) * lerpf(0.15, 1.25, smoothstep(0.0, 0.4, depth))
	if high:
		return flow
	# In the pool, water spreads slowly from where the fall lands.
	var from_fall := Vector2(x - _impact.x, z - _impact.z)
	flow = flow.lerp(from_fall.normalized() * 0.7 / (1.0 + from_fall.length() * 0.12), open * 0.8)
	var parted := flow
	for stone in _stones:
		var away := Vector2(x - stone.x, z - stone.y)
		var share := (stone.z * 0.9) ** 2.0 / maxf(away.length_squared(), (stone.z * 0.9) ** 2.0)
		if share > 0.03:
			var outward := away.normalized()
			parted -= (outward * 2.0 * flow.dot(outward) - flow) * share
	return parted.limit_length(TOP_CURRENT)


func _brook_level(z: float) -> float:
	return _terrain.water_level(_course.center(z), maxf(z, _course.fall_foot + 2.91))


## Flat water from south to north. Vertex colors tell the shader about the river:
## red is depth, green is foam from stones, blue is open pool water, alpha is current northward.
## UV2.x is metres from the waterfall and UV2.y is current eastward.
func _strip(from: float, to: float, high: bool) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	var rows := maxi(ceili((from - to) / STEP), 1)
	for row in rows + 1:
		var z := lerpf(from, to, row / float(rows))
		var center := _course.center(z)
		var level := _brook_level(z) if high else _course.level(z)
		var half := RiverCourse.HALF_WIDTH if high else _course.half_width(z)
		for column in COLUMNS + 1:
			var across := lerpf(-half, half, column / float(COLUMNS))
			var x := center + across
			var depth := level - _terrain.height_at(x, z)
			var foam := 0.0
			if not high:
				for stone in _stones:
					var away := Vector2(x, z).distance_to(Vector2(stone.x, stone.y))
					foam = maxf(foam, 1.0 - smoothstep(stone.z * 0.8, stone.z * 0.95 + 0.55, away))
					# A wake trails downstream of each stone.
					var behind := stone.y - z
					if behind > 0.0 and behind < 2.5:
						foam = maxf(foam, (1.0 - behind / 2.5) * 0.7 * (1.0 - smoothstep(0.0, stone.z * 0.7 + 0.2, absf(x - stone.x))))
			var open := 0.0 if high or _course.pool_radius <= 0.0 else 1.0 - smoothstep(_course.pool_radius - 0.5, _course.pool_radius + 4.5, Vector2(x, z).distance_to(_course.pool))
			var current := _current(x, z, depth, open, high)
			points.append(Vector3(x, level, z))
			normals.append(Vector3.UP)
			colors.append(Color(clampf(depth, 0.0, 1.0), foam, open, clampf(-current.y / TOP_CURRENT, 0.0, 1.0)))
			uvs.append(Vector2(across, from - z))
			uv2s.append(Vector2(100.0 if high or not _course.has_source_fall else Vector2(x, z).distance_to(Vector2(_impact.x, _impact.z)), current.x))
	_add_grid(indices, rows, COLUMNS)
	return _mesh(points, normals, colors, uvs, uv2s, indices)


## Water thrown off a ledge: it arcs outward, and never cuts through the rock behind it.
func _fall_path(lip: Vector3, bottom: float, speed: float) -> PackedVector3Array:
	var path := PackedVector3Array([lip])
	var time := 0.0
	while path[path.size() - 1].y > bottom + 0.01:
		time += 0.07
		var y := maxf(lip.y - 4.9 * time * time, bottom)
		var z := minf(path[path.size() - 1].z, lip.z - speed * time)
		while _terrain.height_at(lip.x, z + 0.6) > y + 0.1 and z > lip.z - 14.0:
			z -= 0.05
		path.append(Vector3(lip.x, y, z))
	return path


## UV.x is metres across and UV.y is seconds of falling, so the streaks speed up as real water does.
func _add_fall(path: PackedVector3Array, offset: float, half: float, forward: float, seed_shift: float) -> void:
	var columns := 10
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in path.size():
		var share := row / float(path.size() - 1)
		for column in columns + 1:
			var side := lerpf(-1.0, 1.0, column / float(columns))
			var out := (cos(side * PI * 0.5) * 0.35 + forward) * smoothstep(0.0, 0.25, share)
			points.append(path[row] + Vector3(offset * (1.0 + share * 0.4) + side * half * (1.0 + share * 0.3), 0.0, -out))
			normals.append(Vector3(side * 0.6, 0.35, -1.0).normalized())
			colors.append(Color(share, absf(side), seed_shift))
			uvs.append(Vector2(side * half + seed_shift * 20.0, row * 0.07))
			uv2s.append(Vector2.ZERO)
	_add_grid(indices, path.size() - 1, columns)
	_add_water(_mesh(points, normals, colors, uvs, uv2s, indices), PaintKit.material(WATERFALL, {&"rim_amount": 0.0}))


func _add_spray(place: Vector3, size: float) -> void:
	for drops: bool in [false, true]:
		var quad := QuadMesh.new()
		var look := PaintKit.bare_material(SPRAY, {
			&"noise": PaintKit.NOISE, &"drops": drops, &"size": size, &"strength": _map.waterfall_mist})
		var cloud := WeatherEffects.make_swarm(self, quad, 150 if drops else 34, look)
		cloud.position = place
		cloud.layers = WaterMirror.UNREFLECTED
		cloud.custom_aabb = AABB(Vector3(-9.0, -2.0, -9.0) * size, Vector3(18.0, 14.0, 18.0) * size)


func _add_water(mesh: ArrayMesh, look: Material) -> void:
	var water := PaintKit.add_mesh(self, mesh, look)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if (look as ShaderMaterial).shader == PaintKit.RIVER:
		water.layers = WaterMirror.UNREFLECTED


## Rows run downstream and columns run from west to east.
func _add_grid(indices: PackedInt32Array, rows: int, columns: int) -> void:
	for row in rows:
		for column in columns:
			var a := row * (columns + 1) + column
			var b := a + columns + 1
			indices.append_array([a, b, a + 1, a + 1, b, b + 1])


func _mesh(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, uv2s: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
