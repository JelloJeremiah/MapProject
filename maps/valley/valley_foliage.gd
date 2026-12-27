class_name ValleyFoliage
extends Node3D
## Grass, flowers, leafy trees, rocks and distant forest.

const PATCH: float = 20.0

var _patches: Array[MultiMeshInstance3D] = []
var _terrain: ValleyTerrain
var _map: ValleyMap
var _random := RandomNumberGenerator.new()


func build(terrain: ValleyTerrain, map: ValleyMap) -> void:
	_terrain = terrain
	_map = map
	_random.seed = map.map_seed
	add_to_group(&"foliage")
	_grow_grass()
	_grow_trees()
	_place_rocks()
	_grow_far_forest()


## Shows a share of the grass, from 0 to 1. Used by the graphics quality setting.
func set_grass_amount(share: float) -> void:
	for patch in _patches:
		patch.multimesh.visible_instance_count = int(patch.multimesh.instance_count * share)


func _grow_grass() -> void:
	var tuft := _tuft_mesh(false)
	var flower := _tuft_mesh(true)
	var look := PaintKit.material(PaintKit.GRASS, {&"translucency": 0.3, &"rim_amount": 0.0})
	var spots: Dictionary[Vector2i, Array] = {}
	for index in _map.grass_tufts:
		var x := _random.randf_range(-62.0, 62.0)
		var z := _random.randf_range(-70.0, 66.0)
		if _terrain.edge_distance(x, z) > 0.99 or z < _terrain.cliff_line(x) + 0.8:
			continue
		if absf(x - _terrain.stream_center(z)) < 2.5:
			continue
		if absf(_terrain.height_at(x + 0.5, z) - _terrain.height_at(x - 0.5, z)) > 0.7 or absf(_terrain.height_at(x, z + 0.5) - _terrain.height_at(x, z - 0.5)) > 0.7:
			continue
		var cell := Vector2i(floori(x / PATCH), floori(z / PATCH))
		spots.get_or_add(cell, []).append(Vector2(x, z))
	for cell: Vector2i in spots:
		var blooms: Array = []
		var plain: Array = []
		for spot: Vector2 in spots[cell]:
			var bloom := _terrain.detail_noise(spot.x * 2.0 + 50.0, spot.y * 2.0) > 0.22 and _random.randf() < 0.13
			(blooms if bloom else plain).append(spot)
		_add_patch(tuft, look, plain, false)
		_add_patch(flower, look, blooms, true)


func _add_patch(mesh: Mesh, look: Material, spots: Array, blooming: bool) -> void:
	if spots.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = spots.size()
	for index in spots.size():
		var spot: Vector2 = spots[index]
		var size := _random.randf_range(0.7, 1.25) * (1.0 + 0.5 * _terrain.detail_noise(spot.x * 1.5, spot.y * 1.5 + 80.0))
		var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size)
		multimesh.set_instance_transform(index, Transform3D(turn, Vector3(spot.x, _terrain.height_at(spot.x, spot.y) - 0.03, spot.y)))
		var color := _terrain.color_at(spot.x, spot.y, 0.0, 1.0, _map)
		if blooming:
			color = _map.flower_colors[_random.randi() % _map.flower_colors.size()]
		color = color.lightened(_random.randf() * 0.12)
		multimesh.set_instance_color(index, color.srgb_to_linear())
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = multimesh
	patch.material_override = look
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.extra_cull_margin = 1.0
	add_child(patch)
	_patches.append(patch)


## A few curved blades, or a few stems with petals.
func _tuft_mesh(blooming: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := 3 if blooming else 8
	for blade in blades:
		var angle := blade * TAU / blades + _random.randf()
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-outward.z, 0.0, outward.x)
		var root := outward * _random.randf_range(0.02, 0.2)
		var height := _random.randf_range(0.28, 0.5)
		var bend := outward * _random.randf_range(0.06, 0.2)
		var half := 0.022
		var middle := root + bend * 0.35 + Vector3.UP * height * 0.55
		var tip := root + bend + Vector3.UP * height
		if blooming:
			for petal in 5:
				var spin := petal * TAU / 5.0
				var reach := (Vector3(cos(spin), 0.35, sin(spin))) * 0.075
				var width := Vector3(-sin(spin), 0.0, cos(spin)) * 0.035
				for point: Vector3 in [tip, tip + reach + width, tip + reach - width]:
					tool.set_uv(Vector2(0.5, 1.0))
					tool.add_vertex(point)
			continue
		var parts: Array = [
			[root - side * half, 0.0], [root + side * half, 0.0], [middle + side * half * 0.8, 0.55],
			[root - side * half, 0.0], [middle + side * half * 0.8, 0.55], [middle - side * half * 0.8, 0.55],
			[middle - side * half * 0.8, 0.55], [middle + side * half * 0.8, 0.55], [tip, 1.0]]
		for part: Array in parts:
			tool.set_uv(Vector2(0.5, part[1]))
			tool.add_vertex(part[0])
	tool.generate_normals()
	return tool.commit()


func _grow_trees() -> void:
	var bark := PaintKit.paint(_map.trunk_color)
	var canopies: Array[ArrayMesh] = []
	for variant in 4:
		canopies.append(_canopy_mesh())
	var looks: Array[ShaderMaterial] = []
	for color in _map.leaf_colors:
		looks.append(PaintKit.material(PaintKit.LEAVES, {&"base_color": color, &"translucency": 0.45, &"rim_amount": 0.4}))
	for index in _map.tree_count:
		var spot := _open_spot(true)
		var size := _random.randf_range(0.85, 1.6)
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
	var look := PaintKit.paint(_map.stone_color)
	for index in _map.rock_count:
		var spot := _open_spot(false)
		var size := _random.randf_range(0.4, 1.7)
		var points := PackedVector3Array()
		for point in 14:
			var outward := Vector3(_random.randfn(), _random.randfn(), _random.randfn()).normalized()
			points.append(outward * size * Vector3(1.0, 0.7, 0.85) * _random.randf_range(0.85, 1.1))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var body := StaticBody3D.new()
		body.position = Vector3(spot.x, _terrain.height_at(spot.x, spot.y) + 0.15 * size, spot.y)
		PaintKit.add_shape(body, shape)
		PaintKit.add_mesh(body, _solid_from(shape), look)
		add_child(body)


## Turns a rounded cloud of points into a faceted rock.
func _solid_from(shape: ConvexPolygonShape3D) -> ArrayMesh:
	var faces := PackedVector3Array()
	var points := shape.points
	for a in points.size():
		for b in points.size():
			for c in points.size():
				if a >= b or a >= c or b == c:
					continue
				var plane := Plane(points[a], points[b], points[c])
				var outside := false
				for point in points:
					if plane.distance_to(point) > 0.0001:
						outside = true
						break
				if not outside and plane.normal != Vector3.ZERO:
					faces.append_array([points[a], points[b], points[c]])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for point in faces:
		tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()


func _grow_far_forest() -> void:
	var places: Array[Transform3D] = []
	var attempts := 0
	while places.size() < _map.far_tree_count and attempts < _map.far_tree_count * 8:
		attempts += 1
		var on_lowland := _random.randf() < 0.55
		var x := _random.randf_range(-650.0, 650.0) * (1.0 if on_lowland else 0.45)
		var z := _random.randf_range(-1000.0, -90.0) if on_lowland else _random.randf_range(-70.0, 260.0)
		if not on_lowland and (_terrain.edge_distance(x, z) < 1.2 or z < _terrain.cliff_line(x) + 4.0):
			continue
		if _terrain.detail_noise(x * 0.35, z * 0.35 + 60.0) < -0.05:
			continue
		var height := _terrain.height_at(x, z)
		if on_lowland and (height < ValleyTerrain.LAKE_LEVEL + 1.0 or height > -20.0):
			continue
		if absf(_terrain.height_at(x + 2.0, z) - height) > 2.0:
			continue
		var size := _random.randf_range(1.0, 2.1)
		var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(size, size * _random.randf_range(0.9, 1.3), size))
		places.append(Transform3D(turn, Vector3(x, height - 0.4, z)))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _pine_mesh()
	multimesh.instance_count = places.size()
	for index in places.size():
		multimesh.set_instance_transform(index, places[index])
	var forest := MultiMeshInstance3D.new()
	forest.multimesh = multimesh
	forest.material_override = PaintKit.material(PaintKit.PAINT, {&"rim_amount": 0.04, &"snow_catch": 0.3})
	add_child(forest)


func _pine_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var layers: Array = [
		[0.0, 1.6, 0.3, 0.25, _map.trunk_color], [1.2, 4.2, 1.9, 0.0, _map.pine_color],
		[2.9, 5.8, 1.5, 0.0, _map.pine_color], [4.6, 7.6, 1.05, 0.0, _map.pine_color]]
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


## Finds somewhere on the meadow that keeps the start, the ruins and the view clear.
func _open_spot(tall: bool) -> Vector2:
	var spot := Vector2.ZERO
	for attempt in 200:
		spot = Vector2(_random.randf_range(-52.0, 52.0), _random.randf_range(-62.0, 58.0))
		if _terrain.edge_distance(spot.x, spot.y) > 0.88 or spot.y < _terrain.cliff_line(spot.x) + 4.0:
			continue
		if absf(spot.x - _terrain.stream_center(spot.y)) < (4.5 if tall else 1.5):
			continue
		if spot.distance_to(Vector2(0.0, 40.0)) < 9.0:
			continue
		if spot.distance_to(ValleyRuins.CIRCLE) < 11.0 or spot.distance_to(ValleyRuins.ARCH) < 9.0:
			continue
		# Keep a wedge clear from the start toward the sun and the great tower.
		var ahead := 40.0 - spot.y
		if tall and ahead > 0.0 and spot.x > -5.0 - ahead * 0.17 and spot.x < 5.0 + ahead * 0.3:
			continue
		break
	return spot
