class_name WaterLife
extends Node3D
## Color under water: plants, blossoms and bright stones on the bed wherever it is shallow enough to see, and schools of fish.
## Kinds grow in drifts of their own, with bare bed between them. Works for lakes, ponds and rivers, from what MapLand says about its water.

const PLANT: Shader = preload("res://shaders/water_life.gdshader")
const FISH: Shader = preload("res://shaders/fish.gdshader")
const PATCH: float = 24.0
const SIGHT: float = 75.0
const DEEPEST: float = 3.2 ## Below this, nobody sees the bed.
const PLANTS_PER_AREA: float = 0.75 ## Tries for each square metre of shallow water.

enum Kind { RIBBON, FEATHER, BROAD, BLOSSOM, STONES }

const TINTS: Dictionary[Kind, Array] = {
	Kind.RIBBON: [Color("a6d84a"), Color("5fc46a"), Color("d6dc58")],
	Kind.FEATHER: [Color("e0204c"), Color("c01c84"), Color("f0483c")],
	Kind.BROAD: [Color("f08a1c"), Color("e8502c"), Color("d8b020")],
	Kind.BLOSSOM: [Color("ff5aa8"), Color("ffd030"), Color("9a5cff"), Color("fff0f4")],
	Kind.STONES: [Color("28c4b8"), Color("f0dcae"), Color("f07050"), Color("5a84e8")],
}
const TALL: Dictionary[Kind, Vector2] = { ## Lowest and highest, in metres.
	Kind.RIBBON: Vector2(0.6, 1.5), Kind.FEATHER: Vector2(0.45, 1.0), Kind.BROAD: Vector2(0.4, 0.8), Kind.BLOSSOM: Vector2(0.3, 0.5), Kind.STONES: Vector2(0.3, 0.6)}
const SCALES: Array[Color] = [Color(1.0, 0.42, 0.10, 1.0), Color(1.0, 0.72, 0.12, 0.0), Color(0.16, 0.52, 1.0, 0.5), Color(0.95, 0.20, 0.22, 1.0), Color(0.25, 0.85, 0.80, 0.0), Color(1.0, 0.80, 0.25, 0.5)]

var _land: MapLand
var _random := RandomNumberGenerator.new()


func build(map: GameMap) -> void:
	_land = map.terrain
	_random.seed = map.map_seed + 870
	var spots := _shallows(map.water_life)
	_plant(spots, map.map_seed)
	_release(spots, map.water_life)


## Places under water as x, z and depth.
func _shallows(share: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	var half := Vector2(_land.size_x, _land.size_z) * 0.49
	var squares := _land.along_shore(-26.0, -1.5) if _land.lake != null else PackedVector2Array()
	for attempt in int((half.x * half.y * 4.0 if _land.lake == null else squares.size() * 64.0) * PLANTS_PER_AREA * share):
		var spot := Vector2(_random.randf_range(-half.x, half.x), _random.randf_range(-half.y, half.y)) if squares.is_empty() \
				else squares[_random.randi() % squares.size()] + Vector2(_random.randf(), _random.randf()) * 8.0
		if _land.lake != null:
			var away := _land.lake.from_shore(spot.x, spot.y)
			if away > -1.5 or away < -26.0:
				continue
		elif _land.river == null or not _land.streams.is_empty() or not _land.has_water(spot.y) or _land.river.distance(spot.x, spot.y) > 4.0 or (_land.river.has_source_fall and spot.y > _land.river.fall_foot):
			continue
		if _land.detail_noise(spot.x * 0.55 + 31.0, spot.y * 0.55) < -0.12:
			continue # Bare bed between the drifts.
		var deep := _deep(spot.x, spot.y)
		if deep > 0.3 and deep < DEEPEST:
			found.append(Vector3(spot.x, spot.y, deep))
	for run in _land.streams: # Most tries above miss a stream, so each gets some of its own. Nothing holds on in rapids.
		for attempt in int(run.points.size() * 5.0 * share):
			var index := _random.randi_range(2, run.points.size() - 1)
			var spot := run.points[index] + run.way_at(index).orthogonal() * _random.randf_range(-0.85, 0.85) * run.halves[index]
			var there := run.nearest(spot.x, spot.y)
			var deep := there.y - RiverRun.bed(there)
			if run.falls[index] < 0.05 and deep > 0.3 and _land.detail_noise(spot.x * 1.1 + 31.0, spot.y * 1.1) > -0.05:
				found.append(Vector3(spot.x, spot.y, deep))
	return found


## Metres of water here. A lake knows its own bed, which is much quicker than asking the whole land.
func _deep(x: float, z: float) -> float:
	if not _land.streams.is_empty():
		var there := _land.stream_at(x, z)
		if there.x < 0.7 and (_land.lake == null or _land.lake.from_shore(x, z) > 0.0):
			return there.y - RiverRun.bed(there)
	if _land.lake != null:
		return _land.lake.level - _land.lake.carve(_land.lake.level + 1.0, x, z)
	return _land.water_level(x, z) - _land.height_at(x, z)


func _plant(spots: PackedVector3Array, map_seed: int) -> void:
	var look := PaintKit.bare_material(PLANT)
	look.set_shader_parameter(&"noise", PaintKit.NOISE)
	var groups: Dictionary[Vector3i, Array] = {}
	for spot in spots:
		var region := _land.detail_noise(spot.x * 0.3 - 70.0, spot.y * 0.3 + 12.0) * 1.5 + _random.randf_range(-0.16, 0.16)
		var kind := Kind.RIBBON
		if _random.randf() < 0.13:
			kind = Kind.STONES
		elif spot.z < 0.55 or region > 0.42:
			kind = Kind.BLOSSOM
		elif region < -0.22:
			kind = Kind.FEATHER
		elif region > 0.12:
			kind = Kind.BROAD
		groups.get_or_add(Vector3i(floori(spot.x / PATCH), floori(spot.y / PATCH), kind), []).append(spot)
	var shapes: Dictionary[int, ArrayMesh] = {}
	for kind: Kind in Kind.values():
		shapes[kind] = _shape(kind, map_seed + kind)
	for cell in groups:
		var middle := Vector3((cell.x + 0.5) * PATCH, 0.0, (cell.y + 0.5) * PATCH)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = shapes[cell.z]
		many.instance_count = groups[cell].size()
		var tints: Array = TINTS[cell.z]
		for index in groups[cell].size():
			var spot: Vector3 = groups[cell][index]
			var tall := minf(_random.randf_range(TALL[cell.z].x, TALL[cell.z].y), spot.z * 0.8)
			var stand := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * tall), Vector3(spot.x, _land.water_level(spot.x, spot.y) - spot.z - 0.03, spot.y) - middle)
			many.set_instance_transform(index, stand)
			# Neighbors share a color, so a drift reads as one.
			var pick := int(absf(_land.detail_noise(spot.x * 0.4 + 9.0, spot.y * 0.4)) * 7.0 + _random.randf() * 0.8) % tints.size()
			var tint := (tints[pick] as Color).lerp(tints[_random.randi() % tints.size()], 0.15).darkened(_random.randf() * 0.15).srgb_to_linear()
			many.set_instance_custom_data(index, Color(tint.r, tint.g, tint.b, _random.randf()))
		_show(many, look, middle, SIGHT)


## Schools keep to water that is deep enough all around their circle.
func _release(spots: PackedVector3Array, share: float) -> void:
	if spots.is_empty():
		return
	var look := PaintKit.bare_material(FISH)
	look.set_shader_parameter(&"noise", PaintKit.NOISE)
	var shape := _fish_shape()
	var schools: Array[Vector3] = []
	var wanted := int(clampf(spots.size() / 90.0, 3.0, 60.0) * share)
	for attempt in wanted * 14:
		if schools.size() >= wanted:
			break
		var spot := spots[_random.randi() % spots.size()]
		var around := _random.randf_range(0.9, 2.6) if _land.lake != null and _land.lake.from_shore(spot.x, spot.y) < -1.0 else _random.randf_range(0.4, 1.1)
		var least := spot.z
		for way in 6:
			var beside := Vector2(spot.x, spot.y) + Vector2.from_angle(way * TAU / 6.0) * around * 1.25
			least = minf(least, _deep(beside.x, beside.y))
		if least < 0.42 or schools.any(func(other: Vector3) -> bool: return Vector2(other.x - spot.x, other.y - spot.y).length() < around * 2.0):
			continue
		schools.append(spot)
		var count := _random.randi_range(4, 9)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		many.mesh = shape
		many.instance_count = count
		var scales := SCALES[_random.randi() % SCALES.size()]
		var start := _random.randf() * TAU
		var pace := _random.randf_range(0.35, 0.6) / around * (1.0 if _random.randf() < 0.5 else -1.0)
		var length := minf(_random.randf_range(0.26, 0.55), least * 0.6)
		var top := _land.water_level(spot.x, spot.y)
		for index in count:
			var under := least * _random.randf_range(0.3, 0.55) # High enough in the water to be seen.
			many.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(0.0, top - under, 0.0)))
			many.set_instance_color(index, scales.lerp(Color(1.0, 0.8, 0.4, scales.a), _random.randf() * 0.15).srgb_to_linear())
			many.set_instance_custom_data(index, Color(start + index * 0.34 + _random.randf() * 0.2, around * _random.randf_range(0.7, 1.1), pace, length * _random.randf_range(0.75, 1.15)))
		many.custom_aabb = AABB(Vector3(-5.0, top - DEEPEST, -5.0), Vector3(10.0, DEEPEST, 10.0))
		_show(many, look, Vector3(spot.x, 0.0, spot.y), SIGHT * 0.75)


func _show(many: MultiMesh, look: Material, at: Vector3, sight: float) -> void:
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = many
	patch.material_override = look
	patch.position = at
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.visibility_range_end = sight
	patch.layers = WaterMirror.UNREFLECTED
	patch.extra_cull_margin = 0.4
	add_child(patch)


# --- Shapes, one metre tall ---

func _shape(kind: Kind, from_seed: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = from_seed
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		Kind.RIBBON:
			for blade in 18:
				var way := Vector3.RIGHT.rotated(Vector3.UP, blade * 2.4)
				_leaf(tool, way * random.randf_range(0.02, 0.5), way, random.randf_range(0.65, 1.0), random.randf_range(0.1, 0.35), 0.035, 0.85, 4)
		Kind.FEATHER:
			for stem in 7:
				var foot := Vector3.RIGHT.rotated(Vector3.UP, stem * 2.4) * 0.09 * stem
				var tall := random.randf_range(0.65, 1.0)
				for ring in 8:
					var share := (ring + 1) / 8.0
					for side in 4:
						var way := Vector3.RIGHT.rotated(Vector3.UP, side * PI * 0.5 + ring * 0.6)
						_leaf(tool, foot + Vector3.UP * tall * share * 0.88, way, 0.07, lerpf(0.2, 0.07, share), 0.03, lerpf(0.6, 1.0, share), 1, tall * share)
				_leaf(tool, foot, Vector3.RIGHT.rotated(Vector3.UP, stem), tall, 0.0, 0.014, 0.5, 3)
		Kind.BROAD:
			for bush in 4:
				var foot := Vector3.RIGHT.rotated(Vector3.UP, bush * 2.4) * 0.3 * bush * 0.6
				var big := random.randf_range(0.6, 1.0)
				for leaf in 9:
					var way := Vector3.RIGHT.rotated(Vector3.UP, leaf * 2.4 + bush)
					var inner := leaf / 9.0
					_leaf(tool, foot + way * 0.02, way, lerpf(0.4, 0.95, inner) * big, lerpf(0.34, 0.1, inner) * big, 0.06 * big, 0.95, 3)
		Kind.BLOSSOM:
			for flower in 11:
				var foot := Vector3.RIGHT.rotated(Vector3.UP, flower * 2.4) * (0.1 + flower * 0.065)
				var tall := random.randf_range(0.5, 1.0)
				_leaf(tool, foot, Vector3.RIGHT, tall, 0.0, 0.016, 0.0, 2)
				for leaf in 3:
					_leaf(tool, foot, Vector3.RIGHT.rotated(Vector3.UP, leaf * 2.1 + flower), 0.25, 0.2, 0.05, 0.0, 2)
				for petal in 6:
					_leaf(tool, foot + Vector3.UP * tall, Vector3.RIGHT.rotated(Vector3.UP, petal * TAU / 6.0), 0.07, 0.19, 0.075, 1.0, 2, tall)
		Kind.STONES:
			for stone in 6:
				var at := Vector3.RIGHT.rotated(Vector3.UP, stone * 2.4) * (0.12 + stone * 0.11)
				_ball(tool, at, Vector3(random.randf_range(0.1, 0.2), random.randf_range(0.06, 0.12), random.randf_range(0.1, 0.18)), random.randf_range(0.8, 1.15))
	tool.index()
	return tool.commit()


## A leaf that rises `up` and leans out by `out`, widest in the middle. `own` is how much of the plant's color it takes, `from` how high its root sways.
func _leaf(tool: SurfaceTool, foot: Vector3, way: Vector3, up: float, out: float, wide: float, own: float, steps: int, from: float = 0.0) -> void:
	var side := way.cross(Vector3.UP) * wide
	var rows: Array[Vector3] = []
	for step in steps + 1:
		var share := step / float(steps)
		rows.append(foot + Vector3.UP * up * sin(share * PI * 0.5) + way * out * share * share)
	var normal := (Vector3.UP * 0.6 + way * 0.4).normalized()
	for step in steps:
		var a := step / float(steps)
		var b := (step + 1) / float(steps)
		var wide_a := sin(lerpf(0.35, PI, a) ) if steps > 1 else 1.0
		var wide_b := sin(lerpf(0.35, PI, b)) if steps > 1 else 0.0
		for corner: Array in [[a, -wide_a, step], [a, wide_a, step], [b, wide_b, step + 1], [a, -wide_a, step], [b, wide_b, step + 1], [b, -wide_b, step + 1]]:
			var light := lerpf(0.55, 1.15, corner[0])
			tool.set_normal(normal)
			tool.set_color(Color(light, light, light, own))
			tool.set_uv(Vector2(0.0, maxf(from, rows[corner[2]].y)))
			tool.add_vertex(rows[corner[2]] + side * corner[1])


func _ball(tool: SurfaceTool, at: Vector3, size: Vector3, light: float) -> void:
	for ring in 4:
		for spoke in 8:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var high := (ring + corner.y) / 4.0 * PI * 0.5
				var turn := (spoke + corner.x) * TAU / 8.0
				var out := Vector3(cos(turn) * cos(high), sin(high), sin(turn) * cos(high))
				tool.set_normal(out)
				tool.set_color(Color(light, light, light, 1.0))
				tool.set_uv(Vector2.ZERO)
				tool.add_vertex(at + out * size)


## One metre from nose to tail, nose toward +Z.
func _fish_shape() -> ArrayMesh:
	const HIGH: Array[float] = [0.01, 0.085, 0.135, 0.155, 0.135, 0.09, 0.05, 0.03]
	const WIDE: Array[float] = [0.01, 0.055, 0.08, 0.085, 0.07, 0.045, 0.022, 0.01]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color.WHITE)
	for ring in 7:
		for spoke in 8:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var row := ring + corner.y
				var turn := (spoke + corner.x) * TAU / 8.0
				tool.set_normal(Vector3(cos(turn), sin(turn), 0.0))
				tool.set_uv(Vector2(row * 0.11, sin(turn) * 0.5 + 0.5))
				tool.add_vertex(Vector3(cos(turn) * WIDE[row], sin(turn) * HIGH[row], 0.5 - row * 0.11))
	var tail := -0.27
	for fin: Array in [
			[Vector3(0, 0, tail), Vector3(0, 0.19, -0.5), Vector3(0, 0.0, -0.4)], [Vector3(0, 0, tail), Vector3(0, 0.0, -0.4), Vector3(0, -0.17, -0.5)],
			[Vector3(0, 0.13, 0.2), Vector3(0, 0.25, 0.0), Vector3(0, 0.09, -0.12)],
			[Vector3(0.06, -0.03, 0.22), Vector3(0.21, -0.07, 0.06), Vector3(0.07, -0.05, 0.08)], [Vector3(-0.06, -0.03, 0.22), Vector3(-0.21, -0.07, 0.06), Vector3(-0.07, -0.05, 0.08)]]:
		for point: Vector3 in fin:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(0.5 - point.z, 0.9))
			tool.add_vertex(point)
	tool.index()
	return tool.commit()
