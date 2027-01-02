class_name RockForm
extends RefCounted
## The broken shape and look of all natural rock on a map: cliffs, ledges, fallen pieces and boulders. The pictures behind it come
## from tools/material_kit/make_crags.py: the same breaks shape the rock here and give it its fine relief in cliff.gdshaderinc,
## so what sticks out also looks as if it does.

## What the rock is like: hard and jointed, as in mountains, or in level layers, as in dry lands.
enum Kind { JOINTED, LAYERED }

## Metres the picture covers. The same as CRAG_WIDE and CRAG_TALL in cliff.gdshaderinc.
const WIDE: float = 32.0
const TALL: float = 16.0
## Metres from the deepest hollow to the outermost edge.
const RANGE: float = 3.0
const SHADER: Shader = preload("res://shaders/cliff.gdshader")
const FORM: CompressedTexture2DArray = preload("res://art/materials/crag.png")
const LEAN: CompressedTexture2DArray = preload("res://art/materials/crag_lean.png")
const SHAPE: Texture2D = preload("res://art/materials/crag_shape.png")
const STONES: int = 6

static var _heights := PackedFloat32Array()
static var _columns: int
static var _rows: int
static var _stones: Array[ArrayMesh] = []
static var _rubble: Array[ArrayMesh] = []
static var _pebbles: Array[ArrayMesh] = []
static var _hulls: Array[PackedVector3Array] = []


## Read the picture once, before any thread asks for `out_at`.
static func prepare() -> void:
	if not _heights.is_empty():
		return
	var picture := SHAPE.get_image()
	if picture.is_compressed():
		picture.decompress()
	picture.convert(Image.FORMAT_L8)
	_columns = picture.get_width()
	_rows = picture.get_height() / 2
	var bytes := picture.get_data()
	var found := PackedFloat32Array()
	for index in _columns * _rows * 2:
		found.append((bytes[index] / 255.0 - 0.5) * RANGE)
	_heights = found


## How far the rock sticks out here, in metres, on both sides of 0. `along` and `up` are metres on the face, `dip` how much its layers climb.
static func out_at(along: float, up: float, kind: Kind, dip: float) -> float:
	var u := fposmod(along / WIDE, 1.0) * _columns
	var v := fposmod((up + along * dip) / TALL, 1.0) * _rows
	var column := int(u) % _columns
	var row := int(v) % _rows
	u -= int(u)
	v -= int(v)
	var first := kind * _rows
	var next := (column + 1) % _columns
	var over := (first + (row + 1) % _rows) * _columns
	var here := (first + row) * _columns
	var heights := _heights # Asked for once: threads that share it would otherwise wait for each other four times.
	return lerpf(lerpf(heights[here + column], heights[here + next], u), lerpf(heights[over + column], heights[over + next], u), v)


## How much larger the breaks of tall walls and drops are than those of ledges. Small ones would look like bricks there.
const WALL_SIZE: float = 2.7


## The look of a map's rock. `loose` is for pieces that lie about: they have no face to measure along, so the breaks wrap around them.
static func look(map: GameMap, loose: bool = false, size: float = 1.0) -> ShaderMaterial:
	return PaintKit.material(SHADER, {&"surfaces": PaintKit.SURFACES, &"bumps": PaintKit.BUMPS, &"crag_form": FORM, &"crag_lean": LEAN,
		&"rim_amount": 0.1, &"crag": 1.0, &"surface_kind": PaintKit.Surface.ROCK, &"moss_color": map.colors.moss_color, &"moss_amount": map.moss_amount,
		&"crag_kind": map.rock_kind, &"crag_dip": map.rock_dip, &"crag_loose": loose, &"crag_size": size, &"damp_rock": map.damp_rock})


## One of a few broken stones, about 1 metre across, lying on its flattest side at height 0.
static func stone(index: int) -> ArrayMesh:
	if _stones.is_empty():
		for number in STONES:
			_stones.append(_break_stone(number))
	return _stones[index % STONES]


## The same stones for lying about by the hundred, where each is less than knee-high: a quarter of the triangles.
static func rubble(index: int) -> ArrayMesh:
	if _rubble.is_empty():
		for number in STONES:
			_rubble.append(_break_stone(number, 14, 8))
	return _rubble[index % STONES]


## And for pebbles no larger than a hand, with a tenth of them.
static func pebble(index: int) -> ArrayMesh:
	if _pebbles.is_empty():
		for number in STONES:
			_pebbles.append(_break_stone(number, 9, 5))
	return _pebbles[index % STONES]


## The few corners that make such a stone solid.
static func hull(index: int) -> PackedVector3Array:
	if _hulls.is_empty():
		for number in STONES:
			_hulls.append((stone(number).create_convex_shape(true, true) as ConvexPolygonShape3D).points)
	return _hulls[index % STONES].duplicate()


## A lump with flat pieces split off it, along the same few directions as in the cliffs.
static func _break_stone(number: int, around: int = 28, rings: int = 16) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 400 + number
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = around
	ball.rings = rings
	var arrays := ball.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var stretch := Vector3(random.randf_range(1.1, 1.5), random.randf_range(0.85, 1.25), random.randf_range(1.0, 1.25))
	var turn := Basis.from_euler(Vector3(random.randf_range(-0.3, 0.3), random.randf() * TAU, random.randf_range(-0.3, 0.3)))
	var cuts: Array[Plane] = []
	for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		cuts.append(Plane((turn * (way + Vector3(random.randfn(), random.randfn(), random.randfn()) * 0.2)).normalized(), random.randf_range(0.25, 0.36)))
	for cut in 15:
		cuts.append(Plane(Vector3(random.randfn(), random.randfn() * 0.8, random.randfn()).normalized(), random.randf_range(0.29, 0.40)))
	var low := INF
	for index in points.size():
		var point := points[index]
		for cut in cuts:
			point -= cut.normal * maxf(cut.distance_to(point), 0.0)
		points[index] = point * stretch
		low = minf(low, points[index].y)
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(0, corners.size(), 3):
		var a := points[corners[index]]
		var b := points[corners[index + 1]]
		var c := points[corners[index + 2]]
		var normal := (c - a).cross(b - a)
		if normal.length_squared() < 1e-10:
			continue
		for point: Vector3 in [a, b, c]:
			tool.set_normal(normal.normalized())
			tool.set_uv(Vector2.ZERO)
			tool.add_vertex(point - Vector3.UP * low)
	return tool.commit()
