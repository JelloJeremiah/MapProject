class_name ValleyMap
extends Node3D
## Builds the valley from a height formula, so the ground you see, the ground you
## stand on and (later) the combat grid all agree.

## Change this number for a different arrangement of hills, trees and rocks.
@export var map_seed: int = 7
## Height of the valley walls, in metres.
@export_range(5.0, 60.0, 1.0) var wall_height: float = 20.0
## Height of the bumps on the valley floor, in metres.
@export_range(0.0, 5.0, 0.1) var floor_bumps: float = 1.6
@export_range(0, 200) var tree_count: int = 45
@export_range(0, 200) var rock_count: int = 25

@export_group("Colors")
@export var grass_color: Color = Color("7fa650")
@export var dry_grass_color: Color = Color("b5ad58")
@export var cliff_color: Color = Color("8a6f63")
@export var leaf_color: Color = Color("4f8054")
@export var trunk_color: Color = Color("6b4a3a")
@export var stone_color: Color = Color("9a9190")

## Ground size in metres. The walkable floor is an oval inside it.
const SIZE_X: int = 128
const SIZE_Z: int = 160
const FLOOR_RADIUS := Vector2(44.0, 62.0)

var _noise := FastNoiseLite.new()

@onready var _spawn: Marker3D = $SpawnPoint


func _ready() -> void:
	_noise.seed = map_seed
	_noise.frequency = 0.03
	_noise.fractal_octaves = 3
	_build_ground()
	_build_jump_blocks()
	_scatter_trees_and_rocks()
	_spawn.position.y = height_at(_spawn.position.x, _spawn.position.z) + 0.1


## 0 at the middle of the valley, about 1 where the walls begin.
func edge_distance(x: float, z: float) -> float:
	var oval := Vector2(x / FLOOR_RADIUS.x, z / FLOOR_RADIUS.y).length()
	return oval + _noise.get_noise_2d(x + 500.0, z) * 0.12


func height_at(x: float, z: float) -> float:
	var wall := smoothstep(0.88, 1.2, edge_distance(x, z))
	var rim := wall_height * (1.0 + 0.5 * _noise.get_noise_2d(x, z + 900.0))
	return _noise.get_noise_2d(x, z) * floor_bumps * 2.0 + wall * rim


func normal_at(x: float, z: float) -> Vector3:
	var slope_x := height_at(x - 0.5, z) - height_at(x + 0.5, z)
	var slope_z := height_at(x, z - 0.5) - height_at(x, z + 0.5)
	return Vector3(slope_x, 1.0, slope_z).normalized()


func _build_ground() -> void:
	var columns := SIZE_X + 1
	var rows := SIZE_Z + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var heights := PackedFloat32Array()
	for row in rows:
		for column in columns:
			var x := column - SIZE_X * 0.5
			var z := row - SIZE_Z * 0.5
			var height := height_at(x, z)
			var normal := normal_at(x, z)
			var dry := smoothstep(-0.1, 0.35, _noise.get_noise_2d(x * 1.7, z * 1.7 + 300.0))
			var grass := grass_color.lerp(dry_grass_color, dry)
			var steep := 1.0 - smoothstep(0.6, 0.78, normal.y)
			heights.append(height)
			vertices.append(Vector3(x, height, z))
			normals.append(normal)
			colors.append(grass.lerp(cliff_color, steep))
			if row < SIZE_Z and column < SIZE_X:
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
		body.position = Vector3(x, height_at(7.0, z) + height - box.size.y * 0.5, z)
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
		body.position = Vector3(spot.x, height_at(spot.x, spot.y), spot.y)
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
		spot.x = random.randf_range(-FLOOR_RADIUS.x, FLOOR_RADIUS.x)
		spot.y = random.randf_range(-FLOOR_RADIUS.y, FLOOR_RADIUS.y)
		var clear_of_start := spot.distance_to(Vector2(_spawn.position.x, _spawn.position.z)) > 9.0
		var clear_of_blocks := spot.distance_to(Vector2(9.6, 30.0)) > 7.0
		var clear_path := absf(spot.x) > 4.0
		if edge_distance(spot.x, spot.y) < 0.86 and clear_of_start and clear_of_blocks and clear_path:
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
