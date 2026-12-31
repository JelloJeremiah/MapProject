class_name MapFoliage
extends Node3D
## Leafy trees, rocks and distant forest.

## The far forest is split into squares this wide, so what is out of sight costs nothing.
const FOREST_PATCH: float = 130.0

## Where the trees and rocks stand, as x, z and size, so the undergrowth can gather around them.
var trees: Array[Vector3] = []
var rocks: Array[Vector3] = []

var _terrain: MapLand
var _map: GameMap
var _random := RandomNumberGenerator.new()


func build(map: GameMap) -> void:
	_terrain = map.terrain
	_map = map
	_random.seed = map.map_seed
	var grass := MapGrass.new()
	grass.name = "Grass"
	add_child(grass)
	grass.build(map)
	_random.seed = map.map_seed + 20 # So changes to the grass never move the trees.
	_grow_trees()
	_place_rocks()
	_grow_far_forest()


func _grow_trees() -> void:
	var shapes: Dictionary = {}
	var bark := PaintKit.paint(_map.colors.trunk_color, PaintKit.Surface.BARK)
	var canopies: Array[ArrayMesh] = []
	for variant in 4:
		canopies.append(_canopy_mesh())
	var looks: Array[ShaderMaterial] = []
	for color in _map.colors.leaf_colors:
		looks.append(PaintKit.material(PaintKit.LEAVES, {&"base_color": color, &"translucency": 0.45, &"rim_amount": 0.4}))
	if _map.graphic_trees and _map.tree_count >= 8:
		GraphicTree.grow_shapes([_map.map_seed + 700, _map.map_seed + 701, _map.map_seed + 702], shapes)
	for index in _map.tree_count:
		var spot := _open_spot(true)
		if spot == Vector2.INF:
			break
		var size := _random.randf_range(0.85, 1.6)
		trees.append(Vector3(spot.x, spot.y, size))
		var body := StaticBody3D.new()
		body.position = Vector3(spot.x, _terrain.height_at(spot.x, spot.y) - 0.1, spot.y)
		body.rotation.y = _random.randf() * TAU
		body.set_meta(&"struck", "wood")
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.13
		trunk.bottom_radius = 0.32
		trunk.height = 3.6
		trunk.radial_segments = 9
		var lean := Basis(Vector3.BACK, _random.randf_range(-0.08, 0.08)).scaled(Vector3.ONE * size)
		PaintKit.add_mesh(body, trunk, bark, Transform3D(lean, Vector3.UP * 1.75 * size))
		for branch in 3:
			var limb := CylinderMesh.new()
			limb.top_radius = 0.05
			limb.bottom_radius = 0.12
			limb.height = 2.0
			limb.radial_segments = 6
			var turn := Basis(Vector3.UP, branch * TAU / 3.0 + 0.5) * Basis(Vector3.BACK, 0.75)
			var middle := Vector3.UP * 2.9 + turn.y * 0.9
			PaintKit.add_mesh(body, limb, bark, Transform3D(turn.scaled(Vector3.ONE * size), middle * size))
		var tint := 0 if _random.randf() < 0.55 else _random.randi() % looks.size()
		if _map.graphic_trees:
			add_child(_graphic_tree(body.position, size, _map.colors.leaf_colors[tint], index, shapes))
			body.free()
			continue
		var look := looks[tint]
		PaintKit.add_mesh(body, canopies[index % canopies.size()], look, Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.UP * 4.6 * size))
		var shape := CylinderShape3D.new()
		shape.radius = 0.32 * size
		shape.height = 4.0 * size
		PaintKit.add_shape(body, shape, Transform3D(Basis(), Vector3.UP * 1.9 * size))
		add_child(body)


## A tree in the graphic style. Kinds gather in groves, and only broad leaves turn in autumn.
func _graphic_tree(place: Vector3, size: float, leaf: Color, index: int, shapes: Dictionary) -> GraphicTree:
	var green := leaf.h > 0.18 and leaf.h < 0.5
	var grove := _terrain.detail_noise(place.x * 1.1 + 80.0, place.z * 1.1 + 400.0) + (index % 5) * 0.05 - 0.1
	var species := GraphicTree.Species.OAK
	if grove > 0.16:
		species = GraphicTree.Species.BIRCH
	elif green and grove < -0.2:
		species = GraphicTree.Species.SPRUCE if index % 3 > 0 else GraphicTree.Species.PINE
	var tree := GraphicTree.new()
	tree.name = "Tree%d" % index
	tree.position = place + Vector3.UP * 0.1
	tree.rotation.y = index * 2.4
	tree.grow(_map.map_seed + 700 + index % 3, size * 0.82, species, GraphicTree.tones_for(leaf, species), shapes)
	return tree


## Many leaf dabs over a few round clumps. Normals point outward so it shades softly.
func _canopy_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clumps: Array[Vector4] = [Vector4(0.0, 0.3, 0.0, 1.75)]
	for clump in 5:
		var angle := clump * TAU / 5.0 + _random.randf_range(-0.3, 0.3)
		clumps.append(Vector4(cos(angle) * 1.45, _random.randf_range(-0.7, 0.5), sin(angle) * 1.45, _random.randf_range(0.95, 1.3)))
	clumps.append(Vector4(_random.randf_range(-0.5, 0.5), 1.6, _random.randf_range(-0.5, 0.5), 1.1))
	for clump in clumps:
		var center := Vector3(clump.x, clump.y, clump.z)
		for dab in int(75.0 * clump.w):
			var outward := Vector3(_random.randfn(), _random.randfn(), _random.randfn()).normalized()
			var place := center + outward * clump.w * _random.randf_range(0.8, 1.05)
			var facing := (outward + Vector3(_random.randfn(), _random.randfn(), _random.randfn()) * 0.35).normalized()
			var side := facing.cross(Vector3(_random.randfn(), _random.randfn(), _random.randfn())).normalized()
			var up := side.cross(facing)
			var reach := _random.randf_range(0.38, 0.62)
			var normal := (outward * 0.6 + (place - Vector3.UP * 0.2).normalized() * 0.6).normalized()
			var tone := Color(_random.randf(), _random.randf(), _random.randf())
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				tool.set_normal(normal)
				tool.set_color(tone)
				tool.set_uv(corner * 0.5 + Vector2(0.5, 0.5))
				tool.add_vertex(place + (side * corner.x + up * corner.y) * reach)
	return tool.commit()


func _place_rocks() -> void:
	var look := PaintKit.paint(_map.colors.stone_color, PaintKit.Surface.ROCK)
	look.set_shader_parameter(&"calm_rock", _map.calm_rock)
	look.set_shader_parameter(&"surface_scale", lerpf(1.0, 1.8, _map.calm_rock))
	if _map.broken_rock:
		look = RockForm.look(_map, true)
		look.set_shader_parameter(&"base_color", _map.colors.cliff_color.lerp(_map.colors.stone_color, 0.35))
	for index in _map.rock_count:
		var spot := _open_spot(false)
		if spot == Vector2.INF:
			break
		var size := _random.randf_range(0.4, 1.7)
		rocks.append(Vector3(spot.x, spot.y, size))
		if _map.broken_rock:
			var stone := LedgeDress.boulder(_random.randi(), size * 1.7, look)
			stone.position = _terrain.ground(spot) - Vector3.UP * 0.16 * size
			stone.rotation.y = _random.randf() * TAU
			add_child(stone)
			continue
		var points := PackedVector3Array()
		for point in 14:
			var outward := Vector3(_random.randfn(), _random.randfn(), _random.randfn()).normalized()
			points.append(outward * size * Vector3(1.0, 0.7, 0.85) * _random.randf_range(0.85, 1.1))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var body := StaticBody3D.new()
		body.position = Vector3(spot.x, _terrain.height_at(spot.x, spot.y) + 0.15 * size, spot.y)
		PaintKit.add_shape(body, shape)
		PaintKit.add_mesh(body, PaintKit.faceted(shape), look)
		add_child(body)


func _grow_far_forest() -> void:
	var places: Array[Transform3D] = []
	var attempts := 0
	while places.size() < _map.far_tree_count and attempts < _map.far_tree_count * 8:
		attempts += 1
		var spot := _terrain.far_tree_spot(_random)
		if spot == Vector2.INF:
			continue
		var height := _terrain.height_at(spot.x, spot.y)
		if absf(_terrain.height_at(spot.x + 2.0, spot.y) - height) > 2.0:
			continue
		var size := _random.randf_range(1.0, 2.1)
		var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(size, size * _random.randf_range(0.9, 1.3), size))
		places.append(Transform3D(turn, Vector3(spot.x, height - 0.4, spot.y)))
	if places.is_empty():
		return
	var pine := GraphicTree.far_spruce(_map.map_seed) if _map.graphic_trees else _pine_mesh()
	var look := PaintKit.material(PaintKit.PAINT, {&"rim_amount": 0.04, &"snow_catch": 0.3})
	if _map.graphic_trees:
		look = GraphicTree.leaf_look(GraphicTree.tones_for(_map.colors.pine_color, GraphicTree.Species.SPRUCE), Vector4(0.0, 3.6, 0.0, 5.0))
	var groves: Dictionary[Vector2i, Array] = {}
	for place in places:
		groves.get_or_add(Vector2i(floori(place.origin.x / FOREST_PATCH), floori(place.origin.z / FOREST_PATCH)), []).append(place)
	for cell: Vector2i in groves:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = pine
		multimesh.instance_count = groves[cell].size()
		for index in groves[cell].size():
			multimesh.set_instance_transform(index, groves[cell][index])
		var forest := MultiMeshInstance3D.new()
		forest.multimesh = multimesh
		forest.material_override = look
		add_child(forest)


func _pine_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var layers: Array = [
		[0.0, 1.6, 0.3, 0.25, _map.colors.trunk_color], [1.2, 4.2, 1.9, 0.0, _map.colors.pine_color],
		[2.9, 5.8, 1.5, 0.0, _map.colors.pine_color], [4.6, 7.6, 1.05, 0.0, _map.colors.pine_color]]
	for layer: Array in layers:
		var color: Color = layer[4]
		tool.set_color(color.srgb_to_linear())
		for side in 8:
			var a := Vector3(cos(side * TAU / 8.0), 0.0, sin(side * TAU / 8.0))
			var b := Vector3(cos((side + 1) * TAU / 8.0), 0.0, sin((side + 1) * TAU / 8.0))
			var low := Vector3.UP * float(layer[0])
			var high := Vector3.UP * float(layer[1])
			var wide: float = layer[2]
			var narrow: float = layer[3]
			tool.set_normal((a + b + Vector3.UP * 0.8).normalized())
			for point: Vector3 in [a * wide + low, b * narrow + high, b * wide + low, a * wide + low, a * narrow + high, b * narrow + high]:
				tool.add_vertex(point)
	return tool.commit()


## Finds somewhere that suits a tree or a rock, or Vector2.INF if the map is full.
func _open_spot(tall: bool) -> Vector2:
	var area := _terrain.tree_area
	for attempt in 200:
		var spot := Vector2(_random.randf_range(area.position.x, area.end.x), _random.randf_range(area.position.y, area.end.y))
		if not _terrain.fits(spot, 0.88, 4.0, 4.5 if tall else 1.5) or not _terrain.is_clear(spot, MapLand.Growth.TREE):
			continue
		if tall and _terrain.blocks_view(spot.x, spot.y):
			continue
		return spot
	return Vector2.INF
