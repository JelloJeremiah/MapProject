class_name MapCeiling
extends Node3D
## The roof of a cave, from `MapLand.ceiling_at`, with stalactites hanging from it and
## stalagmites rising from the floor below them.

const STEP: float = 1.0

var _land: MapLand
var _map: GameMap
var _random := RandomNumberGenerator.new()


func build(map: GameMap) -> void:
	_land = map.terrain
	_map = map
	_random.seed = map.map_seed + 90
	var look := PaintKit.material(PaintKit.PAINT, {&"rim_amount": 0.05, &"crag": 1.0, &"moss_amount": 0.0, &"surface_kind": PaintKit.Surface.ROCK})
	var columns := int(_land.size_x / STEP) + 1
	var rows := int(_land.size_z / STEP) + 1
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for row in rows:
		for column in columns:
			var x := column * STEP - _land.size_x * 0.5
			var z := row * STEP - _land.size_z * 0.5
			var height := _land.ceiling_at(x, z)
			points.append(Vector3(x, height, z))
			normals.append(Vector3(_land.ceiling_at(x + 0.5, z) - _land.ceiling_at(x - 0.5, z), -1.0, _land.ceiling_at(x, z + 0.5) - _land.ceiling_at(x, z - 0.5)).normalized())
			uvs.append(Vector2(x, z))
			colors.append(map.colors.cliff_color.darkened(0.15).srgb_to_linear())
			if row < rows - 1 and column < columns - 1:
				var a := row * columns + column
				indices.append_array([a, a + columns, a + 1, a + 1, a + columns, a + columns + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var body := StaticBody3D.new()
	body.collision_layer = 1 | MapCliffs.CAMERA_LAYER
	PaintKit.add_mesh(body, mesh, look)
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	PaintKit.add_shape(body, shape)
	add_child(body)


## Call after the landmarks, so the spikes keep clear of them.
func hang_spikes() -> void:
	var look := PaintKit.paint(_map.colors.cliff_color, PaintKit.Surface.ROCK)
	var area := _land.tree_area
	for index in _map.stalactite_count:
		var spot := Vector2(_random.randf_range(area.position.x, area.end.x), _random.randf_range(area.position.y, area.end.y))
		if _land.edge_distance(spot.x, spot.y) > 0.98:
			continue
		var roof := _land.ceiling_at(spot.x, spot.y)
		var ground := _land.height_at(spot.x, spot.y)
		var length := (roof - ground) * _random.randf_range(0.12, 0.38)
		PaintKit.add_mesh(self, _spike(length, length * _random.randf_range(0.13, 0.2)), look, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(spot.x, roof + 0.4, spot.y)))
		# Some have grown a partner on the floor, where nobody needs to walk.
		if _random.randf() > 0.45 or not _land.is_clear(spot, MapLand.Growth.TREE) or not _land.fits(spot, 0.94, 3.0, 3.6):
			continue
		var tall := _random.randf_range(0.6, 2.2)
		var body := StaticBody3D.new()
		body.position = Vector3(spot.x, ground - 0.15, spot.y)
		PaintKit.add_mesh(body, _spike(tall, tall * 0.24), look)
		var post := CylinderShape3D.new()
		post.radius = tall * 0.17
		post.height = tall * 0.9
		PaintKit.add_shape(body, post, Transform3D(Basis(), Vector3.UP * tall * 0.45))
		add_child(body)


## A knobbly cone standing on its wide end.
func _spike(height: float, radius: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rings: Array[PackedVector3Array] = []
	for ring in 5:
		var share := ring / 4.0
		var points := PackedVector3Array()
		for side in 7:
			var out := Vector2.from_angle(side * TAU / 7.0 + ring * 0.3) * radius * pow(1.0 - share, 1.25) * _random.randf_range(0.8, 1.15)
			points.append(Vector3(out.x, share * height, out.y))
		rings.append(points)
	for ring in 4:
		for side in 7:
			var next := (side + 1) % 7
			for point: Vector3 in [rings[ring][side], rings[ring + 1][next], rings[ring][next], rings[ring][side], rings[ring + 1][side], rings[ring + 1][next]]:
				tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()
