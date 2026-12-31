class_name MapStreams
extends Node3D
## Draws every RiverRun of a map: the water with its rapids, stones, pebbles and springs, and a bridge wherever a path crosses.

const LOOK: Shader = preload("res://shaders/stream.gdshader")
const COLUMNS: int = 10
const SPARE: float = 1.0 ## Metres the water reaches into its banks, which hide its edge.
const FASTEST: float = 2.6 ## Metres per second.
const SIGHT: float = 46.0 ## How far off it still mirrors the world.

var _map: GameMap
var _land: MapLand
var _random := RandomNumberGenerator.new()
var _mirror: WaterMirror
var _stones: Dictionary[Vector2i, PackedVector3Array] = {} # x, z and size, in squares of 4 m.
var _level: float = NAN # Of the mirrored stretch, and which way it leans.
var _lean := Vector2.ZERO


func build(map: GameMap) -> void:
	_map = map
	_land = map.terrain
	_random.seed = map.map_seed + 1210
	var look := PaintKit.material(LOOK, {&"rim_amount": 0.0, &"glint": 1.1, &"murk": map.river_murk, &"choppiness": map.river_ripples})
	if _land.lake != null:
		look.set_shader_parameter(&"deep_color", map.colors.water_color)
	look.render_priority = -99 # After the paint pass (-128) and the lake it flows into (-100).
	_place_stones()
	var pieces: Array[ArrayMesh] = []
	pieces.resize(_land.streams.size())
	var draw := func(index: int) -> void: pieces[index] = _strip(_land.streams[index])
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(draw, pieces.size(), LandGrid.THREADS, true))
	var spots := PackedVector3Array()
	var reaches := PackedFloat32Array()
	for index in pieces.size():
		var water := PaintKit.add_mesh(self, pieces[index], look)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.layers = WaterMirror.UNREFLECTED
		water.extra_cull_margin = 0.3
		var run := _land.streams[index]
		_scatter_pebbles(run)
		for point in range(0, run.points.size(), 2):
			spots.append(run.at(point))
			reaches.append(run.halves[point] + 2.5)
	var ripples := WaterRipples.new()
	ripples.name = "Ripples"
	add_child(ripples)
	ripples.watch(look, _land.stream_level)
	_mirror = WaterMirror.new()
	_mirror.name = "Mirror"
	_mirror.sight = SIGHT
	add_child(_mirror)
	_mirror.build(Plane(Vector3.UP, _land.streams[0].levels[0]), look, spots, reaches)


## A mirror has to be flat and a stream is not, so it follows the stretch in front of the viewer. Ripples hide the rest.
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position - camera.global_basis.z * 7.0
	var spot := Vector2(eye.x, eye.z)
	var best: RiverRun = null
	var middle := 0
	for run in _land.streams:
		var index := run.closest(spot)
		if best == null or run.points[index].distance_squared_to(spot) < best.points[middle].distance_squared_to(spot):
			best = run
			middle = index
	var before := maxi(middle - 4, 0)
	var after := mini(middle + 4, best.points.size() - 1)
	var way := best.points[after] - best.points[before]
	var lean := (way / maxf(way.length_squared(), 1.0) * (best.levels[after] - best.levels[before])).limit_length(0.12)
	# Its height is told for the place looked at, so that it can glide from one stretch to the next.
	var level := best.levels[middle] + lean.dot(spot - best.points[middle])
	if best.points[middle].distance_to(spot) > SIGHT * 1.5:
		return
	var share := 1.0 if is_nan(_level) or absf(level - _level) > 3.0 else 1.0 - exp(-5.0 * delta)
	_level = level if is_nan(_level) else lerpf(_level, level, share)
	_lean = _lean.lerp(lean, share)
	_mirror.plane = Plane(Vector3(-_lean.x, 1.0, -_lean.y).normalized(), Vector3(spot.x, _level, spot.y))


# --- Stones ---

## Many where the water falls, few where it rests, and a ring of them around each spring.
func _place_stones() -> void:
	var look := RockForm.look(_map, true) if _map.broken_rock else PaintKit.paint(_map.colors.stone_color.darkened(0.12), PaintKit.Surface.STONE)
	if _map.broken_rock:
		look.set_shader_parameter(&"base_color", _map.colors.cliff_color.lerp(_map.colors.stone_color, 0.35))
	for run in _land.streams:
		var last := run.points.size() - 1 - (RiverRun.MOUTH if run.ends_in_lake else 3)
		for boulder in 7:
			var out := run.way_at(0).rotated(PI + lerpf(-1.9, 1.9, boulder / 6.0) + _random.randf_range(-0.15, 0.15))
			_add_stone(run.points[0] + out * (run.halves[0] + _random.randf_range(0.2, 0.9)), _random.randf_range(0.5, 1.1), look)
		for index in range(5, last, 3): # Falls run between rocks that would not give way.
			if run.falls[index] > 0.2:
				for side: float in [-1.0, 1.0]:
					var beside := run.points[index] + run.way_at(index).orthogonal() * side * (run.halves[index] + _random.randf_range(0.3, 0.8)) + run.way_at(index) * _random.randf_range(-1.5, 1.5)
					_add_stone(beside, _random.randf_range(0.45, 1.0), look)
		var since := 0.0
		for index in range(4, last):
			since += RiverRun.STEP * lerpf(0.14, 1.1, smoothstep(0.03, 0.2, run.falls[index])) * _map.stream_stones
			while since > _random.randf_range(0.6, 1.6):
				since -= 1.0
				var side := _random.randf_range(-1.15, 1.15) # Mostly near the banks, so the middle stays open.
				side = signf(side) * absf(side) ** lerpf(0.6, 1.0, smoothstep(0.05, 0.2, run.falls[index]))
				var spot := run.points[index] + run.way_at(index).orthogonal() * side * run.halves[index] + run.way_at(index) * _random.randf_range(-1.0, 1.0)
				_add_stone(spot, _random.randf_range(0.2, 0.5) * minf(run.halves[index] * 0.5, 1.4) * (1.0 + _random.randf() ** 3.0), look)


func _add_stone(spot: Vector2, size: float, look: Material) -> void:
	for path in _land.trodden: # Never in the way of a bridge.
		var line := path[0] as PackedVector2Array
		for index in line.size() - 1:
			if Geometry2D.get_closest_point_to_segment(spot, line[index], line[index + 1]).distance_to(spot) < float(path[1]) * 0.5 + size + 1.2:
				return
	var stone := LedgeDress.boulder(_random.randi(), size * 1.7, look)
	stone.position = _land.ground(spot) - Vector3.UP * 0.12 * size
	stone.rotation.y = _random.randf() * TAU
	add_child(stone)
	var near := Vector2i((spot / 4.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			var list := _stones.get(near + Vector2i(x, y), PackedVector3Array()) as PackedVector3Array
			list.append(Vector3(spot.x, spot.y, size))
			_stones[near + Vector2i(x, y)] = list


## Small stones on the bed, to be seen through the water.
func _scatter_pebbles(run: RiverRun) -> void:
	var tones: Array[Color] = [_map.colors.stone_color, _map.colors.stone_color.darkened(0.35), _map.colors.shore_color.lightened(0.25), _map.colors.stone_color.lightened(0.2)]
	for kind in 2:
		var points := PackedVector3Array()
		for point in 10:
			points.append(Vector3(_random.randfn(), _random.randfn(), _random.randfn()).normalized() * Vector3(1.0, 0.5, 0.8))
		var whole := ConvexPolygonShape3D.new()
		whole.points = points
		var pebbles := MultiMesh.new()
		pebbles.transform_format = MultiMesh.TRANSFORM_3D
		pebbles.use_colors = true
		pebbles.mesh = PaintKit.faceted(whole)
		pebbles.instance_count = run.points.size() * 3
		for index in pebbles.instance_count:
			var at := _random.randi_range(0, run.points.size() - 1)
			var spot := run.points[at] + run.way_at(at).orthogonal() * _random.randf_range(-1.0, 1.0) * run.halves[at] + run.way_at(at) * _random.randf_range(-1.0, 1.0)
			var size := lerpf(0.05, 0.2, _random.randf() ** 2.0)
			var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size)
			pebbles.set_instance_transform(index, Transform3D(turn, Vector3(spot.x, _land.height_at(spot.x, spot.y) + size * 0.15, spot.y)))
			pebbles.set_instance_color(index, tones[_random.randi() % tones.size()].srgb_to_linear())
		var scatter := MultiMeshInstance3D.new()
		scatter.multimesh = pebbles
		scatter.material_override = PaintKit.paint(Color.WHITE)
		scatter.layers = WaterMirror.UNREFLECTED
		scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(scatter)


# --- Water ---

## The water of one stream, a row for every metre. See stream.gdshader for what the colors say.
func _strip(run: RiverRun) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var flows := PackedFloat32Array()
	var indices := PackedInt32Array()
	var last := run.points.size() - 1
	var rows := last * 2
	var joins := run.ends_in_lake or run.into != null
	for row in rows + 1:
		var index := mini(row / 2, last - 1)
		var share := row * 0.5 - index
		var middle := run.points[index].lerp(run.points[index + 1], share)
		var way := run.way_at(index).lerp(run.way_at(index + 1), share).normalized()
		var level := lerpf(run.levels[index], run.levels[index + 1], share)
		var half := lerpf(run.halves[index], run.halves[index + 1], share)
		var fall := lerpf(run.falls[index], run.falls[index + 1], share)
		var rapid := smoothstep(0.05, 0.22, fall)
		var left := last - row * 0.5
		# It churns where a fall lands in the pool below.
		var churn := smoothstep(0.08, 0.35, run.falls[maxi(index - 2, 0)] - fall) * 0.75
		var fade := smoothstep(0.2, 5.0 if run.ends_in_lake else 1.6, left) if joins else 1.0
		var speed := minf(0.55 + fall * 9.0, FASTEST) * lerpf(0.25, 1.0, smoothstep(0.0, 5.0, row * 0.5)) * (lerpf(0.4, 1.0, smoothstep(0.0, 8.0, left)) if run.ends_in_lake else 1.0)
		for column in COLUMNS + 1:
			var across := lerpf(-half - SPARE, half + SPARE, column / float(COLUMNS))
			var spot := middle + way.orthogonal() * across
			var deep := clampf(level - RiverRun.bed(Vector4(absf(across) - half, level, half, 0.0)), 0.0, 1.0)
			var foam := churn
			for stone in _stones.get(Vector2i((spot / 4.0).floor()), PackedVector3Array()) as PackedVector3Array:
				var away := spot - Vector2(stone.x, stone.y)
				foam = maxf(foam, 1.0 - smoothstep(stone.z * 0.8, stone.z * 0.95 + 0.5, away.length()))
				var behind := away.dot(way) # A wake trails downstream of each stone.
				if behind > 0.0 and behind < 2.5:
					foam = maxf(foam, (1.0 - behind / 2.5) * 0.7 * (1.0 - smoothstep(0.0, stone.z * 0.7 + 0.2, absf(away.dot(way.orthogonal())))))
			points.append(Vector3(spot.x, level, spot.y))
			normals.append(Vector3.UP)
			colors.append(Color(deep, foam * lerpf(0.55, 1.0, smoothstep(0.4, 1.4, speed)), 0.0, fade))
			uvs.append(Vector2(across, row))
			uv2s.append(Vector2(50.0, 0.0))
			var flow := way * speed * lerpf(0.2, 1.0, smoothstep(0.0, 0.35, deep))
			flows.append_array([flow.x, flow.y, rapid, fall])
			if row < rows and column < COLUMNS:
				var a := row * (COLUMNS + 1) + column
				var b := a + COLUMNS + 1
				indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = flows
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


# --- Bridges ---

## Wherever a trodden path crosses a stream, somebody has laid a bridge, unless the map or its village did already.
## Call it after the buildings, whose style the bridges take, and before anything grows.
static func bridge_paths(map: GameMap) -> void:
	for path in map.terrain.trodden:
		var line := path[0] as PackedVector2Array
		for run in map.terrain.streams:
			var since := -20
			for index in range(1, run.points.size() - 1):
				for piece in line.size() - 1:
					var meets: Variant = Geometry2D.segment_intersects_segment(run.points[index], run.points[index + 1], line[piece], line[piece + 1])
					if meets == null or index - since < 5:
						continue
					since = index
					var middle := meets as Vector2
					if map.ways.any(func(way: PackedVector3Array) -> bool:
							var other := (way[0] + way[way.size() - 1]) * 0.5
							return Vector2(other.x, other.z).distance_to(middle) < 6.0):
						continue
					var along := (line[piece + 1] - line[piece]).normalized()
					var over := run.way_at(index).orthogonal()
					over *= signf(over.dot(along)) if absf(over.dot(along)) > 0.05 else 1.0
					var way := (over * 1.4 + along).normalized() # Nearly straight across, a little along the path.
					var reach := (run.halves[index] + 1.5) / maxf(way.dot(over), 0.5)
					MapLinks.bridge(map, middle - way * reach, middle + way * reach, clampf(float(path[1]), 1.6, 3.0))
