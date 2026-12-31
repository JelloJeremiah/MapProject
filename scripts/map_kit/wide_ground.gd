class_name WideGround
extends RefCounted
## Ground for large maps, up to about 700 metres across. A map gets it by setting `grid` in its MapLand to 2 or more metres,
## with `size_x` and `size_z` the same and a multiple of `grid` times CHUNK. It is made in pieces, so that what lies behind
## the camera is not drawn, and it carries `loose_at` and `clay_at` for maps with `sandy_ground`.
## Pieces that a Settlement has dug in (`MapLand.fine_areas`) are drawn `fine` to the metre, so that lanes and terraces have clean edges,
## and those with a stream one to the metre.

const CHUNK: int = 34 # Squares along each side of a piece.


## The ground in pieces, so that what is behind the camera is not drawn. Several threads share the work.
static func build(map: GameMap, look: ShaderMaterial, mirrored: ShaderMaterial = null) -> StaticBody3D:
	var terrain := map.terrain
	var step := int(terrain.grid)
	var count := terrain.size_x / step
	var pieces := count / CHUNK
	var heights := PackedFloat32Array()
	var rows: Array[PackedFloat32Array] = []
	rows.resize(count + 1)
	var measure := func(row: int) -> void:
		var line := PackedFloat32Array()
		for column in count + 1:
			line.append(terrain.under_at(column * step - terrain.size_x * 0.5, row * step - terrain.size_z * 0.5))
		rows[row] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, count + 1, LandGrid.THREADS, true))
	for row in rows:
		heights.append_array(row)
	var meshes: Array[ArrayMesh] = []
	meshes.resize(pieces * pieces)
	var fine: Array[PackedFloat32Array] = [] # The heights of finer pieces. Empty for the others.
	fine.resize(meshes.size())
	var plain: Array[ArrayMesh] = [] # Finer pieces as the water mirrors them: ripples hide the difference.
	plain.resize(meshes.size())
	var shape_piece := func(index: int) -> void:
		var corner := Vector2i(index % pieces, index / pieces) * CHUNK
		var each := terrain.fineness(_middle(terrain, corner))
		if each > 0:
			fine[index] = _measure_finely(terrain, heights, count, corner)
			meshes[index] = _piece(terrain, map.colors, fine[index], CHUNK * step * each, Vector2i.ZERO, corner, each)
			if mirrored != null:
				plain[index] = _piece(terrain, map.colors, heights, count, corner)
		else:
			meshes[index] = _piece(terrain, map.colors, heights, count, corner)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(shape_piece, meshes.size(), LandGrid.THREADS, true))
	var body := StaticBody3D.new()
	body.name = "Ground"
	for index in meshes.size():
		PaintKit.add_mesh(body, meshes[index], look).layers = WaterMirror.UNREFLECTED
		if mirrored != null:
			reflect(body, plain[index] if plain[index] != null else meshes[index], mirrored)
	if fine.all(func(one: PackedFloat32Array) -> bool: return one.is_empty()):
		_add_shape(body, heights, count, step, Vector2.ZERO)
		return body
	for index in meshes.size():
		var corner := Vector2i(index % pieces, index / pieces) * CHUNK
		if not fine[index].is_empty():
			var each := terrain.fineness(_middle(terrain, corner))
			var points := CHUNK * step * each
			var inner := PackedFloat32Array()
			for row in points + 1:
				inner.append_array(fine[index].slice((row + 1) * (points + 3) + 1, (row + 1) * (points + 3) + points + 2))
			_add_shape(body, inner, points, 1.0 / each, _middle(terrain, corner))
			continue
		var part := PackedFloat32Array()
		for row in CHUNK + 1:
			var from := (corner.y + row) * (count + 1) + corner.x
			part.append_array(heights.slice(from, from + CHUNK + 1))
		_add_shape(body, part, CHUNK, step, _middle(terrain, corner))
	return body


static func _middle(terrain: MapLand, corner: Vector2i) -> Vector2:
	return (Vector2(corner) + Vector2.ONE * CHUNK * 0.5) * terrain.grid - Vector2(terrain.size_x, terrain.size_z) * 0.5


## The shape's points are always a metre apart, so it is measured small and then scaled up.
static func _add_shape(body: StaticBody3D, heights: PackedFloat32Array, count: int, step: float, middle: Vector2) -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = count + 1
	shape.map_depth = count + 1
	var measured := heights.duplicate()
	for index in measured.size():
		measured[index] /= step
	shape.map_data = measured
	PaintKit.add_shape(body, shape, Transform3D(Basis.from_scale(Vector3.ONE * step), Vector3(middle.x, 0.0, middle.y)))


## Heights of a finer piece, with one more point on every side for its slopes. Where it meets a coarse piece its edge is as
## straight as the neighbor's, or there would be gaps.
static func _measure_finely(terrain: MapLand, heights: PackedFloat32Array, count: int, corner: Vector2i) -> PackedFloat32Array:
	var middle := _middle(terrain, corner)
	var own := terrain.fineness(middle)
	var points := CHUNK * int(terrain.grid) * own
	var each := int(terrain.grid) * own
	var from := middle - Vector2.ONE * CHUNK * terrain.grid * 0.5
	var found := PackedFloat32Array()
	for row in range(-1, points + 2):
		for column in range(-1, points + 2):
			found.append(terrain.under_at(from.x + column / float(own), from.y + row / float(own)))
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var beside := terrain.fineness(middle + Vector2(side) * CHUNK * terrain.grid)
		if beside >= own:
			continue
		if beside > 0: # Finer than coarse, but not as fine as this one.
			var skip := own / beside
			var line := points + 3
			var start := line + 1 + (points * line if side.y > 0 else 0) + (points if side.x > 0 else 0)
			var on := 1 if side.x == 0 else line
			for index in points:
				var from_index := index / skip * skip
				found[start + index * on] = lerpf(found[start + from_index * on], found[start + (from_index + skip) * on], float(index % skip) / skip)
			continue
		for index in points + 1:
			var at := Vector2i(index, 0 if side.y < 0 else points) if side.x == 0 else Vector2i(0 if side.x < 0 else points, index)
			var along := index / each if index < points else CHUNK - 1
			var a := corner + (Vector2i(along, 0 if side.y < 0 else CHUNK) if side.x == 0 else Vector2i(0 if side.x < 0 else CHUNK, along))
			var b := a + (Vector2i(1, 0) if side.x == 0 else Vector2i(0, 1))
			found[(at.y + 1) * (points + 3) + at.x + 1] = lerpf(heights[a.y * (count + 1) + a.x], heights[b.y * (count + 1) + b.x], index / float(each) - along)
	return found


## A copy of the ground that only reflections see, cut off at the water.
static func reflect(parent: Node3D, mesh: Mesh, mirrored: ShaderMaterial) -> void:
	var copy := PaintKit.add_mesh(parent, mesh, mirrored)
	copy.layers = WaterMirror.ONLY_REFLECTED
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## `corner` is where the piece begins among `heights`. For a finer piece `finer` is its corner among the coarse squares, and
## `heights` are its own, with a rim of one point.
static func _piece(terrain: MapLand, colors: MapColors, heights: PackedFloat32Array, count: int, corner: Vector2i, finer: Vector2i = Vector2i(-1, -1), each: int = 1) -> ArrayMesh:
	var is_fine := finer.x >= 0
	var step := 1.0 / each if is_fine else terrain.grid
	var wide := count if is_fine else CHUNK
	var line := count + 3 if is_fine else count + 1
	var rim := 1 if is_fine else 0
	var start := Vector2(finer) * terrain.grid - Vector2(terrain.size_x, terrain.size_z) * 0.5 if is_fine else Vector2(terrain.size_x, terrain.size_z) * -0.5
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tones := PackedColorArray()
	var soft := PackedVector2Array()
	var hard := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in range(corner.y, corner.y + wide + 1):
		for column in range(corner.x, corner.x + wide + 1):
			var index := (row + rim) * line + column + rim
			var normal := Vector3(
				heights[index - 1 if column + rim > 0 else index] - heights[index + 1 if column < count + rim else index], 2.0 * step,
				heights[index - line if row + rim > 0 else index] - heights[index + line if row < count + rim else index]).normalized()
			var x := column * step + start.x
			var z := row * step + start.y
			normal = terrain.facing_at(x, z, normal)
			points.append(Vector3(x, heights[index], z))
			normals.append(normal)
			var tone := terrain.color_at(x, z, heights[index], normal.y, colors).srgb_to_linear()
			tone.a = 1.0 - terrain.loose_at(x, z)
			tones.append(tone)
			var mix := terrain.ground_mix(x, z, normal.y)
			soft.append(Vector2(mix.x, mix.y))
			hard.append(Vector2(mix.z, terrain.clay_at(x, z)))
			if row < corner.y + wide and column < corner.x + wide:
				var here := (row - corner.y) * (wide + 1) + column - corner.x
				indices.append_array([here, here + 1, here + wide + 1, here + 1, here + wide + 2, here + wide + 1])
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
