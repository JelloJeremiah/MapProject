class_name WideGround
extends RefCounted
## Ground for large maps, up to about 700 metres across. A map gets it by setting `grid` in its MapLand to 2 or more metres,
## with `size_x` and `size_z` the same and a multiple of `grid` times CHUNK. It is made in pieces, so that what lies behind
## the camera is not drawn, and it carries `loose_at` and `clay_at` for maps with `sandy_ground`.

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
			line.append(terrain.height_at(column * step - terrain.size_x * 0.5, row * step - terrain.size_z * 0.5))
		rows[row] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, count + 1, LandGrid.THREADS, true))
	for row in rows:
		heights.append_array(row)
	var meshes: Array[ArrayMesh] = []
	meshes.resize(pieces * pieces)
	var shape_piece := func(index: int) -> void:
		meshes[index] = _piece(terrain, map.colors, heights, count, Vector2i(index % pieces, index / pieces) * CHUNK)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(shape_piece, meshes.size(), LandGrid.THREADS, true))
	var body := StaticBody3D.new()
	body.name = "Ground"
	for mesh in meshes:
		PaintKit.add_mesh(body, mesh, look).layers = WaterMirror.UNREFLECTED
		if mirrored != null:
			reflect(body, mesh, mirrored)
	# The shape's points are always a metre apart, so it is measured small and then scaled up.
	var shape := HeightMapShape3D.new()
	shape.map_width = count + 1
	shape.map_depth = count + 1
	for index in heights.size():
		heights[index] /= step
	shape.map_data = heights
	PaintKit.add_shape(body, shape, Transform3D(Basis.from_scale(Vector3.ONE * step), Vector3.ZERO))
	return body


## A copy of the ground that only reflections see, cut off at the water.
static func reflect(parent: Node3D, mesh: Mesh, mirrored: ShaderMaterial) -> void:
	var copy := PaintKit.add_mesh(parent, mesh, mirrored)
	copy.layers = WaterMirror.ONLY_REFLECTED
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _piece(terrain: MapLand, colors: MapColors, heights: PackedFloat32Array, count: int, corner: Vector2i) -> ArrayMesh:
	var step := int(terrain.grid)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tones := PackedColorArray()
	var soft := PackedVector2Array()
	var hard := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in range(corner.y, corner.y + CHUNK + 1):
		for column in range(corner.x, corner.x + CHUNK + 1):
			var index := row * (count + 1) + column
			var normal := Vector3(
				heights[index - 1 if column > 0 else index] - heights[index + 1 if column < count else index], 2.0 * step,
				heights[index - count - 1 if row > 0 else index] - heights[index + count + 1 if row < count else index]).normalized()
			var x := column * step - terrain.size_x * 0.5
			var z := row * step - terrain.size_z * 0.5
			points.append(Vector3(x, heights[index], z))
			normals.append(normal)
			var tone := terrain.color_at(x, z, heights[index], normal.y, colors).srgb_to_linear()
			tone.a = 1.0 - terrain.loose_at(x, z)
			tones.append(tone)
			var mix := terrain.ground_mix(x, z, normal.y)
			soft.append(Vector2(mix.x, mix.y))
			hard.append(Vector2(mix.z, terrain.clay_at(x, z)))
			if row < corner.y + CHUNK and column < corner.x + CHUNK:
				var here := (row - corner.y) * (CHUNK + 1) + column - corner.x
				indices.append_array([here, here + 1, here + CHUNK + 1, here + 1, here + CHUNK + 2, here + CHUNK + 1])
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
