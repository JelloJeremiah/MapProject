class_name MapCliffs
extends Node3D
## Rocky faces laid over smooth walls and drops: buttresses, split chunks, moss and hanging plants.
## The land underneath still decides where people can stand; only the camera bumps into these rocks.

## Physics layer that only the camera checks, so nobody can climb the ledges.
const CAMERA_LAYER: int = 2
## Columns in each piece, so the graphics card can skip pieces that are out of view.
const PIECE: int = 40
const PROFILE_STEP: float = 0.5
## Metres over which the end of a closed strip blends into its beginning.
const SEAM: float = 8.0
## The farthest anyone gets up the walls by running and jumping, as an `edge_distance`.
const REACH: float = 0.94


## One long strip of rock as a grid of points. Rows go from the foot to the top.
class Face:
	var columns: int
	var rows: int
	var bases := PackedVector2Array() # Where each column starts on the ground plan.
	var outward := PackedVector2Array() # Which way each column leans into the hill.
	var from: float # Profile range, in metres along `outward`.
	var to: float
	var grain: float = 1.0 # Size of ledges and blocks.
	var along := PackedFloat32Array() # Metres along the strip, for each column.
	var closed: bool = false # Ends where it began.
	var is_drop: bool = false # Falls away from the play area, rather than closing it off.
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var bulge := PackedFloat32Array()
	var cover := PackedFloat32Array() # 0 where the rock is tucked under the ground.


var _terrain: MapLand
var _map: GameMap
var _rock: ShaderMaterial
var _ledge_rock: ShaderMaterial
## Fallen stones at the foot of ledges, as x, z and size, so bushes can gather around them.
var fallen: Array[Vector3] = []
var _ivy: ShaderMaterial
var _random := RandomNumberGenerator.new()
var _wander := FastNoiseLite.new()
var _shaped: Dictionary[int, Array] = {} # Finished columns, filled by several threads at once.
var _lock := Mutex.new()
var _bare: Array[MeshInstance3D] = [] # Pieces of rock that still need simpler versions for far away.


## Call this first, then `add_wall` and `add_drop` for each stretch of rock.
func build(map: GameMap) -> void:
	_terrain = map.terrain
	_map = map
	_random.seed = map.map_seed + 40
	_wander.seed = map.map_seed + 41
	_wander.frequency = 0.05
	_wander.fractal_octaves = 2
	_rock = PaintKit.material(PaintKit.PAINT, {
		&"rim_amount": 0.12, &"crag": 1.0, &"surface_kind": PaintKit.Surface.ROCK, &"moss_color": map.colors.moss_color, &"moss_amount": map.moss_amount, &"calm_rock": map.calm_rock})
	if map.broken_rock:
		RockForm.prepare()
		_rock = RockForm.look(map, false, RockForm.WALL_SIZE)
		_ledge_rock = RockForm.look(map)
	else:
		_ledge_rock = _rock
	_ivy = PaintKit.material(PaintKit.LEAVES, {
		&"base_color": map.colors.ivy_color, &"translucency": 0.35, &"rim_amount": 0.2})


## Lays rock over a wall that closes off the map. `path` runs along its foot in steps of about
## half a metre, and `outward` says which way each step leans into the hill.
## The rock covers the land from `from` to `to` metres along `outward`, wherever `wall_at` rises.
func add_wall(path: PackedVector2Array, outward: PackedVector2Array, from: float = -13.0, to: float = 19.0) -> void:
	var face := Face.new()
	face.rows = 120
	face.from = from
	face.to = to
	_add_face(face, path, outward)


## Lays rock over a cliff that falls away. `path` runs along its lip in steps of about a metre,
## and `inward` points back toward the play area.
func add_drop(path: PackedVector2Array, inward: PackedVector2Array) -> void:
	var face := Face.new()
	face.rows = 110
	face.from = -10.5
	face.to = 1.3
	face.grain = 1.9
	face.is_drop = true
	_add_face(face, path, inward)


## Rock over all the walls and drops, wherever the land says they are. Suits most maps.
func add_all() -> void:
	if _terrain.wall_height > 0.0:
		var walls := _terrain.trace(_terrain.edge_distance, 1.0, 0.5)
		if walls[0].size() > 1:
			add_wall(walls[0], steadied(walls[0], walls[1], 10))
	if _terrain.from_drop(0.0, 0.0) != INF:
		var drops := _terrain.trace(_terrain.from_drop, 0.0, 0.9)
		if drops[0].size() > 1:
			add_drop(drops[0], steadied(drops[0], drops[1], 6))


## Rock on every ledge the land made by itself, with turf over its edge and fallen stones below. GameMap calls it after `_lay_cliffs`.
func finish() -> void:
	if _terrain.ledges != null:
		_dress_ledges()
	_simplify()


func _dress_ledges() -> void:
	var dress := LedgeDress.new()
	dress.name = "Ledges"
	add_child(dress)
	dress.build(_map)
	for way in _terrain.ledges.ways(_terrain): # Nothing solid falls or grows where people walk up.
		_map.ways.append(way)
		for index in way.size() - 1:
			for step in ceili(way[index].distance_to(way[index + 1]) / 1.5) + 1:
				var spot := way[index].move_toward(way[index + 1], step * 1.5)
				_terrain.keep_clear(Vector2(spot.x, spot.z), 2.6, 1.7)
	for index in _terrain.ledges.lines.size():
		var line := _terrain.ledges.lines[index]
		var face := _face_ledge(line, index * 37.0)
		_add_face(face, line.points, face.outward, true)
		dress.cover(line, face)
	dress.finish()
	fallen = dress.stones


## Shapes the rock of a ledge from top to foot. Its last row tucks under the turf.
func _face_ledge(line: LandLedges.Line, start: float) -> Face:
	var face := Face.new()
	face.rows = 24
	face.is_drop = false
	face.columns = line.points.size()
	face.bases = line.points
	face.outward = steadied(line.points, line.uphill, 7)
	for column in face.columns:
		face.along.append(start if column == 0 else face.along[column - 1] + line.points[column].distance_to(line.points[column - 1]))
	_shaped.clear()
	WorkerThreadPool.wait_for_group_task_completion(
		WorkerThreadPool.add_group_task(_ledge_column.bind(face), face.columns, LandGrid.THREADS, true))
	for column in face.columns:
		var parts: Array = _shaped[column]
		face.points.append_array(parts[0])
		face.uvs.append_array(parts[1])
		face.bulge.append_array(parts[2])
	face.cover.resize(face.points.size())
	face.cover.fill(1.0)
	return face


func _ledge_column(column: int, face: Face) -> void:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bulges := PackedFloat32Array()
	var spot := face.bases[column]
	var lean := face.outward[column]
	var along := face.along[column]
	var top := _terrain.height_at(spot.x + lean.x * 0.45, spot.y + lean.y * 0.45)
	var foot := minf(_terrain.height_at(spot.x - lean.x * 1.7, spot.y - lean.y * 1.7), _terrain.height_at(spot.x - lean.x * 0.7, spot.y - lean.y * 0.7))
	var tall := maxf(top - foot, 0.1)
	var bold := clampf(tall / 4.5, 0.25, 1.0)
	for row in face.rows:
		var share := row / float(face.rows - 2)
		var height := lerpf(foot - 0.55, top - 0.13, minf(share, 1.0))
		var out := lerpf(0.25 + 0.11 * tall, 0.0, minf(share, 1.0) ** 1.4)
		out += (RockForm.out_at(along, height, _map.rock_kind, _map.rock_dip) * 0.7 if _map.broken_rock else (_bulge(along * 1.6, height * 1.6, 1.0) - 2.0) * 0.4) * bold
		out += _wander.get_noise_2d(along * 1.3, (height + along * _map.rock_dip) * 2.2) * 0.75 * bold
		out = clampf(out, -0.55, 1.9)
		out = lerpf(out, clampf(out, -0.25, 0.4), smoothstep(0.7, 1.0, share))
		if share > 1.0:
			height = top - 0.35
			out = -1.3
		points.append(Vector3(spot.x - lean.x * out, height, spot.y - lean.y * out))
		uvs.append(Vector2(along, height))
		bulges.append(out)
	_lock.lock()
	_shaped[column] = [points, uvs, bulges]
	_lock.unlock()


## Evens out which way each column leans. Where an outline wiggles, neighbors would otherwise
## lean across each other and turn pieces of rock inside out, which then look black.
static func steadied(path: PackedVector2Array, outward: PackedVector2Array, reach: int) -> PackedVector2Array:
	var count := path.size()
	var closed := path[0] == path[count - 1]
	var result := PackedVector2Array()
	for index in count:
		var sum := Vector2.ZERO
		for offset in range(-reach, reach + 1):
			var other := posmod(index + offset, count - 1) if closed else clampi(index + offset, 0, count - 1)
			sum += outward[other] * (reach + 1 - absi(offset))
		result.append(sum.normalized() if sum.length() > 0.01 else outward[index])
	return result


func _add_face(face: Face, path: PackedVector2Array, outward: PackedVector2Array, solid: bool = false) -> void:
	face.bases = path
	face.outward = outward
	face.columns = path.size()
	face.closed = path[0] == path[path.size() - 1]
	if face.points.is_empty():
		_shape(face)
	_shade(face)
	var column := 0
	while column < face.columns - 1:
		var last := mini(column + PIECE, face.columns - 1)
		_add_piece(face, column, last, _ledge_rock if solid else _rock, solid or (_map.broken_rock and not face.is_drop))
		if not face.is_drop:
			_add_plants(face, column, last, _ivy)
		column = last


## Places every point: evenly up the slope, then pushed out into chunks of rock.
## Columns do not depend on each other, so all processor cores share the work.
func _shape(face: Face) -> void:
	for column in face.columns:
		face.along.append(0.0 if column == 0 else face.along[column - 1] + face.bases[column].distance_to(face.bases[column - 1]))
	_shaped.clear()
	WorkerThreadPool.wait_for_group_task_completion(
		WorkerThreadPool.add_group_task(_shape_column.bind(face), face.columns, LandGrid.THREADS, true))
	for column in face.columns:
		var parts: Array = _shaped[column]
		face.points.append_array(parts[0])
		face.uvs.append_array(parts[1])
		face.bulge.append_array(parts[2])
		face.cover.append_array(parts[3])


func _shape_column(column: int, face: Face) -> void:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bulges := PackedFloat32Array()
	var covers := PackedFloat32Array()
	var steps := int((face.to - face.from) / PROFILE_STEP)
	var base := face.bases[column]
	var lean := face.outward[column]
	var along := face.along[column]
	var heights := PackedFloat32Array()
	var climbed := PackedFloat32Array()
	for step in steps + 1:
		var at := base + lean * (face.from + step * PROFILE_STEP)
		heights.append(_terrain.height_at(at.x, at.y))
		climbed.append(0.0 if step == 0 else climbed[step - 1] + absf(heights[step] - heights[step - 1]) + PROFILE_STEP * 0.3)
	var step := 0
	var broken := _map.broken_rock
	var river := _terrain.river
	var has_drop := face.is_drop or _terrain.from_drop(0.0, 0.0) != INF
	for row in face.rows:
		var goal := climbed[steps] * row / float(face.rows - 1)
		while step < steps - 1 and climbed[step + 1] < goal:
			step += 1
		var share := clampf(inverse_lerp(climbed[step], climbed[step + 1], goal), 0.0, 1.0)
		var at := base + lean * (face.from + (step + share) * PROFILE_STEP)
		var height := lerpf(heights[step], heights[step + 1], share)
		var inside := _terrain.from_drop(at.x, at.y) if has_drop else INF
		var cover := 0.0
		var room := INF # How far the rock may stick out.
		if face.is_drop:
			cover = smoothstep(0.6, -0.6, inside)
		else:
			var wall := _terrain.wall_at(at.x, at.y)
			var above := wall * _terrain.wall_height
			cover = smoothstep(0.1, 0.6, above) * smoothstep(0.995, 0.93, wall) * smoothstep(-1.0, 2.0, inside)
			if broken: # This rock is solid, so it may stand out from the foot up.
				room = 0.35 + above * 0.55
			elif cover > 0.0: # Bulge only above people's heads and beyond where they can get.
				room = maxf(minf((_terrain.edge_distance(at.x, at.y) - REACH) * 40.0, (above - 4.0) * 1.5), 0.2)
		if cover > 0.0 and river != null and not (river.is_spring and at.y > river.starts): # Stay behind the falling water.
			room = minf(room, lerpf(0.25, 6.0, smoothstep(2.6, 7.0, absf(at.x - river.center(at.y)))))
		var bulge := 0.0
		if cover > 0.0:
			bulge = _bulge(along, height, face.grain)
			var past := along - (face.along[face.columns - 1] - SEAM)
			if face.closed and past > 0.0:
				# Ease into the shapes it began with, so the two ends meet.
				bulge = lerpf(bulge, _bulge(past - SEAM, height, face.grain), smoothstep(0.0, SEAM, past))
			bulge = minf(bulge, room) * cover
		points.append(Vector3(at.x - lean.x * bulge, height - 0.45 * (1.0 - cover), at.y - lean.y * bulge))
		uvs.append(Vector2(along, height))
		bulges.append(bulge)
		covers.append(cover)
	_lock.lock()
	_shaped[column] = [points, uvs, bulges, covers]
	_lock.unlock()


## How far the rock sticks out, in metres: tall buttresses and gullies, split into big chunks and small ones.
func _bulge(along: float, height: float, grain: float) -> float:
	if _map.broken_rock:
		return _break_out(along, height, grain)
	along /= grain
	height /= grain
	var gully := absf(_wander.get_noise_2d(along * 0.55, height * 0.12))
	var out := 0.7 + minf(gully * 5.0, 1.5)
	var calm := _map.calm_rock # Calm rock splits into larger pieces.
	out += _chunks(along + height * 0.22, height, Vector2(6.5, 9.0).lerp(Vector2(10.0, 15.0), calm), lerpf(2.5, 3.1, calm), 1)
	out += _chunks(along - height * 0.15, height, Vector2(2.6, 3.4).lerp(Vector2(4.6, 6.5), calm), 1.0, 2)
	return clampf(lerpf(1.0, out, _map.cliff_ruggedness), 0.2, 6.0) * grain


## The same for rock that breaks along its layers: buttresses, harder layers that hang over softer ones, deep clefts,
## and on all of that the breaks that its shader draws finer still.
func _break_out(along: float, height: float, grain: float) -> float:
	var layer := height + along * _map.rock_dip
	# Buttresses as wide as houses, each stepping back at its own height, with gullies between them.
	var out := 1.3 + smoothstep(-0.32, 0.22, _wander.get_noise_2d(along * 0.42, height * 0.10)) * 2.6
	out += smoothstep(-0.1, 0.12, _wander.get_noise_2d(along * 0.21 + 400.0, layer * 1.35)) * 1.7
	out -= 1.7 * (1.0 - smoothstep(0.0, 0.075, absf(_wander.get_noise_2d(along * 0.36 + layer * 0.06 + 90.0, height * 0.06 + 700.0))))
	out += RockForm.out_at(along / RockForm.WALL_SIZE, height / RockForm.WALL_SIZE, _map.rock_kind, _map.rock_dip) * 1.9
	return clampf(lerpf(1.4, out, _map.cliff_ruggedness), 0.15, 6.5) * lerpf(1.0, grain, 0.4)


## Rough slabs of rock. Each has its own size, place and tilt, and the one that sticks out most is the one you see.
func _chunks(along: float, height: float, size: Vector2, deep: float, kind: int) -> float:
	var at := Vector2(along, height) / size
	var cell := Vector2i(floori(at.x), floori(at.y))
	var most := -INF
	for x in range(cell.x - 1, cell.x + 2):
		for y in range(cell.y - 1, cell.y + 2):
			var luck := hash(Vector3i(x, y, kind))
			var middle := Vector2(x + 0.12 + 0.76 * (luck & 0xff) / 255.0, y + 0.12 + 0.76 * (luck >> 8 & 0xff) / 255.0)
			var from := at - middle
			var tilt := (luck >> 16 & 0xff) / 255.0
			var lift := (luck >> 24 & 0xff) / 255.0
			var out := lift + from.x * (tilt - 0.5) * 1.3
			# Leaning outward toward the top makes a steep face; a sudden end above it makes a ledge.
			out += from.y * lerpf(0.1, 0.32, fposmod(tilt * 5.3, 1.0)) * size.y / deep
			out -= maxf(absf(from.x) - 0.42, 0.0) * 5.0 + maxf(from.y - 0.4, 0.0) * 9.0 + maxf(-from.y - 0.5, 0.0) * 4.0
			most = maxf(most, out)
	return most * deep


func _shade(face: Face) -> void:
	_shaped.clear()
	WorkerThreadPool.wait_for_group_task_completion(
		WorkerThreadPool.add_group_task(_shade_column.bind(face), face.columns, LandGrid.THREADS, true))
	for column in face.columns:
		var parts: Array = _shaped[column]
		face.normals.append_array(parts[0])
		face.colors.append_array(parts[1])


func _shade_column(column: int, face: Face) -> void:
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var broken := _map.broken_rock
	var base := Color.WHITE
	for row in face.rows:
		var index := column * face.rows + row
		var side := face.points[mini(column + 1, face.columns - 1) * face.rows + row] - face.points[maxi(column - 1, 0) * face.rows + row]
		var up := face.points[column * face.rows + mini(row + 1, face.rows - 1)] - face.points[column * face.rows + maxi(row - 1, 0)]
		var normal := side.cross(up).normalized()
		var lean := face.outward[column]
		if normal.dot(Vector3(-lean.x, 0.4, -lean.y)) < 0.0:
			normal = -normal
		normals.append(normal)
		# Hollows are darker and edges lighter, as if light had trouble reaching in.
		var around := 0.0
		for offset: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
			around += face.bulge[clampi(column + offset.x, 0, face.columns - 1) * face.rows + clampi(row + offset.y, 0, face.rows - 1)] * 0.25
		var light := clampf(1.0 + (face.bulge[index] - around) * 0.7, 0.55, 1.2)
		var point := face.points[index]
		if not broken:
			base = _terrain.color_at(point.x, point.z, point.y, normal.y, _map.colors).srgb_to_linear()
		elif row % 8 == 0: # Its shader adds the tones, so the land's own color is only asked for now and then.
			base = _terrain.color_at(point.x, point.z, point.y, 0.0, _map.colors).srgb_to_linear()
		var color := base * light
		color.a = 1.0
		colors.append(color)
	_lock.lock()
	_shaped[column] = [normals, colors]
	_lock.unlock()


## Works out simpler versions of all pieces at once, on several threads. People still bump into the full ones.
func _simplify() -> void:
	var made: Array[ImporterMesh] = []
	for piece in _bare:
		made.append(PaintKit.to_simplify(piece.mesh as ArrayMesh))
	var work := func(index: int) -> void:
		made[index].generate_lods(PaintKit.MERGE_ANGLE, PaintKit.SPLIT_ANGLE, [])
	if not made.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, made.size(), LandGrid.THREADS, true))
	for index in _bare.size(): # Only here, never on the threads: handing a mesh to the graphics card from there waits forever.
		_bare[index].mesh = made[index].get_mesh()
	_bare.clear()


func _add_piece(face: Face, first: int, last: int, look: Material, solid: bool) -> void:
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
	body.collision_layer = CAMERA_LAYER | 1 if solid else CAMERA_LAYER
	body.collision_mask = 0
	var rock := PaintKit.add_mesh(body, mesh, look)
	_bare.append(rock)
	if look == _ledge_rock and look != _rock:
		var middle := face.bases[(first + last) / 2]
		if _terrain.from_water(middle.x, middle.y) > 45.0: # Too far from any water to be mirrored.
			rock.layers = WaterMirror.UNREFLECTED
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
			var lush := smoothstep(0.02, 0.3, _wander.get_noise_2d(column * 0.8, row * 0.5 + 900.0))
			if _random.randf() < lush * 0.6 * _map.hanging_plants:
				dabs += _trail(tool, face, column, row)
			if _random.randf() < lush * 0.3 * _map.hanging_plants:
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
