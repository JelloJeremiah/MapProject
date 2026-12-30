class_name SlabRock
extends Node3D
## Dresses steep land in great slabs of rock with flat sides and sharp edges, all leaning the same way as layers of real rock do,
## and lets the grass above hang over their tops. The pieces are modeled: art/models/crags/build.py.
## MapCliffs uses it for the walls and drops around a map, and LandForms for bluffs, gorges and spires.

const PIECES: String = "res://props/crags/crags.glb"
const CELL: float = 40.0 # Pieces this close together are drawn as one.
const PLAIN: float = 0.7 # Stored lightness of plain rock in the models. Their edges are lighter.
const STEP: float = 0.5 # Metres between the points of an edge.
## Where the rock of a wall begins, as an `edge_distance`. People stay inside 0.9.
const FOOT: float = 0.915

static var _kinds: Dictionary[String, Array] = {} # "slab", "boulder" and "spire": points, normals, colors and corners of the solid shape.


## Everything of one square, before it becomes a mesh.
class Heap:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var body: StaticBody3D
	var seen_by_camera: bool = false


var _map: GameMap
var _land: MapLand
var _look: ShaderMaterial
var _random := RandomNumberGenerator.new()
var _lean: float # How far the layers of this map's rock lean, in radians.
var _heaps: Dictionary[Vector3i, Heap] = {}
var _wander := FastNoiseLite.new()


func build(map: GameMap) -> void:
	_map = map
	_land = map.terrain
	_random.seed = map.map_seed + 620
	_wander.seed = map.map_seed + 621
	_wander.frequency = 0.09
	_lean = _random.randf_range(0.2, 0.34) * (1.0 if _random.randf() < 0.5 else -1.0)
	_look = rock_look()


## Calm rock: hardly any pattern, because the slabs themselves are the pattern.
static func rock_look() -> ShaderMaterial:
	var look := PaintKit.paint(Color.WHITE, PaintKit.Surface.ROCK)
	look.set_shader_parameter(&"calm_rock", 1.0)
	look.set_shader_parameter(&"surface_scale", 2.6)
	look.set_shader_parameter(&"surface_depth", 0.55)
	look.set_shader_parameter(&"rim_amount", 0.15)
	return look


## A loose boulder about `size` metres across half its width, as a body to put down.
static func boulder(color: Color, size: float, random: RandomNumberGenerator, look: Material) -> StaticBody3D:
	var kinds := _pieces("boulder")
	var one: Array = kinds[random.randi() % kinds.size()]
	var heap := Heap.new()
	var place := Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size * 2.0), Vector3.DOWN * size * 0.35)
	_pour(heap, one, place, color.srgb_to_linear(), INF)
	var body := StaticBody3D.new()
	PaintKit.add_shape(body, _solid(one, place, INF))
	PaintKit.add_mesh(body, _mesh(heap), look)
	return body


## Slabs along a line of cliff, stones at its foot and grass hanging over its top.
func line_edge(edge: LandForms.Edge) -> void:
	var count := edge.tops.size()
	var high := PackedFloat32Array()
	var levels := PackedFloat32Array()
	var reach := PackedFloat32Array() # How far the rock stands out beyond the edge.
	for index in count:
		var top := edge.tops[index]
		levels.append(_land.height_at(top.x - edge.out[index].x * 0.7, top.y - edge.out[index].y * 0.7))
		var foot := top + edge.out[index] * (edge.steep + 0.5)
		high.append(levels[index] - _land.height_at(foot.x, foot.y))
		reach.append(edge.steep * 0.75 + 0.45)
	var at := 0
	while at < count - 1:
		var tall := high[at]
		if tall < 0.9 or edge.open[at] == 1:
			at += 1
			continue
		var wide := clampf(tall * _random.randf_range(0.5, 0.85), 1.5, 4.6)
		if edge.open[mini(at + 4, count - 1)] == 1 or edge.open[maxi(at - 4, 0)] == 1:
			wide = minf(wide, 1.6) # Beside a ramp, only narrow ones.
		var thick := maxf(1.2, edge.steep * 1.05) * _random.randf_range(0.9, 1.25)
		var out := edge.out[at]
		var foot := edge.tops[at] + out * (edge.steep * 0.55 + _random.randf_range(-0.12, 0.2))
		var deep := 0.8
		var top := levels[at] - 0.05
		var crest := _random.randf() < 0.16 # Some stand up through the grass.
		var turn := _stand(out, _lean * _random.randf_range(0.7, 1.25), _random.randf_range(0.02, 0.1))
		var size := Vector3(wide * 1.25, tall + deep + (_random.randf_range(0.5, 1.1) if crest else 0.7), thick)
		var place := Transform3D(turn * Basis.from_scale(size), Vector3(foot.x, top - tall - deep, foot.y))
		_add("slab", place, _tint(edge.tops[at]), INF if crest else top, true)
		if _random.randf() < 0.3 and edge.open[mini(at + 3, count - 1)] + edge.open[maxi(at - 3, 0)] == 0:
			var stone := edge.tops[at] + out * (edge.steep + (0.8 if edge.narrow else _random.randf_range(0.9, 1.8)))
			var big := _random.randf_range(0.5, 1.3) * minf(tall / 3.0, 1.3) * (0.7 if edge.narrow else 1.0)
			_add("boulder", Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(big, big * 0.8, big)),
					_land.ground(stone) - Vector3.UP * big * 0.15), _tint(stone), INF, true)
		at += maxi(int(wide * 0.62 / STEP), 1)
	_hang_grass(edge.tops, edge.out, levels, high, reach, edge.closed)


## Slabs over a wall or drop that MapCliffs has shaped, in rows from the foot up. Each leans out at its top, so the foot of the
## next one is tucked in behind it. The lowest row is solid and overhangs, so nobody climbs it; only the camera meets the others.
func dress(face: MapCliffs.Face) -> void:
	var stride := 7
	while stride < face.columns - 1 and face.along[stride] - face.along[0] < 3.0:
		stride += 1
	for column in range(0, face.columns - 1, stride):
		var row := 0
		var next := -INF
		var lifted := _random.randf_range(0.0, 2.4)
		while row < face.rows - 4:
			var index := column * face.rows + row
			var point := face.points[index]
			if face.cover[index] < 0.3 or point.y < next or _near_fall(point) or (not face.is_drop and _land.edge_distance(point.x, point.z) < FOOT):
				row += 1
				continue
			var higher := row + 1
			while higher < face.rows - 1 and face.points[column * face.rows + higher].distance_to(point) < 7.0:
				higher += 1
			var above := face.points[column * face.rows + higher]
			var up := (above - point).normalized()
			if up.y < 0.35: # Too flat to hold a slab.
				row += 1
				continue
			var lean := face.outward[column]
			var out := Vector3(-lean.x, 0.0, -lean.y)
			out = (out - up * out.dot(up)).normalized()
			var size := Vector3(_random.randf_range(5.0, 7.6), _random.randf_range(7.5, 10.5), _random.randf_range(2.2, 3.4))
			var turn := Basis(up.cross(out).normalized(), up, out)
			turn = turn * Basis(Vector3.BACK, _lean * _random.randf_range(0.7, 1.2)) * Basis(Vector3.RIGHT, _random.randf_range(0.1, 0.22))
			var lowest := next == -INF and not face.is_drop
			var forward := -0.5 if lowest else _random.randf_range(-0.5, 0.3)
			_add("slab", Transform3D(turn * Basis.from_scale(size), point - up * 1.6 + out * forward), _tint(Vector2(point.x, point.z)), INF, lowest)
			next = point.y + 4.6 + lifted
			lifted = 0.0
			row += 1


## Grass hanging over the upper edge of a drop at the end of a map.
func hang_over(lip: PackedVector2Array, inward: PackedVector2Array) -> void:
	var levels := PackedFloat32Array()
	var high := PackedFloat32Array()
	var out := PackedVector2Array()
	var reach := PackedFloat32Array()
	for index in lip.size():
		var back := lip[index] + inward[index] * 1.2
		levels.append(_land.height_at(back.x, back.y))
		high.append(0.0 if _near_fall(Vector3(lip[index].x, 0.0, lip[index].y)) or _land.wall_at(lip[index].x, lip[index].y) > 0.05 else 9.0)
		out.append(-inward[index])
		reach.append(0.5)
	_hang_grass(lip, out, levels, high, reach, false)


## A cluster of tall blades of rock.
func stand_spire(spot: Vector2, tall: float, solid: bool = true) -> void:
	var wide := tall * _random.randf_range(0.85, 1.15)
	var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(wide, tall, wide)), _land.ground(spot) - Vector3.UP * minf(tall * 0.06, 1.2))
	_add("spire", place, _tint(spot), INF, solid)


## Call when everything stands.
func finish() -> void:
	for key in _heaps:
		var heap := _heaps[key]
		var mesh := _mesh(heap)
		if heap.body == null:
			heap.body = StaticBody3D.new()
			heap.body.collision_mask = 0
		if heap.seen_by_camera:
			heap.body.collision_layer = MapCliffs.CAMERA_LAYER
			PaintKit.add_shape(heap.body, mesh.create_trimesh_shape())
		PaintKit.add_mesh(heap.body, mesh, _look)
		add_child(heap.body)
	_heaps.clear()


# --- Pieces ---

func _add(kind: String, place: Transform3D, color: Color, top: float, solid: bool) -> void:
	var kinds := _pieces(kind)
	var one: Array = kinds[_random.randi() % kinds.size()]
	var key := Vector3i(floori(place.origin.x / CELL), 1 if solid else 0, floori(place.origin.z / CELL))
	var heap: Heap = _heaps.get_or_add(key, Heap.new())
	_pour(heap, one, place, color.srgb_to_linear(), top)
	if not solid:
		heap.seen_by_camera = true
		return
	if heap.body == null:
		heap.body = StaticBody3D.new()
		heap.body.collision_mask = 0
		heap.body.set_meta(&"struck", "rock")
	if kind == "spire": # Several blades: one tapering block stands for them.
		var block := PackedVector3Array()
		for side in 8:
			var way := Vector3(cos(side * TAU / 8.0), 0.0, sin(side * TAU / 8.0))
			block.append(place * (way * 0.24))
			block.append(place * (way * 0.07 + Vector3.UP * 0.9))
		var shape := ConvexPolygonShape3D.new()
		shape.points = block
		PaintKit.add_shape(heap.body, shape)
		return
	PaintKit.add_shape(heap.body, _solid(one, place, top))


## Leaning with the layers and a little back, its face toward the open air.
func _stand(out: Vector2, lean: float, back: float) -> Basis:
	var ahead := Vector3(out.x, 0.0, out.y)
	return Basis(Vector3.UP.cross(ahead), Vector3.UP, ahead) * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, -back)


## The rock's color here: each piece a little different, lighter or darker, warmer or cooler.
func _tint(spot: Vector2) -> Color:
	var color := _map.colors.cliff_color.lerp(_map.colors.stone_color, 0.35)
	var tone := _random.randf_range(0.9, 1.12) + _wander.get_noise_2d(spot.x, spot.y) * 0.12
	var warm := _random.randf_range(-0.035, 0.035)
	return Color(color.r * tone + warm, color.g * tone, color.b * tone - warm).clamp()


func _near_fall(point: Vector3) -> bool:
	return _land.river != null and _land.river.distance(point.x, point.z) < 7.5 and _land.has_water(point.z)


static func _pieces(kind: String) -> Array:
	if _kinds.is_empty():
		var scene := (load(PIECES) as PackedScene).instantiate()
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var arrays := part.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var one: Array = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedVector3Array()]
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				one[0].append(points[index])
				one[1].append(normals[index])
				one[2].append(colors[index].r / PLAIN)
			var corners: Dictionary[Vector3, bool] = {}
			for point in points:
				corners[point.snapped(Vector3.ONE * 0.06)] = true
			one[3].append_array(corners.keys())
			_kinds.get_or_add(String(part.name).get_slice("_", 0), []).append(one)
		scene.free()
	return _kinds[kind]


## Adds one piece to a heap. Nothing of it stands above `top`, where the grass begins.
static func _pour(heap: Heap, one: Array, place: Transform3D, color: Color, top: float) -> void:
	var points: PackedVector3Array = one[0]
	var turned := place.basis.inverse().transposed()
	for index in points.size():
		var point := place * points[index]
		point.y = minf(point.y, top)
		heap.points.append(point)
		heap.normals.append((turned * one[1][index]).normalized())
		var tone: float = one[2][index]
		heap.colors.append(Color(color.r * tone, color.g * tone, color.b * tone))
		heap.uvs.append(Vector2.ZERO)


static func _solid(one: Array, place: Transform3D, top: float) -> ConvexPolygonShape3D:
	var corners := PackedVector3Array()
	for point: Vector3 in one[3]:
		var there := place * point
		there.y = minf(there.y, top)
		corners.append(there)
	var shape := ConvexPolygonShape3D.new()
	shape.points = corners
	return shape


static func _mesh(heap: Heap) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = heap.points
	arrays[Mesh.ARRAY_NORMAL] = heap.normals
	arrays[Mesh.ARRAY_COLOR] = heap.colors
	arrays[Mesh.ARRAY_TEX_UV] = heap.uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- The grass on top ---

## A thick edge of turf that reaches out over the rock and hangs down in ragged tongues, in the ground's own material and color.
func _hang_grass(tops: PackedVector2Array, out: PackedVector2Array, levels: PackedFloat32Array, high: PackedFloat32Array, reach: PackedFloat32Array, closed: bool) -> void:
	const FINE := 6 # Tongues to each step of the edge.
	const ROWS := 6
	if _map.hanging_grass <= 0.0:
		return
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var shown := PackedFloat32Array()
	var count := (tops.size() - 1) * FINE
	for index in count + 1:
		var step := mini(index / FINE, tops.size() - 2)
		var part := float(index - step * FINE) / FINE
		var top := tops[step].lerp(tops[step + 1], part)
		var way := out[step].lerp(out[step + 1], part).normalized()
		var level := lerpf(levels[step], levels[step + 1], part)
		var tall := lerpf(high[step], high[step + 1], part)
		var share := smoothstep(0.7, 2.0, tall)
		var wave := _wander.get_noise_2d(top.x * 2.2, top.y * 2.2)
		var far := (lerpf(reach[step], reach[step + 1], part) + wave * 0.35) * share
		var hang := (0.3 + maxf(wave + 0.25, 0.0) * 0.9 + (0.0 if index % 2 == 0 else _random.randf_range(0.04, 0.3)) + _random.randf() * 0.16) * share * _map.hanging_grass
		hang = minf(hang, tall * 0.45)
		var profile: Array[Vector2] = [Vector2(-1.3, -0.05), Vector2(-0.4, 0.09 * share), Vector2(far * 0.6, 0.1 * share), Vector2(far + 0.08, -0.06), Vector2(far + 0.2, -0.12 - hang * 0.45), Vector2(far + 0.16, -0.1 - hang)]
		var color := _land.color_at(top.x - way.x, top.y - way.y, level, 1.0, _map.colors).srgb_to_linear()
		for row in ROWS:
			var spot := top + way * profile[row].x
			points.append(Vector3(spot.x, level + profile[row].y, spot.y))
			var tone := 1.0 if row < 4 else 0.86 - 0.12 * (row - 4)
			colors.append(Color(color.r * tone, color.g * tone, color.b * tone))
		shown.append(share)
	for index in count:
		if shown[index] <= 0.0 and shown[index + 1] <= 0.0:
			continue
		var along := (points[(index + 1) * ROWS + 1] - points[index * ROWS + 1])
		var flips := along.cross(points[index * ROWS + 2] - points[index * ROWS + 1]).y > 0.0
		for row in ROWS - 1:
			var a := index * ROWS + row
			var quad := [a, a + ROWS, a + 1, a + ROWS, a + ROWS + 1, a + 1]
			if flips:
				quad = [a, a + 1, a + ROWS, a + ROWS, a + 1, a + ROWS + 1]
			indices.append_array(PackedInt32Array(quad))
	if indices.is_empty():
		return
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for index in range(0, indices.size(), 3):
		var normal := (points[indices[index + 2]] - points[indices[index]]).cross(points[indices[index + 1]] - points[indices[index]])
		if normal.y < 0.0 and normal.normalized().y < -0.5:
			normal = -normal
		for corner in 3:
			normals[indices[index + corner]] += normal
	for index in normals.size():
		normals[index] = normals[index].normalized() if normals[index] != Vector3.ZERO else Vector3.UP
	if closed:
		for row in ROWS: # No seam where the line meets itself.
			var joined := (normals[row] + normals[count * ROWS + row]).normalized()
			normals[row] = joined
			normals[count * ROWS + row] = joined
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var none := PackedVector2Array()
	none.resize(points.size())
	arrays[Mesh.ARRAY_TEX_UV] = none
	var open := none.duplicate()
	for index in open.size():
		open[index].y = smoothstep(0.0, 2.0, float(index % ROWS)) # In full light, but its inner edge melts into the ground.
	arrays[Mesh.ARRAY_TEX_UV2] = open
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	PaintKit.add_mesh(self, mesh, _map.ground_look)
