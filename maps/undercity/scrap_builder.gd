class_name ScrapBuilder
extends RefCounted
## Gathers thousands of plates, pipes and rusty sheets into a few big meshes, so a whole slum
## costs little to draw. Add pieces, then call `finish` once. Things that repeat, such as drums and
## bolts, are modeled once with `make_prop` and then placed with `put`, which draws copies of one mesh.

const CELL: float = 26.0 # Pieces this close together share a mesh.

const METAL := Vector2(0.9, 0.62) # How metallic, and how rough.
const WOOD := Vector2(0.0, 0.88)
const DULL := Vector2(0.0, 0.9) # Brick, concrete, soil, glass: anything plain that is not wood.
const CLOTH := Vector2(0.0, 0.97)

const WOODEN: Array[String] = ["crate", "board", "old_crate", "wagon", "wood_awning", "shutters"] # Props that are never twice the same brown.

## What the next pieces are made of.
var stuff: Vector2 = METAL
## Keeps everything in one mesh, for small or moving things.
var whole: bool = false

var _props: Dictionary[String, Array] = {} # Mesh, how far away it is still drawn, and its look.
var _copies: Dictionary[String, Array] = {} # Prop and square, to an array of [transform, color].
var _tools: Dictionary[String, SurfaceTool] = {}
var _looks: Dictionary[String, Material] = {}
var _solid: StaticBody3D


## A look for glowing pieces, named so that pieces of the same color share a mesh.
func add_look(title: String, look: Material) -> void:
	_looks[title] = look


func box(place: Transform3D, size: Vector3, color: Color, look: String = "paint") -> void:
	var tool := _tool_at(place.origin, look)
	if stuff == WOOD:
		tool.set_uv(stuff)
		Timber.add(tool, place, size, color)
		return
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var across := Vector3.ZERO
			across[(axis + 1) % 3] = half[(axis + 1) % 3]
			var up := Vector3.ZERO
			up[(axis + 2) % 3] = half[(axis + 2) % 3]
			_face(tool, place * (out * half), place.basis * out, place.basis * across, place.basis * up, color)


## A folded metal sheet facing local Z, seen from both sides. The folds run up and down.
func sheet(place: Transform3D, wide: float, tall: float, color: Color) -> void:
	var tool := _tool_at(place.origin, "paint")
	var folds := maxi(int(wide / 0.17), 4)
	var each := wide / folds
	for fold in folds:
		var lean := 0.045 if fold % 2 == 0 else -0.045
		var middle := place * Vector3((fold + 0.5) * each - wide * 0.5, 0.0, 0.0)
		var across := place.basis * Vector3(each * 0.5, 0.0, lean * 0.5)
		var out := (place.basis * Vector3(-lean, 0.0, each)).normalized()
		var up := place.basis * Vector3(0.0, tall * 0.5, 0.0)
		_face(tool, middle, out, across, up, color)
		_face(tool, middle, -out, across, up, color.darkened(0.2))


## A round pipe, drum or tank between two points.
func pipe(from: Vector3, to: Vector3, radius: float, color: Color, sides: int = 8, look: String = "paint", top: float = -1.0) -> void:
	var tool := _tool_at((from + to) * 0.5, look)
	if stuff == WOOD and look == "paint":
		tool.set_uv(stuff)
		Timber.add_pole(tool, from, to, radius, color, sides, top)
		return
	var along := (to - from).normalized()
	var a := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := along.cross(a)
	var end := radius if top < 0.0 else top
	var paint := color.srgb_to_linear()
	for side in sides:
		var one := a * cos(side * TAU / sides) + b * sin(side * TAU / sides)
		var two := a * cos((side + 1) * TAU / sides) + b * sin((side + 1) * TAU / sides)
		_corner_quad(tool, [from + one * radius, from + two * radius, to + two * end, to + one * end], [one, two, two, one], one + two, paint)
		_triangle(tool, to, to + one * end, to + two * end, along, paint)
		_triangle(tool, from, from + one * radius, from + two * radius, -along, paint)


## A solid with this outline seen from the side, as z and y. It narrows from `low` at the bottom to
## `high` at the top, both half widths. Made for car bodies.
func loft(place: Transform3D, outline: PackedVector2Array, low: float, high: float, color: Color, look: String = "paint") -> void:
	var tool := _tool_at(place.origin, look)
	var paint := color.srgb_to_linear()
	var bottom := INF
	var top := -INF
	for point in outline:
		bottom = minf(bottom, point.y)
		top = maxf(top, point.y)
	var sides: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for point in outline:
		var half := lerpf(low, high, (point.y - bottom) / (top - bottom))
		sides[0].append(place * Vector3(-half, point.y, point.x))
		sides[1].append(place * Vector3(half, point.y, point.x))
	var corners := Geometry2D.triangulate_polygon(outline)
	for index in range(0, corners.size(), 3):
		for side in 2:
			_triangle(tool, sides[side][corners[index]], sides[side][corners[index + 1]], sides[side][corners[index + 2]],
					place.basis * Vector3(-1.0 if side == 0 else 1.0, 0.0, 0.0), paint)
	var spin := -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	for index in outline.size():
		var next := (index + 1) % outline.size()
		var edge := outline[next] - outline[index]
		var out := (place.basis * Vector3(0.0, -edge.x, edge.y) * spin).normalized()
		_corner_quad(tool, [sides[0][index], sides[1][index], sides[1][next], sides[0][next]], [out, out, out, out], out, paint)


## A slack cable between two points.
func cable(from: Vector3, to: Vector3, sag: float, color: Color, thick: float = 0.025) -> void:
	var before := from
	for step in range(1, 9):
		var share := step / 8.0
		var next := from.lerp(to, share) - Vector3.UP * sag * 4.0 * share * (1.0 - share)
		pipe(before, next, thick, color, 4)
		before = next


## Boards side by side, facing local Z, uneven in length, tone and tilt.
func planks(place: Transform3D, wide: float, tall: float, color: Color, random: RandomNumberGenerator) -> void:
	var before := stuff
	stuff = WOOD
	color = Timber.kind(color, Timber.number_at(place.origin))
	var x := -wide * 0.5
	while x < wide * 0.5 - 0.05:
		var board := minf(random.randf_range(0.14, 0.27), wide * 0.5 - x)
		var length := tall * random.randf_range(0.86, 1.05)
		var turn := Basis(Vector3.BACK, random.randf_range(-0.025, 0.025))
		box(place * Transform3D(turn, Vector3(x + board * 0.5, (length - tall) * 0.5, random.randf_range(-0.015, 0.02))),
				Vector3(board - 0.015, length, 0.035), color.darkened(random.randf() * 0.2))
		x += board
	stuff = before


## Cloth or tarpaulin hung between four corners, given in order around the edge.
func cloth(corners: Array[Vector3], sag: float, color: Color) -> void:
	var before := stuff
	stuff = CLOTH
	var tool := _tool_at(corners[0], "paint")
	var steps := 6
	var points: Array[Vector3] = []
	for row in steps + 1:
		for column in steps + 1:
			var a := column / float(steps)
			var b := row / float(steps)
			var point := corners[0].lerp(corners[1], a).lerp(corners[3].lerp(corners[2], a), b)
			points.append(point - Vector3.UP * sag * (sin(a * PI) * sin(b * PI) + 0.12 * sin(a * 14.0 + b * 5.0)))
	for row in steps:
		for column in steps:
			var first := row * (steps + 1) + column
			var square: Array[Vector3] = [points[first], points[first + 1], points[first + steps + 2], points[first + steps + 1]]
			var out := (square[2] - square[0]).cross(square[1] - square[3]).normalized()
			for side: float in [1.0, -1.0]:
				var normal := out * side
				_corner_quad(tool, square, [normal, normal, normal, normal], normal, color.srgb_to_linear())
	stuff = before


## Turns everything added so far into one mesh that `put` can repeat.
func take_mesh() -> ArrayMesh:
	var mesh: ArrayMesh = null
	for key in _tools:
		mesh = _tools[key].commit(mesh)
	_tools.clear()
	return mesh


func make_prop(title: String, mesh: ArrayMesh, sight: float, look: String = "paint") -> void:
	_props[title] = [mesh, sight, look]


## Makes a prop out of a downloaded model, painted like everything else. `tones` says how light each
## of the model's materials is and what it is made of, by a word in the material's name.
func model_prop(title: String, path: String, sight: float, tones: Dictionary[String, Array], look: String = "paint") -> void:
	var scene := (load(path) as PackedScene).instantiate()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var tone: Array = [1.0, WOOD]
			var paint := part.mesh.surface_get_material(surface)
			for word in tones:
				if paint != null and paint.resource_name.contains(word):
					tone = tones[word]
			var arrays := part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				tool.set_color(Color(tone[0], tone[0], tone[0]))
				tool.set_normal(part.transform.basis * normals[index])
				tool.set_uv(tone[1])
				tool.add_vertex(part.transform * points[index])
	scene.free()
	tool.index()
	make_prop(title, tool.commit(), sight, look)


## Lets this builder place the props another one has made.
func borrow_props(other: ScrapBuilder) -> void:
	_props = other._props


func put(title: String, place: Transform3D, color: Color) -> void:
	if title in WOODEN:
		color = Timber.vary(Timber.kind(color, Timber.number_at(place.origin)), Timber.number_at(place.origin * 1.7))
	var key := "%s %d %d" % [title, floori(place.origin.x / CELL), floori(place.origin.z / CELL)]
	_copies.get_or_add(key, []).append([place, color.srgb_to_linear()])


## An unseen block that stops people.
func wall(place: Transform3D, size: Vector3) -> void:
	if _solid == null:
		_solid = StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	PaintKit.add_shape(_solid, shape, place)


func finish(parent: Node3D) -> void:
	for key in _tools:
		var look := key.get_slice(" ", 0)
		var made := PaintKit.add_mesh(parent, _tools[key].commit(), _looks[look])
		if look != "paint":
			made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for key in _copies:
		var prop: Array = _props[key.get_slice(" ", 0)]
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.use_colors = true
		copies.mesh = prop[0]
		copies.instance_count = _copies[key].size()
		for index in _copies[key].size():
			copies.set_instance_transform(index, _copies[key][index][0])
			copies.set_instance_color(index, _copies[key][index][1])
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = copies
		drawn.material_override = _looks[prop[2]]
		drawn.visibility_range_end = prop[1]
		if prop[1] < 40.0: # Too small for their shadows to be missed.
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(drawn)
	_copies.clear()
	if _solid != null:
		parent.add_child(_solid)
	_tools.clear()


func _tool_at(place: Vector3, look: String) -> SurfaceTool:
	if whole:
		place = Vector3.ONE
	var cell := CELL if absf(place.x) < 45.0 and absf(place.z) < 65.0 else 130.0
	var key := "%s %.0f %d %d" % [look, cell, floori(place.x / cell), floori(place.z / cell)]
	if not _tools.has(key):
		_tools[key] = SurfaceTool.new()
		_tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		Timber.prepare(_tools[key])
	return _tools[key]


func _face(tool: SurfaceTool, middle: Vector3, out: Vector3, across: Vector3, up: Vector3, color: Color) -> void:
	_corner_quad(tool, [middle - across - up, middle + across - up, middle + across + up, middle - across + up],
			[out, out, out, out], out, color.srgb_to_linear())


func _corner_quad(tool: SurfaceTool, corners: Array[Vector3], normals: Array[Vector3], out: Vector3, paint: Color) -> void:
	var order := [0, 1, 2, 0, 2, 3]
	if (corners[2] - corners[0]).cross(corners[1] - corners[0]).dot(out) < 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for index: int in order:
		tool.set_color(paint)
		tool.set_normal(normals[index])
		tool.set_uv(stuff)
		tool.add_vertex(corners[index])


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3, paint: Color) -> void:
	var points: Array[Vector3] = [a, b, c]
	if (c - a).cross(b - a).dot(out) < 0.0:
		points = [a, c, b]
	for point in points:
		tool.set_color(paint)
		tool.set_normal(out)
		tool.set_uv(stuff)
		tool.add_vertex(point)
