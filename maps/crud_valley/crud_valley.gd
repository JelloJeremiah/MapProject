class_name CrudValleyMap
extends GameMap
## The first valley this project ever had (commit ca18741, 27 December 2026), kept to see how far the look has come.
## The builders below are the original code, moved here unchanged. Do not improve it: being crude is what it is for.
## Only the land's questions (CrudLand) and the start are new, so today's game can walk, fight and drive here.

## Height of the valley walls, in metres.
@export_range(5.0, 60.0, 1.0) var wall_height: float = 20.0
## Height of the bumps on the valley floor, in metres.
@export_range(0.0, 5.0, 0.1) var floor_bumps: float = 1.6

@export_group("Colors")
@export var grass_color: Color = Color("7fa650")
@export var dry_grass_color: Color = Color("b5ad58")
@export var cliff_color: Color = Color("8a6f63")
@export var leaf_color: Color = Color("4f8054")
@export var trunk_color: Color = Color("6b4a3a")
@export var stone_color: Color = Color("9a9190")


func _ready() -> void: # On purpose not the map kit's: none of its ground, cliffs, plants or far land belong here.
	colors = MapColors.new()
	terrain = _make_land()
	_shore.lay(terrain) # Or the last map's wet shores would still be felt here.
	MapNearby.clear()
	_build_ground()
	_build_jump_blocks()
	_scatter_trees_and_rocks()
	_spawn.position.y = terrain.height_at(_spawn.position.x, _spawn.position.z) + 0.1


func _make_land() -> MapLand:
	return CrudLand.new(map_seed, wall_height, floor_bumps)


func _build_ground() -> void:
	var land := terrain as CrudLand
	var columns := CrudLand.SIZE_X + 1
	var rows := CrudLand.SIZE_Z + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var heights := PackedFloat32Array()
	for row in rows:
		for column in columns:
			var x := column - CrudLand.SIZE_X * 0.5
			var z := row - CrudLand.SIZE_Z * 0.5
			var height := terrain.height_at(x, z)
			var normal := land.normal_at(x, z)
			var dry := smoothstep(-0.1, 0.35, land.bumps().get_noise_2d(x * 1.7, z * 1.7 + 300.0))
			var grass := grass_color.lerp(dry_grass_color, dry)
			var steep := 1.0 - smoothstep(0.6, 0.78, normal.y)
			heights.append(height)
			vertices.append(Vector3(x, height, z))
			normals.append(normal)
			colors.append(grass.lerp(cliff_color, steep))
			if row < CrudLand.SIZE_Z and column < CrudLand.SIZE_X:
				var corner := row * columns + column
				indices.append_array([corner, corner + 1, corner + columns])
				indices.append_array([corner + 1, corner + columns + 1, corner + columns])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := _flat_material(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true

	var shape := HeightMapShape3D.new()
	shape.map_width = columns
	shape.map_depth = rows
	shape.map_data = heights
	var body := StaticBody3D.new()
	body.name = "Ground"
	_add_mesh(body, mesh, material, Vector3.ZERO)
	_add_shape(body, shape, Vector3.ZERO)
	add_child(body)


## Three blocks of rising height near the start, for trying out the jump.
func _build_jump_blocks() -> void:
	var material := _flat_material(stone_color)
	for step in 3:
		var height := 0.9 * (step + 1)
		var x := 7.0 + step * 2.6
		var z := 30.0
		var box := BoxMesh.new()
		# Extra depth underground, so bumps never leave a gap underneath.
		box.size = Vector3(2.2, height + 3.0, 2.2)
		var shape := BoxShape3D.new()
		shape.size = box.size
		var body := StaticBody3D.new()
		body.name = "JumpBlock%d" % (step + 1)
		body.position = Vector3(x, terrain.height_at(7.0, z) + height - box.size.y * 0.5, z)
		_add_mesh(body, box, material, Vector3.ZERO)
		_add_shape(body, shape, Vector3.ZERO)
		add_child(body)


func _scatter_trees_and_rocks() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = map_seed
	var leaves := _flat_material(leaf_color)
	var trunk := _flat_material(trunk_color)
	var stone := _flat_material(stone_color)
	for index in tree_count + rock_count:
		var spot := _find_open_spot(random)
		var body := StaticBody3D.new()
		body.position = Vector3(spot.x, terrain.height_at(spot.x, spot.y), spot.y)
		body.rotation.y = random.randf() * TAU
		if index < tree_count:
			_fill_tree(body, random.randf_range(0.8, 1.5), trunk, leaves)
		else:
			_fill_rock(body, random.randf_range(0.5, 1.6), stone)
		add_child(body)


## Picks a place on the valley floor away from the start and the jump blocks.
func _find_open_spot(random: RandomNumberGenerator) -> Vector2:
	var spot := Vector2.ZERO
	for attempt in 50:
		spot.x = random.randf_range(-CrudLand.FLOOR_RADIUS.x, CrudLand.FLOOR_RADIUS.x)
		spot.y = random.randf_range(-CrudLand.FLOOR_RADIUS.y, CrudLand.FLOOR_RADIUS.y)
		var clear_of_start := spot.distance_to(Vector2(_spawn.position.x, _spawn.position.z)) > 9.0
		var clear_of_blocks := spot.distance_to(Vector2(9.6, 30.0)) > 7.0
		var clear_path := absf(spot.x) > 4.0
		if terrain.edge_distance(spot.x, spot.y) < 0.86 and clear_of_start and clear_of_blocks and clear_path:
			break
	return spot


func _fill_tree(body: StaticBody3D, size: float, trunk: Material, leaves: Material) -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16 * size
	trunk_mesh.bottom_radius = 0.26 * size
	trunk_mesh.height = 2.4 * size
	_add_mesh(body, trunk_mesh, trunk, Vector3.UP * 1.0 * size)
	for layer in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = (1.7 - layer * 0.4) * size
		cone.height = 2.0 * size
		cone.radial_segments = 10
		_add_mesh(body, cone, leaves, Vector3.UP * (2.6 + layer * 1.1) * size)
	var shape := CylinderShape3D.new()
	shape.radius = 0.28 * size
	shape.height = 4.0 * size
	_add_shape(body, shape, Vector3.UP * 1.8 * size)


func _fill_rock(body: StaticBody3D, size: float, stone: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 1.5
	mesh.radial_segments = 7
	mesh.rings = 3
	_add_mesh(body, mesh, stone, Vector3.UP * 0.2 * size)
	_add_shape(body, mesh.create_convex_shape(), Vector3.UP * 0.2 * size)


func _flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.metallic_specular = 0.0
	return material


func _add_mesh(body: Node3D, mesh: Mesh, material: Material, offset: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = offset
	body.add_child(instance)


func _add_shape(body: StaticBody3D, shape: Shape3D, offset: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = offset
	body.add_child(collision)
