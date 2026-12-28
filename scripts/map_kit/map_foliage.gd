class_name MapFoliage
extends Node3D
## Grass, flowers, leafy trees, rocks and distant forest.

const PATCH: float = 20.0
## What a map asks for, and the kinds of tuft it is made of.
enum Meadow { MEADOW, LAWN, WILD, DRY }
enum Grass { SHORT, FULL, TALL, WIRY }
## Blades and seed stems in a tuft, blade height and half its width in metres, how much it droops and sways.
const GRASS_SHAPES: Dictionary = {
	Grass.SHORT: {blades = 11, stems = 0, low = 0.17, high = 0.32, half = 0.024, droop = 0.6, sway = 0.45},
	Grass.FULL: {blades = 9, stems = 0, low = 0.34, high = 0.62, half = 0.029, droop = 0.7, sway = 1.0},
	Grass.TALL: {blades = 7, stems = 2, low = 0.5, high = 0.82, half = 0.028, droop = 0.8, sway = 1.4},
	Grass.WIRY: {blades = 10, stems = 1, low = 0.32, high = 0.6, half = 0.018, droop = 0.45, sway = 0.9},
}
## Grass patches farther than this many metres are drawn with one triangle per blade instead of three.
const PLAIN_GRASS_FROM: float = 34.0
## The far forest is split into squares this wide, so what is out of sight costs nothing.
const FOREST_PATCH: float = 130.0

## Where the trees and rocks stand, as x, z and size, so the undergrowth can gather around them.
var trees: Array[Vector3] = []
var rocks: Array[Vector3] = []

var _patches: Array[MultiMeshInstance3D] = []
var _terrain: MapLand
var _map: GameMap
var _random := RandomNumberGenerator.new()


func build(map: GameMap) -> void:
	_terrain = map.terrain
	_map = map
	_random.seed = map.map_seed
	add_to_group(&"foliage")
	_grow_grass()
	_random.seed = map.map_seed + 20 # So changes to the grass never move the trees.
	_grow_trees()
	_place_rocks()
	_grow_far_forest()


## Shows a share of the grass, from 0 to 1. Used by the graphics quality setting.
func set_grass_amount(share: float) -> void:
	for patch in _patches:
		patch.multimesh.visible_instance_count = int(patch.multimesh.instance_count * share)


func _grow_grass() -> void:
	var look := PaintKit.material(PaintKit.GRASS, {&"translucency": 0.3, &"rim_amount": 0.0})
	var spots: Dictionary[Vector3i, Array] = {} # Square of ground and kind of grass.
	var area := _terrain.grass_area
	var tries := 0
	while tries < _map.grass_tufts:
		# Grass grows in clumps that share their kind, height and shade, with loose tufts between.
		var middle := Vector2(_random.randf_range(area.position.x, area.end.x), _random.randf_range(area.position.y, area.end.y))
		var kind := _grass_kind(middle)
		var height := _random.randf_range(0.8, 1.2)
		var bright := _random.randf_range(0.88, 1.12)
		var tufts := 1 if _random.randf() < 0.45 else _random.randi_range(4, 9)
		for tuft in tufts:
			tries += 1
			var away := Vector2.from_angle(_random.randf() * TAU) * _random.randf() * (0.12 * tufts)
			var spot := middle + away
			if not _terrain.fits(spot, 0.99, 0.8, 2.6) or _terrain.is_bare(spot):
				continue
			var slope := _terrain.slope(spot)
			var bare := _terrain.bareness(spot)
			if slope.y < 0.75 or _random.randf() < bare:
				continue
			var bloom := _terrain.detail_noise(spot.x * 2.0 + 50.0, spot.y * 2.0) > 0.22 and _random.randf() < 0.13
			# The middle of a clump stands tallest and the rest lean away from it.
			var size := height * _random.randf_range(0.85, 1.1) * (1.0 - 0.25 * away.length()) * (1.0 - 0.5 * bare)
			var facing := (-away.angle() if tufts > 1 else _random.randf() * TAU) + _random.randf_range(-0.7, 0.7)
			var place := Transform3D(Basis(Vector3.UP, facing).scaled(Vector3.ONE * size), _terrain.ground(spot) + Vector3.DOWN * 0.03)
			var color := _terrain.color_at(spot.x, spot.y, 0.0, slope.y, _map.colors)
			if bloom:
				color = _map.colors.flower_colors[_random.randi() % _map.colors.flower_colors.size()]
			var custom := Color(slope.x, slope.z, bright * _random.randf_range(0.95, 1.05), 1.0 if bloom else GRASS_SHAPES[kind].sway)
			var cell := Vector3i(floori(spot.x / PATCH), floori(spot.y / PATCH), -1 if bloom else int(kind))
			spots.get_or_add(cell, []).append([place, color.srgb_to_linear(), custom])
	var near: Dictionary[int, Mesh] = {-1: _flower_mesh()}
	var far: Dictionary[int, Mesh] = {-1: null}
	for kind: int in GRASS_SHAPES:
		near[kind] = _tuft_mesh(GRASS_SHAPES[kind], true)
		far[kind] = _tuft_mesh(GRASS_SHAPES[kind], false)
	for cell in spots:
		_add_patch(near[cell.z], look, spots[cell], 0.0, PLAIN_GRASS_FROM if far[cell.z] != null else 0.0)
		if far[cell.z] != null:
			_add_patch(far[cell.z], look, spots[cell], PLAIN_GRASS_FROM, 0.0)


## Which grass grows here. Kinds change over tens of metres, with ragged borders.
func _grass_kind(spot: Vector2) -> Grass:
	if _map.grass_type == Meadow.LAWN:
		return Grass.SHORT
	var ragged := _random.randf_range(-0.12, 0.12)
	var tall := _terrain.detail_noise(spot.x * 0.9 + 20.0, spot.y * 0.9 + 140.0) + ragged
	var dry := _terrain.detail_noise(spot.x * 1.2, spot.y * 1.2 + 300.0) + ragged # The same noise that yellows the ground.
	if dry > (-0.2 if _map.grass_type == Meadow.DRY else 0.2):
		return Grass.WIRY
	if tall > (0.02 if _map.grass_type == Meadow.WILD else 0.2):
		return Grass.TALL
	if tall < (-0.3 if _map.grass_type == Meadow.WILD else -0.08):
		return Grass.SHORT
	return Grass.FULL


## `from` and `to` are how far away it is drawn. 0 means no limit.
func _add_patch(mesh: Mesh, look: Material, plants: Array, from: float, to: float) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = plants.size()
	for index in plants.size():
		multimesh.set_instance_transform(index, plants[index][0])
		multimesh.set_instance_color(index, plants[index][1])
		multimesh.set_instance_custom_data(index, plants[index][2])
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = multimesh
	patch.material_override = look
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.extra_cull_margin = 1.0
	patch.layers = WaterMirror.UNREFLECTED
	patch.visibility_range_begin = from
	patch.visibility_range_end = to
	add_child(patch)
	_patches.append(patch)


## Tapering blades that fan out toward +X and droop. From afar each blade is a single triangle.
func _tuft_mesh(shape: Dictionary, detailed: bool) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 7 # The near and far versions must have the same blades.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := PackedFloat32Array([0.0, 0.4, 0.75, 1.0] if detailed else [0.0, 1.0])
	for blade: int in shape.blades + shape.stems:
		var is_stem: bool = blade >= shape.blades
		var way := Vector3.RIGHT.rotated(Vector3.UP, random.randf_range(-2.2, 2.2))
		var side := way.rotated(Vector3.UP, PI * 0.5 + random.randf_range(-0.7, 0.7))
		var root := way * random.randf_range(0.0, 0.13) + side * random.randf_range(-0.08, 0.08)
		var tall := random.randf_range(shape.low, shape.high) * (1.25 if is_stem else 1.0)
		var reach := tall * random.randf_range(0.4, 1.0) * (float(shape.droop) * (0.5 if is_stem else 1.0))
		var half: float = shape.half * (0.4 if is_stem else 1.0) * (1.0 if detailed else 1.3)
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for step in steps:
			var along := root + way * reach * step * step + Vector3.UP * tall * (step - 0.35 * float(shape.droop) * step * step)
			var width := half * (1.0 - pow(step, 1.8))
			left.append(along - side * width)
			right.append(along + side * width)
		for part in steps.size() - 1:
			var corners: Array = [[left[part], steps[part]], [right[part], steps[part]], [right[part + 1], steps[part + 1]]]
			if part < steps.size() - 2:
				corners += [[left[part], steps[part]], [right[part + 1], steps[part + 1]], [left[part + 1], steps[part + 1]]]
			for corner: Array in corners:
				tool.set_uv(Vector2(0.5, corner[1]))
				tool.add_vertex(corner[0])
		if is_stem:
			# A slim seed head, crossed so it shows from every side.
			var tip := left[left.size() - 1]
			for across: Vector3 in [side, way]:
				for corner: Vector3 in [tip + Vector3.DOWN * 0.13, tip + across * 0.018, tip + Vector3.UP * 0.06, tip + Vector3.DOWN * 0.13, tip + Vector3.UP * 0.06, tip - across * 0.018]:
					tool.set_uv(Vector2(1.0, 1.0))
					tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


## Three small blossoms that stand among the grass.
func _flower_mesh() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blossom in 3:
		var outward := Vector3.RIGHT.rotated(Vector3.UP, blossom * TAU / 3.0 + random.randf())
		var tip := outward * random.randf_range(0.08, 0.4) + Vector3.UP * random.randf_range(0.28, 0.5)
		for petal in 5:
			var spin := petal * TAU / 5.0
			var reach := Vector3(cos(spin), 0.35, sin(spin)) * 0.075
			var width := Vector3(-sin(spin), 0.0, cos(spin)) * 0.035
			for point: Vector3 in [tip, tip + reach + width, tip + reach - width]:
				tool.set_uv(Vector2(0.5, 1.0))
				tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()


func _grow_trees() -> void:
	var bark := PaintKit.paint(_map.colors.trunk_color, PaintKit.Surface.BARK)
	var canopies: Array[ArrayMesh] = []
	for variant in 4:
		canopies.append(_canopy_mesh())
	var looks: Array[ShaderMaterial] = []
	for color in _map.colors.leaf_colors:
		looks.append(PaintKit.material(PaintKit.LEAVES, {&"base_color": color, &"translucency": 0.45, &"rim_amount": 0.4}))
	for index in _map.tree_count:
		var spot := _open_spot(true)
		if spot == Vector2.INF:
			break
		var size := _random.randf_range(0.85, 1.6)
		trees.append(Vector3(spot.x, spot.y, size))
		var body := StaticBody3D.new()
		body.position = Vector3(spot.x, _terrain.height_at(spot.x, spot.y) - 0.1, spot.y)
		body.rotation.y = _random.randf() * TAU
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
		var look := looks[0 if _random.randf() < 0.55 else _random.randi() % looks.size()]
		PaintKit.add_mesh(body, canopies[index % canopies.size()], look, Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.UP * 4.6 * size))
		var shape := CylinderShape3D.new()
		shape.radius = 0.32 * size
		shape.height = 4.0 * size
		PaintKit.add_shape(body, shape, Transform3D(Basis(), Vector3.UP * 1.9 * size))
		add_child(body)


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
	for index in _map.rock_count:
		var spot := _open_spot(false)
		if spot == Vector2.INF:
			break
		var size := _random.randf_range(0.4, 1.7)
		rocks.append(Vector3(spot.x, spot.y, size))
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
	var pine := _pine_mesh()
	var look := PaintKit.material(PaintKit.PAINT, {&"rim_amount": 0.04, &"snow_catch": 0.3})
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
