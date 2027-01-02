class_name LedgeDress
extends Node3D
## What belongs to a ledge besides its rock: turf that runs up to the very edge and folds over it, with soil below, and the stones
## that have fallen from it. The turf lies exactly on the land and people stand on it; the grass on it grows with all other grass,
## and MapGrass hangs more over the edge.

## How far in from the edge the turf reaches: past the hidden step of the drawn ground.
const BEYOND: float = 3.4
## Stones larger than this are solid.
const SOLID_FROM: float = 0.55
const PIECE: int = 60

## Fallen stones as x, z and size.
var stones: Array[Vector3] = []

var _map: GameMap
var _terrain: MapLand
var _random := RandomNumberGenerator.new()
var _wander := FastNoiseLite.new()
var _rows: Array[float] = []
var _look: ShaderMaterial


func build(map: GameMap) -> void:
	_map = map
	_terrain = map.terrain
	_random.seed = map.map_seed + 60
	_wander.seed = map.map_seed + 61
	_wander.frequency = 0.25
	_look = RockForm.look(map, true) if map.broken_rock else PaintKit.paint(Color.WHITE, PaintKit.Surface.ROCK)
	var reach := _terrain.ledges.hidden + BEYOND
	_rows = [0.4, 0.9, 1.6, 2.5, 3.6, reach]


## Lays turf and stones along one ledge. `face` is its rock, whose last row but one is the edge.
func cover(line: LandLedges.Line, face: MapCliffs.Face) -> void:
	var wide := _rows.size() + 3
	var parts: Array[Array] = []
	parts.resize(face.columns)
	var lay := func(column: int) -> void: parts[column] = _turf_column(line, face, column)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(lay, face.columns, LandGrid.THREADS, true))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tones := PackedColorArray()
	var soft := PackedVector2Array()
	var hard := PackedVector2Array()
	for column in face.columns:
		var part := parts[column]
		points.append_array(part[0])
		normals.append_array(part[1])
		tones.append_array(part[2])
		soft.append_array(part[3])
		hard.append_array(part[4])
		var spot := line.points[column]
		var out := Vector3(-face.outward[column].x, 0.0, -face.outward[column].y)
		var rim := points[column * wide + 2] - out * 0.04
		for half in 2:
			var place := rim
			if half == 1 and column + 1 < face.columns:
				place += Vector3(line.points[column + 1].x - spot.x, 0.0, line.points[column + 1].y - spot.y) * 0.5
			var square := Vector2i((Vector2(place.x, place.z) / MapGrass.SQUARE).floor())
			var there: PackedVector3Array = _terrain.ledges.turf_edges.get(square, PackedVector3Array())
			there.append_array([place, out])
			_terrain.ledges.turf_edges[square] = there
	var first := 0
	while first < face.columns - 1:
		var last := mini(first + PIECE, face.columns - 1)
		var from := first * wide
		var count := (last - first + 1) * wide
		var indices := PackedInt32Array()
		var step := line.points[first + 1] - line.points[first]
		var turned := step.cross(face.outward[first]) < 0.0
		for column in last - first:
			for row in wide - 1:
				var a := column * wide + row
				indices.append_array([a, a + 1, a + wide, a + wide, a + 1, a + wide + 1] if turned else [a, a + wide, a + 1, a + wide, a + wide + 1, a + 1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points.slice(from, from + count)
		arrays[Mesh.ARRAY_NORMAL] = normals.slice(from, from + count)
		arrays[Mesh.ARRAY_COLOR] = tones.slice(from, from + count)
		arrays[Mesh.ARRAY_TEX_UV] = soft.slice(from, from + count)
		arrays[Mesh.ARRAY_TEX_UV2] = hard.slice(from, from + count)
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var body := StaticBody3D.new()
		body.collision_layer = 1 | MapCliffs.CAMERA_LAYER
		var turf := PaintKit.add_mesh(body, mesh, _map.ground_look)
		turf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # The rock below throws the same one.
		turf.layers = WaterMirror.UNREFLECTED
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		PaintKit.add_shape(body, shape)
		add_child(body)
		first = last
	_drop_stones(line, face)


## One column of turf, from the soil under its edge back to where it meets the land. Called from several threads.
func _turf_column(line: LandLedges.Line, face: MapCliffs.Face, column: int) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tones := PackedColorArray()
	var soft := PackedVector2Array()
	var hard := PackedVector2Array()
	var spot := line.points[column]
	var uphill := face.outward[column]
	var lip := face.bulge[column * face.rows + face.rows - 2]
	var over := 0.05 + 0.06 * (1.0 + _wander.get_noise_1d(face.along[column])) # How far the turf hangs out.
	var out := Vector3(-uphill.x, 0.0, -uphill.y)
	var edge := spot - uphill * (lip + over)
	var inside := spot + uphill * 0.45
	var level := _terrain.height_at(inside.x, inside.y)
	var facing := _terrain.slope(inside)
	var soil := _map.colors.earth_color.darkened(0.35).srgb_to_linear()
	var green := _terrain.color_at(inside.x, inside.y, level, 1.0, _map.colors).srgb_to_linear()
	var mix := _terrain.ground_mix(inside.x, inside.y, 1.0)
	# Below the fold: soil and roots, back under the turf. Then the rounded edge itself.
	points.append(Vector3(edge.x, level, edge.y) - out * 0.06 - Vector3.UP * (0.20 + 0.16 * _wander.get_noise_1d(face.along[column] * 3.0 + 90.0)))
	points.append(Vector3(edge.x, level, edge.y) - Vector3.UP * (0.12 + over * 0.5))
	points.append(Vector3(edge.x, level, edge.y) - out * 0.10 - Vector3.UP * 0.03)
	normals.append_array([(out + Vector3.UP * 0.2).normalized(), (out + Vector3.UP * 0.5).normalized(), (out * 0.5 + facing).normalized()])
	tones.append_array([soil, soil.lerp(green, 0.55), green])
	soft.append_array([Vector2(1.0, 0.0), Vector2(0.5, 0.0), Vector2(mix.x, mix.y)])
	hard.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	for row in _rows.size():
		var at := spot + uphill * _rows[row]
		var pull := 0
		while pull < 5 and _terrain.ledges.from_rim(at) < 0.35: # Never down over the edge of another bend.
			at = at.lerp(inside, 0.5)
			pull += 1
		var height := _terrain.height_at(at.x, at.y)
		if pull == 5:
			height = level
		var normal := _terrain.slope(at)
		points.append(Vector3(at.x, height + (0.025 if row < _rows.size() - 1 else -0.3), at.y))
		normals.append(normal)
		var tone := _terrain.color_at(at.x, at.y, height, maxf(normal.y, 0.9), _map.colors).srgb_to_linear()
		tone.a = 1.0 - _terrain.loose_at(at.x, at.y)
		tones.append(tone)
		mix = _terrain.ground_mix(at.x, at.y, maxf(normal.y, 0.9))
		soft.append(Vector2(mix.x, mix.y))
		hard.append(Vector2(0.0, _terrain.clay_at(at.x, at.y)))
	return [points, normals, tones, soft, hard]


## Stones lie thickest right below the highest rock, small ones among a few that could not be moved.
func _drop_stones(line: LandLedges.Line, face: MapCliffs.Face) -> void:
	var places: Dictionary[int, Array] = {}
	for column in face.columns:
		var many := _map.rubble * line.tall[column] / 5.0 * smoothstep(-0.25, 0.35, _wander.get_noise_1d(face.along[column] * 0.25 + 500.0)) * 2.4
		while many > _random.randf():
			many -= 1.0
			var luck := _random.randf()
			var size := lerpf(0.18, 0.62, luck * luck) if _random.randf() < 0.82 else _random.randf_range(0.7, 0.24 * line.tall[column] + 0.75)
			var away := 0.9 + size * 0.5 + _random.randf() ** 2.0 * (1.5 + line.tall[column] * 0.6)
			var spot := line.points[column] - face.outward[column] * away
			if _terrain.ledges.from_rim(spot) > -0.7 or not _terrain.is_clear(spot, MapLand.Growth.PLANT) or _terrain.from_water(spot.x, spot.y) < 1.0:
				continue
			var place := _terrain.ground(spot) - Vector3.UP * size * _random.randf_range(0.12, 0.3)
			var tilt := Basis.from_euler(Vector3(_random.randf_range(-0.3, 0.3), _random.randf() * TAU, _random.randf_range(-0.3, 0.3)))
			var kind := _random.randi() % RockForm.STONES
			if size > SOLID_FROM:
				stones.append(Vector3(spot.x, spot.y, size))
				var stone := boulder(kind, size, _look)
				stone.transform = Transform3D(tilt, place)
				add_child(stone)
				continue
			(places.get_or_add(kind, []) as Array).append(Transform3D(tilt.scaled(Vector3.ONE * size), place))
	for kind in places:
		var all: Array = places[kind]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = RockForm.rubble(kind)
		multimesh.instance_count = all.size()
		for index in all.size():
			multimesh.set_instance_transform(index, all[index])
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = multimesh
		patch.material_override = _look
		patch.visibility_range_end = 110.0
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.layers = WaterMirror.UNREFLECTED
		add_child(patch)


func finish() -> void:
	_look.set_shader_parameter(&"base_color", _map.colors.cliff_color)


## A solid stone about `size` metres across.
static func boulder(kind: int, size: float, look: Material) -> StaticBody3D:
	var mesh := RockForm.stone(kind)
	var body := StaticBody3D.new()
	PaintKit.add_mesh(body, mesh, look, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
	var points := RockForm.hull(kind)
	for index in points.size():
		points[index] *= size
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	PaintKit.add_shape(body, shape)
	return body
