class_name ValleyCliffs
extends Node3D
## Rocky faces laid over the smooth valley walls: ledges, blocks, moss and hanging plants.
## The land underneath still decides where people can stand; only the camera bumps into these rocks.

## Physics layer that only the camera checks, so nobody can climb the ledges.
const CAMERA_LAYER: int = 2
## Columns in each piece, so the graphics card can skip pieces that are out of view.
const PIECE: int = 80
const PROFILE_STEP: float = 0.5
## The farthest anyone gets up the walls by running and jumping, as an `edge_distance`.
const REACH: float = 0.955


## One long strip of rock as a grid of points. Rows go from the foot to the top.
class Face:
	var columns: int
	var rows: int
	var bases := PackedVector2Array() # Where each column starts on the ground plan.
	var outward := PackedVector2Array() # Which way each column leans into the hill.
	var from: float # Profile range, in metres along `outward`.
	var to: float
	var grain: float = 1.0 # Size of ledges and blocks.
	var is_drop: bool = false # The northern cliff rather than the valley walls.
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var bulge := PackedFloat32Array()
	var cover := PackedFloat32Array() # 0 where the rock is tucked under the ground.


var _terrain: ValleyTerrain
var _map: ValleyMap
var _random := RandomNumberGenerator.new()
var _wander := FastNoiseLite.new()


func build(terrain: ValleyTerrain, map: ValleyMap) -> void:
	_terrain = terrain
	_map = map
	_random.seed = map.map_seed + 40
	_wander.seed = map.map_seed + 41
	_wander.frequency = 0.05
	_wander.fractal_octaves = 2
	var rock := PaintKit.material(PaintKit.PAINT, {
		&"rim_amount": 0.12, &"crag": 1.0, &"moss_color": map.moss_color, &"moss_amount": map.moss_amount})
	var ivy := PaintKit.material(PaintKit.LEAVES, {
		&"base_color": map.ivy_color, &"translucency": 0.35, &"rim_amount": 0.2})
	for face: Face in [_valley_walls(), _northern_drop()]:
		_shape(face)
		_shade(face)
		var column := 0
		while column < face.columns - 1:
			var last := mini(column + PIECE, face.columns - 1)
			_add_piece(face, column, last, rock)
			if not face.is_drop:
				_add_plants(face, column, last, ivy)
			column = last


## Up the west side, around the south end and back up the east side.
func _valley_walls() -> Face:
	var face := Face.new()
	face.rows = 120
	face.from = -13.0
	face.to = 19.0
	var step := 0.5
	var z := -68.0
	while z < 0.0:
		face.bases.append(Vector2(-44.0 + z * 0.16, z))
		face.outward.append(Vector2(-1.0, 0.0))
		z += step
	var angle := PI
	while angle > 0.0:
		var spot := Vector2(cos(angle) * 44.0, sin(angle) * 62.0)
		face.bases.append(spot)
		face.outward.append(Vector2(cos(angle) / 44.0, sin(angle) / 62.0).normalized())
		angle -= step / Vector2(sin(angle) * 44.0, cos(angle) * 62.0).length()
	z = 0.0
	while z > -68.0:
		face.bases.append(Vector2(44.0 - z * 0.16, z))
		face.outward.append(Vector2(1.0, 0.0))
		z -= step
	face.columns = face.bases.size()
	return face


func _northern_drop() -> Face:
	var face := Face.new()
	face.rows = 110
	face.from = -10.5
	face.to = 1.3
	face.grain = 1.9
	face.is_drop = true
	var x := 78.0
	while x > -78.0:
		face.bases.append(Vector2(x, _terrain.cliff_line(x)))
		face.outward.append(Vector2(0.0, 1.0))
		x -= 0.9
	face.columns = face.bases.size()
	return face


## Places every point: evenly up the slope, then pushed out into ledges and blocks.
func _shape(face: Face) -> void:
	var steps := int((face.to - face.from) / PROFILE_STEP)
	var along := 0.0
	for column in face.columns:
		var base := face.bases[column]
		var lean := face.outward[column]
		if column > 0:
			along += base.distance_to(face.bases[column - 1])
		var heights := PackedFloat32Array()
		var climbed := PackedFloat32Array()
		for step in steps + 1:
			var at := base + lean * (face.from + step * PROFILE_STEP)
			heights.append(_terrain.height_at(at.x, at.y))
			climbed.append(0.0 if step == 0 else climbed[step - 1] + absf(heights[step] - heights[step - 1]) + PROFILE_STEP * 0.3)
		var step := 0
		for row in face.rows:
			var goal := climbed[steps] * row / float(face.rows - 1)
			while step < steps - 1 and climbed[step + 1] < goal:
				step += 1
			var share := clampf(inverse_lerp(climbed[step], climbed[step + 1], goal), 0.0, 1.0)
			var at := base + lean * (face.from + (step + share) * PROFILE_STEP)
			var height := lerpf(heights[step], heights[step + 1], share)
			var line := _terrain.cliff_line(at.x)
			var cover := 0.0
			var room := INF # How far the rock may stick out before it reaches people at the foot.
			if face.is_drop:
				cover = smoothstep(line + 0.6, line - 0.6, at.y)
			else:
				var edge := _terrain.edge_distance(at.x, at.y)
				var wall := smoothstep(0.88, 1.16, edge)
				var above := wall * _terrain.wall_height
				cover = smoothstep(0.1, 0.6, above) * smoothstep(0.995, 0.93, wall) * smoothstep(line - 1.0, line + 2.0, at.y)
				room = maxf((edge - REACH) * 40.0, 0.2)
			# Leave the stream and the waterfall open.
			cover *= smoothstep(3.0, 6.0, absf(at.x - _terrain.stream_center(at.y)))
			var bulge := minf(_bulge(along / face.grain, height / face.grain, 0.3 if face.is_drop else 1.25) * face.grain, room) * cover
			face.points.append(Vector3(at.x - lean.x * bulge, height - 0.45 * (1.0 - cover), at.y - lean.y * bulge))
			face.uvs.append(Vector2(along, height))
			face.bulge.append(bulge)
			face.cover.append(cover)


## How far the rock sticks out, in metres: uneven layers, broken into blocks, over broad buttresses.
## `overhang` stands each layer upright, which leaves a flat ledge above it.
func _bulge(along: float, height: float, overhang: float) -> float:
	var layers := (height + _wander.get_noise_2d(along * 0.5, height * 0.3) * 5.0) / 2.6
	var layer := floori(layers)
	var in_layer := layers - layer
	# Near its top each layer eases into the next, or slanted ledges would look like saw teeth.
	var ease_over := smoothstep(0.7, 1.0, in_layer)
	var out := 0.55 + _wander.get_noise_2d(along * 0.9, height * 0.35 + 400.0) * 1.7 * _map.cliff_ruggedness
	out += lerpf(_layer_bulge(along, layer, in_layer * overhang), _layer_bulge(along, layer + 1, 0.0), ease_over)
	out -= 0.35 * maxf(1.0 - smoothstep(0.0, 0.25, in_layer), ease_over) # Undercut at the foot of each layer.
	return clampf(out, 0.2, 3.4)


func _layer_bulge(along: float, layer: int, lean: float) -> float:
	var blocks := along / lerpf(2.6, 5.5, _chance(layer, 77)) + _chance(layer, 5) * 10.0
	var block := floori(blocks)
	var from_side := minf(blocks - block, 1.0 - blocks + block)
	var out := _chance(layer, 13) * 0.75 + _chance(layer, block) * 0.75
	# Ledges are deep in some places and fade out in others.
	var depth := smoothstep(-0.25, 0.2, _wander.get_noise_2d(along * 0.8 + layer * 40.0, 1300.0))
	out += lean * lerpf(0.35, 1.15, depth)
	# Upright cracks between blocks.
	return out * _map.cliff_ruggedness - 0.4 * (1.0 - smoothstep(0.03, 0.13, from_side))


func _chance(a: int, b: int) -> float:
	return (hash(Vector2i(a, b)) & 0xffff) / 65535.0


func _shade(face: Face) -> void:
	for column in face.columns:
		for row in face.rows:
			var index := column * face.rows + row
			var side := face.points[mini(column + 1, face.columns - 1) * face.rows + row] - face.points[maxi(column - 1, 0) * face.rows + row]
			var up := face.points[column * face.rows + mini(row + 1, face.rows - 1)] - face.points[column * face.rows + maxi(row - 1, 0)]
			var normal := side.cross(up).normalized()
			var lean := face.outward[column]
			if normal.dot(Vector3(-lean.x, 0.4, -lean.y)) < 0.0:
				normal = -normal
			face.normals.append(normal)
			# Hollows are darker and edges lighter, as if light had trouble reaching in.
			var around := 0.0
			for offset: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
				around += face.bulge[clampi(column + offset.x, 0, face.columns - 1) * face.rows + clampi(row + offset.y, 0, face.rows - 1)] * 0.25
			var light := clampf(1.0 + (face.bulge[index] - around) * 0.7, 0.55, 1.2)
			var point := face.points[index]
			var color := _terrain.color_at(point.x, point.z, point.y, normal.y, _map).srgb_to_linear() * light
			color.a = 1.0
			face.colors.append(color)


func _add_piece(face: Face, first: int, last: int, look: Material) -> void:
	var from := first * face.rows
	var count := (last - first + 1) * face.rows
	var indices := PackedInt32Array()
	# Both strips run so that `side` points left or right; the first quad tells which.
	var lean := face.outward[first]
	var right := Vector3.UP.cross(Vector3(-lean.x, 0.0, -lean.y))
	var step := face.bases[first + 1] - face.bases[first]
	var runs_right := Vector3(step.x, 0.0, step.y).dot(right) > 0.0
	for column in last - first:
		for row in face.rows - 1:
			var a := column * face.rows + row
			var corners: Array[int] = [a, a + 1, a + face.rows, a + face.rows + 1]
			var showing := 0.0
			for corner in corners:
				showing = maxf(showing, face.cover[from + corner])
			if showing <= 0.01:
				continue
			if runs_right:
				indices.append_array([corners[0], corners[1], corners[2], corners[2], corners[1], corners[3]])
			else:
				indices.append_array([corners[0], corners[2], corners[1], corners[2], corners[3], corners[1]])
	if indices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = face.points.slice(from, from + count)
	arrays[Mesh.ARRAY_NORMAL] = face.normals.slice(from, from + count)
	arrays[Mesh.ARRAY_COLOR] = face.colors.slice(from, from + count)
	arrays[Mesh.ARRAY_TEX_UV] = face.uvs.slice(from, from + count)
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var body := StaticBody3D.new()
	body.collision_layer = CAMERA_LAYER
	body.collision_mask = 0
	PaintKit.add_mesh(body, mesh, look)
	PaintKit.add_shape(body, mesh.create_trimesh_shape())
	add_child(body)


## Ivy that spills over the ledges and follows the rock down, and leafy cushions on top of them.
func _add_plants(face: Face, first: int, last: int, look: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dabs := 0
	for column in range(first, last):
		for row in range(12, face.rows - 6):
			var index := column * face.rows + row
			if face.cover[index] < 0.95 or face.bulge[index] - face.bulge[index + 2] < 0.35:
				continue
			if face.bulge[index] < face.bulge[index - 1] - 0.05:
				continue
			# Plants gather in some stretches of wall and leave others bare.
			var lush := 0.5 + _wander.get_noise_2d(column * 0.7, row * 0.5 + 900.0) * 1.6
			if _random.randf() < lush * 0.2 * _map.hanging_plants:
				dabs += _trail(tool, face, column, row)
			if _random.randf() < lush * 0.12 * _map.hanging_plants:
				dabs += _cushion(tool, face.points[index + 1])
	if dabs == 0:
		return
	var plants := PaintKit.add_mesh(self, tool.commit(), look)
	plants.extra_cull_margin = 0.5


func _trail(tool: SurfaceTool, face: Face, column: int, row: int) -> int:
	var length := _random.randi_range(7, 22)
	var across := float(column) + _random.randf()
	var dabs := 0
	for step in length:
		var at := row + 1 - step
		if at < 6:
			break
		across = clampf(across + _random.randf_range(-0.25, 0.25), 0.0, face.columns - 1.01)
		var left := int(across) * face.rows + at
		var point := face.points[left].lerp(face.points[left + face.rows], across - int(across))
		var normal := face.normals[left]
		var thin := 1.0 - 0.55 * step / float(length)
		for dab in 3:
			var spread := Vector3(_random.randfn(), _random.randfn(), _random.randfn()) * 0.13 * thin
			_dab(tool, point + normal * 0.12 + spread, (normal + spread * 3.0).normalized(), _random.randf_range(0.17, 0.31) * thin)
			dabs += 1
	return dabs


func _cushion(tool: SurfaceTool, point: Vector3) -> int:
	var size := _random.randf_range(0.3, 0.7)
	var dabs := int(40.0 * size)
	for dab in dabs:
		var outward := Vector3(_random.randfn(), absf(_random.randfn()), _random.randfn()).normalized()
		_dab(tool, point + outward * size * Vector3(1.0, 0.7, 1.0) * _random.randf_range(0.7, 1.0), outward, _random.randf_range(0.16, 0.28))
	return dabs


## One leaf dab, a small square that the leaf shader cuts into a ragged shape.
func _dab(tool: SurfaceTool, place: Vector3, normal: Vector3, reach: float) -> void:
	var side := normal.cross(Vector3(_random.randfn(), _random.randfn(), _random.randfn())).normalized()
	var up := side.cross(normal)
	var tone := Color(_random.randf(), _random.randf(), _random.randf())
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		tool.set_normal(normal)
		tool.set_color(tone)
		tool.set_uv(corner * 0.5 + Vector2(0.5, 0.5))
		tool.add_vertex(place + (side * corner.x + up * corner.y) * reach)
