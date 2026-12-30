class_name MapUndergrowth
extends Node3D
## Bushes, ferns, broad leaves, wildflowers, mushrooms and fallen logs.
## They gather where they would in nature: around trees and rocks, by the water and along the walls.

const PATCH: float = 28.0
const FOLDER: String = "res://assets/quaternius/nature/"
const LEAVES: Texture2D = preload(FOLDER + "Leaves.png")
const PETALS: Texture2D = preload(FOLDER + "Flowers.png")
const MUSHROOMS: Texture2D = preload(FOLDER + "Mushrooms.png")
const BUSH_LEAVES: Texture2D = preload(FOLDER + "Leaves_TwistedTree.png")
const FLOWER_BUSH_LEAVES: Texture2D = preload(FOLDER + "Leaves_NormalTree.png")
## Small plants are not drawn beyond this many metres.
const SMALL_SIGHT: float = 55.0

## Where each fallen log lies: its middle, and the direction along it times half its length.
var logs: Array[Transform3D] = []

var _terrain: MapLand
var _map: GameMap
var _random := RandomNumberGenerator.new()
var _trees: Array[Vector3] = [] # x, z and size.
var _rocks: Array[Vector3] = []
var _bushes: Array[Vector2] = []
var _bush_sizes: Array[float] = []
var _small: Array[MultiMeshInstance3D] = []
var _places: Dictionary[StringName, Array] = {} # Plant name to an array of [transform, color].


func build(map: GameMap, trees: Array[Vector3], rocks: Array[Vector3]) -> void:
	_terrain = map.terrain
	_map = map
	_trees = trees
	_rocks = rocks
	add_to_group(&"foliage")
	# Each kind has its own seed, so changing one never moves the others.
	_random.seed = map.map_seed + 40
	_lay_logs()
	_random.seed = map.map_seed + 41
	_grow_bushes()
	_random.seed = map.map_seed + 42
	_grow_ferns()
	_random.seed = map.map_seed + 43
	_grow_wildflowers()
	_random.seed = map.map_seed + 44
	_grow_mushrooms()
	_plant_all()


## Where the bushes stand, as x, z and size, for the shade under them.
func spots() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for index in _bushes.size():
		found.append(Vector3(_bushes[index].x, _bushes[index].y, _bush_sizes[index]))
	return found


## Shows a share of the small plants, from 0 to 1. Used by the graphics quality setting.
func set_grass_amount(share: float) -> void:
	for patch in _small:
		patch.multimesh.visible_instance_count = int(patch.multimesh.instance_count * share)


func _lay_logs() -> void:
	var look := PaintKit.material(PaintKit.PAINT, {&"rim_amount": 0.3, &"snow_catch": 0.15, &"surface_kind": PaintKit.Surface.BARK})
	for attempt in 3000:
		if logs.size() >= _map.log_count:
			break
		var tree := _pick(_trees)
		var middle := _around(Vector2(tree.x, tree.y), 2.5, 7.0)
		var half := _random.randf_range(1.5, 2.8)
		var angle := _random.randf() * TAU
		var way := Vector2(cos(angle), sin(angle))
		var thick := _random.randf_range(0.24, 0.38)
		if not _log_fits(middle, way, half):
			continue
		var start := _terrain.ground(middle - way * half)
		var end := _terrain.ground(middle + way * half)
		# Rest on the highest ground along the way, slightly sunk in.
		var lift := 0.0
		for step in 5:
			var share := step / 4.0
			lift = maxf(lift, _terrain.ground(middle + way * half * (share * 2.0 - 1.0)).y - lerpf(start.y, end.y, share))
		if lift > 0.14:
			continue
		var along := (end - start).normalized()
		var side := along.cross(Vector3.UP).normalized()
		var place := Transform3D(Basis(side, along, side.cross(along)), (start + end) * 0.5 + Vector3.UP * (lift + thick * 0.5))
		var body := StaticBody3D.new()
		body.name = "Log%d" % logs.size()
		body.transform = place
		PaintKit.add_mesh(body, _log_mesh(half, thick, place.basis), look)
		var shape := CylinderShape3D.new()
		shape.radius = thick * 0.95
		shape.height = half * 2.0
		PaintKit.add_shape(body, shape)
		add_child(body)
		logs.append(Transform3D(Basis(side, along * half, side.cross(along) * thick), place.origin))


func _log_fits(middle: Vector2, way: Vector2, half: float) -> bool:
	for step in 5:
		var spot := middle + way * half * (step / 2.0 - 1.0)
		if not _free(spot, 0.86, 4.5, MapLand.Growth.LOG):
			return false
		for tree in _trees:
			if spot.distance_to(Vector2(tree.x, tree.y)) < 1.6:
				return false
		for rock in _rocks:
			if spot.distance_to(Vector2(rock.x, rock.y)) < rock.z + 1.4:
				return false
		for other in logs:
			if spot.distance_to(Vector2(other.origin.x, other.origin.z)) < 9.0:
				return false
	return true


## A tapering trunk along Y with ridged bark, mossy where it faces the sky, broken stubs and pale, ragged ends.
func _log_mesh(half: float, thick: float, turned: Basis) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_limb(tool, Vector3.ZERO, Basis(), half, thick, 18, 14, turned)
	for stub in _random.randi_range(2, 3):
		# Stubs point sideways or up, never into the ground.
		var outward := (turned.inverse() * Vector3.UP + Vector3(_random.randf_range(-1.1, 1.1), 0.0, 0.0)).normalized()
		var tilt := (outward + Vector3.UP * _random.randf_range(0.4, 0.8)).normalized()
		var side := tilt.cross(Vector3.FORWARD if absf(tilt.z) < 0.8 else Vector3.RIGHT).normalized()
		var length := _random.randf_range(0.16, 0.38)
		var from := Vector3.UP * _random.randf_range(-0.7, 0.7) * half + tilt * (thick * 0.7 + length * 0.6)
		_add_limb(tool, from, Basis(side, tilt, side.cross(tilt)), length, thick * 0.26, 8, 3, turned)
	tool.generate_normals()
	return tool.commit()


func _add_limb(tool: SurfaceTool, middle: Vector3, lie: Basis, half: float, thick: float, sides: int, rings: int, turned: Basis) -> void:
	var ridges := PackedFloat32Array()
	for side in sides:
		ridges.append(_random.randf_range(0.9, 1.06))
	var bend := _random.randf_range(-0.12, 0.12) * thick * 2.0
	var ragged := PackedFloat32Array()
	for side in sides * 2:
		ragged.append(_random.randf_range(-0.22, 0.1) * thick)
	var offset := _random.randf() * 500.0
	var bark := _map.colors.trunk_color.lightened(0.2)
	var points: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for ring in rings + 1:
		var share := ring / float(rings)
		var row := PackedVector3Array()
		var tones := PackedColorArray()
		for side in sides:
			var angle := side * TAU / sides
			var round := Vector3(cos(angle), 0.0, sin(angle))
			var y := (share * 2.0 - 1.0) * half
			if ring == 0:
				y -= ragged[side]
			elif ring == rings:
				y += ragged[sides + side]
			var lump := _terrain.detail_noise(y * 22.0 + offset, angle * 6.0) * 0.16
			var point := round * thick * lerpf(1.08, 0.84, share) * (ridges[side] + lump) + Vector3.UP * y
			point.x += bend * sin(share * PI)
			row.append(middle + lie * point)
			var skyward := (turned * (lie * round)).y
			var moss := smoothstep(0.35, 0.75, skyward + _terrain.detail_noise(y * 16.0 + offset, angle * 9.0 + 70.0) * 1.3)
			var tone := bark.darkened(clampf((1.03 - ridges[side]) * 2.6, 0.0, 0.5))
			tones.append(tone.lerp(_map.colors.moss_color, moss * 0.9).srgb_to_linear())
		points.append(row)
		colors.append(tones)
	tool.set_smooth_group(0)
	for ring in rings:
		for side in sides:
			var next := (side + 1) % sides
			for corner: Vector2i in [Vector2i(ring, side), Vector2i(ring + 1, next), Vector2i(ring + 1, side), Vector2i(ring, side), Vector2i(ring, next), Vector2i(ring + 1, next)]:
				tool.set_color(colors[corner.x][corner.y])
				tool.add_vertex(points[corner.x][corner.y])
	# The broken ends: pale wood around a dark, hollow heart.
	tool.set_smooth_group(1)
	var wood := bark.lerp(Color("d0a878"), 0.6).srgb_to_linear()
	var heart := bark.darkened(0.6).srgb_to_linear()
	for end in 2:
		var row := points[0 if end == 0 else rings]
		var center := middle + lie * Vector3(0.0, half * (-0.9 if end == 0 else 0.9), 0.0)
		for side in sides:
			var a := row[side]
			var b := row[(side + 1) % sides]
			var a_in := center.lerp(a, 0.55)
			var b_in := center.lerp(b, 0.55)
			var corners: Array[Vector3] = [a, b_in, b, a, a_in, b_in, a_in, center, b_in]
			if end == 0:
				corners = [a, b, b_in, a, b_in, a_in, a_in, b_in, center]
			for index in 9:
				tool.set_color(heart if index >= 6 else wood)
				tool.add_vertex(corners[index])


func _grow_bushes() -> void:
	for attempt in _map.bush_count * 12:
		if _bushes.size() >= _map.bush_count:
			break
		var chance := _random.randf()
		var spot: Vector2
		if chance < 0.4:
			var tree := _pick(_trees)
			spot = _around(Vector2(tree.x, tree.y), 1.3, 3.8)
		elif chance < 0.6:
			var rock := _pick(_rocks)
			spot = _around(Vector2(rock.x, rock.y), rock.z + 0.3, rock.z + 1.4)
		else:
			# Along the foot of the walls, where they soften the seam with the rock.
			spot = _anywhere()
			if _terrain.edge_distance(spot.x, spot.y) < 0.8:
				continue
		var flowering := _random.randf() < 0.3
		var color := _map.colors.bush_colors[_random.randi() % _map.colors.bush_colors.size()]
		var size := _random.randf_range(0.65, 1.15)
		for buddy in _random.randi_range(1, 3):
			if _bush_fits(spot):
				_bushes.append(spot)
				_bush_sizes.append(size)
				var tint := color.lightened(_random.randf() * 0.12).srgb_to_linear()
				_put(&"Bush_Common_Flowers" if flowering else &"Bush_Common", spot, size, tint, 0.06)
			spot = _around(spot, 0.8, 1.5)
			size *= _random.randf_range(0.6, 0.85)


func _bush_fits(spot: Vector2) -> bool:
	if not _free(spot, 0.95, 3.6, MapLand.Growth.BUSH):
		return false
	for place in logs:
		if _from_log(spot, place) < 1.0:
			return false
	for other in _bushes:
		if spot.distance_to(other) < 0.75:
			return false
	return true


func _grow_ferns() -> void:
	for index in _map.fern_count:
		var chance := _random.randf()
		var spot: Vector2
		if chance < 0.35:
			var tree := _pick(_trees)
			spot = _around(Vector2(tree.x, tree.y), 0.7, 3.2)
		elif chance < 0.43 and not logs.is_empty():
			spot = _beside_log(_random.randf_range(0.3, 0.9))
		elif chance < 0.75:
			spot = _by_water(3.1, 6.0)
		else:
			spot = _around(_pick_bush(), 0.6, 1.6)
		if not _free(spot, 0.95, 3.0):
			continue
		var shade := Color.WHITE.darkened(_random.randf() * 0.25)
		_put(&"Fern_1", spot, _random.randf_range(0.42, 0.78), shade, 0.0)
	# Broad leaves fill the gaps between bushes and along the banks.
	var kinds: Array[StringName] = [&"Plant_1", &"Plant_7", &"Plant_7_Big", &"Plant_1_Big", &"Plant_1"]
	var sizes: Dictionary[StringName, float] = {&"Plant_1": 0.42, &"Plant_7": 0.7, &"Plant_7_Big": 0.7, &"Plant_1_Big": 0.2}
	for index in _map.fern_count:
		var spot := _by_water(2.9, 5.5) if _random.randf() < 0.35 else _around(_pick_bush(), 0.5, 1.9)
		if _free(spot, 0.95, 2.8):
			var kind := kinds[_random.randi() % kinds.size()]
			_put(kind, spot, sizes[kind] * _random.randf_range(0.7, 1.25), Color.WHITE.darkened(_random.randf() * 0.2), 0.0)


## Flowers grow in drifts of one kind, with clover between them.
func _grow_wildflowers() -> void:
	var kinds: Array[StringName] = [&"Flower_3_Group", &"Flower_4_Single", &"Flower_3_Single", &"Flower_4_Group"]
	var planted := 0
	for drift in _map.wildflower_count:
		if planted >= _map.wildflower_count:
			break
		var middle := _anywhere()
		if not _free(middle, 0.88, 3.4):
			continue
		var kind := kinds[_random.randi() % kinds.size()]
		for flower in _random.randi_range(6, 14):
			var spot := middle + Vector2(_random.randfn(), _random.randfn()) * 1.5
			if _free(spot, 0.92, 3.0):
				_put(kind, spot, _random.randf_range(0.24, 0.38), Color.WHITE.darkened(_random.randf() * 0.12), 0.0)
				planted += 1
		for clover in 5:
			var spot := middle + Vector2(_random.randfn(), _random.randfn()) * 2.0
			if _free(spot, 0.92, 3.0):
				_put(&"Clover_1" if _random.randf() < 0.5 else &"Clover_2", spot, _random.randf_range(0.2, 0.32), Color.WHITE, 0.0)


func _grow_mushrooms() -> void:
	for index in _map.mushroom_count:
		var tone := Color.WHITE.darkened(_random.randf() * 0.2)
		if _random.randf() < 0.45 and not logs.is_empty():
			_put(&"Mushroom_Common", _beside_log(_random.randf_range(0.05, 0.4)), _random.randf_range(0.35, 0.8), tone, 0.0)
		else:
			var tree := _pick(_trees)
			_put(&"Mushroom_Common", _around(Vector2(tree.x, tree.y), 0.35 * tree.z + 0.1, 0.35 * tree.z + 0.8), _random.randf_range(0.35, 0.8), tone, 0.0)
	# Shelf mushrooms climb the shady side of some trunks, and the flanks of the logs.
	for tree in _trees:
		if _random.randf() > 0.35:
			continue
		var base := _terrain.ground(Vector2(tree.x, tree.y))
		var turn := _random.randf() * TAU
		for shelf in _random.randi_range(2, 4):
			var up := (0.45 + shelf * 0.38) * tree.z
			var facing := turn + _random.randf_range(-0.5, 0.5)
			var trunk := lerpf(0.32, 0.13, up / (3.6 * tree.z)) * tree.z
			var outward := Vector3(sin(facing), 0.0, cos(facing))
			_shelf(base + Vector3.UP * up + outward * trunk * 0.9, facing, _random.randf_range(0.24, 0.36))
	for place in logs:
		for shelf in 2:
			var flip := 1.0 if _random.randf() < 0.5 else -1.0
			var outward := (place.basis.x * flip)
			var thick := place.basis.z.length()
			var at := place.origin + place.basis.y * _random.randf_range(-0.75, 0.75) + outward * thick * 0.85 + Vector3.UP * thick * 0.15
			_shelf(at, atan2(outward.x, outward.z), _random.randf_range(0.22, 0.34))


func _shelf(at: Vector3, facing: float, size: float) -> void:
	var turn := Basis(Vector3.UP, facing).scaled(Vector3.ONE * size)
	_places.get_or_add(&"Mushroom_Laetiporus", []).append([Transform3D(turn, at), Color.WHITE])


func _put(plant: StringName, spot: Vector2, size: float, color: Color, sink: float) -> void:
	var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size)
	var tilt := Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(_terrain.slope(spot), 0.6).normalized()))
	_places.get_or_add(plant, []).append([Transform3D(tilt * turn, _terrain.ground(spot) - Vector3.UP * sink), color])


## Draws every plant of one kind in a patch of land together, which is far quicker than one by one.
func _plant_all() -> void:
	if _map.graphic_plants:
		_plant_graphic()
	for plant: StringName in _places:
		var big := plant.begins_with("Bush") or plant == &"Fern_1"
		var mesh := _painted(plant, big)
		var patches: Dictionary[Vector2i, Array] = {}
		for place: Array in _places[plant]:
			var at: Vector3 = place[0].origin
			patches.get_or_add(Vector2i(floori(at.x / PATCH), floori(at.z / PATCH)), []).append(place)
		for cell: Vector2i in patches:
			var places := patches[cell]
			var middle := Vector3((cell.x + 0.5) * PATCH, 0.0, (cell.y + 0.5) * PATCH)
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.use_custom_data = true # Not colors: the models already use those for their own shading.
			multimesh.mesh = mesh
			multimesh.instance_count = places.size()
			for index in places.size():
				var place: Transform3D = places[index][0]
				multimesh.set_instance_transform(index, Transform3D(place.basis, place.origin - middle))
				multimesh.set_instance_custom_data(index, places[index][1])
			var patch := MultiMeshInstance3D.new()
			patch.name = "%s_%d_%d" % [plant, cell.x, cell.y]
			patch.position = middle
			patch.multimesh = multimesh
			patch.extra_cull_margin = 0.6
			patch.layers = WaterMirror.UNREFLECTED
			if not big:
				patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				patch.visibility_range_end = SMALL_SIGHT + PATCH
				_small.append(patch)
			add_child(patch)


## Swaps the pack's bushes, ferns and flowers for shapes in the graphic style, at the same places. Mushrooms stay.
func _plant_graphic() -> void:
	var swaps: Dictionary[StringName, Array] = { # The plant, and how its size compares to the pack's.
		&"Bush_Common": [GraphicPlants.Plant.BUSH, 1.25], &"Bush_Common_Flowers": [GraphicPlants.Plant.FLOWER_BUSH, 1.25],
		&"Fern_1": [GraphicPlants.Plant.FERN, 1.35], &"Plant_1": [GraphicPlants.Plant.BROAD, 1.5], &"Plant_1_Big": [GraphicPlants.Plant.BROAD, 3.6],
		&"Plant_7": [GraphicPlants.Plant.BROAD, 0.9], &"Plant_7_Big": [GraphicPlants.Plant.BROAD, 1.15],
		&"Flower_3_Group": [GraphicPlants.Plant.DAISY, 3.2], &"Flower_3_Single": [GraphicPlants.Plant.DAISY, 2.8],
		&"Flower_4_Group": [GraphicPlants.Plant.BELLS, 3.0], &"Flower_4_Single": [GraphicPlants.Plant.BELLS, 2.8]}
	var groups: Dictionary[Array, Array] = {} # Plant, which shape, color, blossom and patch of land, to where they stand.
	for model in swaps:
		if not _places.has(model):
			continue
		var plant: GraphicPlants.Plant = swaps[model][0]
		for place: Array in _places[model]:
			var stand: Transform3D = place[0]
			var luck := absi(hash(Vector2i(roundi(stand.origin.x * 20.0), roundi(stand.origin.z * 20.0))))
			# Flowers of one drift share a color: it changes over about ten metres.
			var drift := absi(hash(Vector3i(floori(stand.origin.x / 11.0), floori(stand.origin.z / 11.0), plant)))
			var blossom := _map.colors.flower_colors[drift % _map.colors.flower_colors.size()]
			var leaf := Color.WHITE
			if plant <= GraphicPlants.Plant.FLOWER_BUSH:
				leaf = _nearest_bush_color(place[1])
			stand.basis = stand.basis.scaled_local(Vector3.ONE * float(swaps[model][1]))
			var cell := Vector2i(floori(stand.origin.x / PATCH), floori(stand.origin.z / PATCH))
			groups.get_or_add([plant, luck % 3, leaf, blossom if plant in [GraphicPlants.Plant.FLOWER_BUSH, GraphicPlants.Plant.DAISY, GraphicPlants.Plant.BELLS] else Color.WHITE, cell], []).append(stand)
		_places.erase(model)
	var shapes: Dictionary[Vector2i, ArrayMesh] = {}
	var looks: Dictionary[Array, ShaderMaterial] = {}
	for group in groups:
		var plant: GraphicPlants.Plant = group[0]
		var kind := Vector2i(plant, group[1])
		if not shapes.has(kind):
			shapes[kind] = GraphicPlants.shape(plant, _map.map_seed + kind.y)
		var dress := [plant, group[2], group[3]]
		if not looks.has(dress):
			looks[dress] = GraphicPlants.look(plant, group[2], group[3])
		var middle := Vector3((group[4].x + 0.5) * PATCH, 0.0, (group[4].y + 0.5) * PATCH)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = shapes[kind]
		multimesh.instance_count = groups[group].size()
		for index in groups[group].size():
			var stand: Transform3D = groups[group][index]
			multimesh.set_instance_transform(index, Transform3D(stand.basis, stand.origin - middle))
		var patch := MultiMeshInstance3D.new()
		patch.position = middle
		patch.multimesh = multimesh
		patch.material_override = looks[dress]
		patch.extra_cull_margin = 0.6
		patch.layers = WaterMirror.UNREFLECTED
		if plant > GraphicPlants.Plant.FERN:
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.visibility_range_end = SMALL_SIGHT + PATCH
			_small.append(patch)
		add_child(patch)


## Bushes vary a little in color. To draw many at once, each takes the nearest of the map's own.
func _nearest_bush_color(tint: Color) -> Color:
	var best := _map.colors.bush_colors[0]
	var least := INF
	for color in _map.colors.bush_colors:
		var plain := color.srgb_to_linear()
		var apart := Vector3(plain.r - tint.r, plain.g - tint.g, plain.b - tint.b).length()
		if apart < least:
			least = apart
			best = color
	return best


## The model from the pack, wearing our own painted materials.
func _painted(plant: StringName, big: bool) -> Mesh:
	var scene: Node = (load(FOLDER + plant + ".gltf") as PackedScene).instantiate()
	var found: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := found.mesh.duplicate() as ArrayMesh
	scene.free()
	var box := mesh.get_aabb()
	for surface in mesh.get_surface_count():
		var part := mesh.surface_get_material(surface).resource_name
		if part == "Mushrooms":
			mesh.surface_set_material(surface, PaintKit.material(PaintKit.PAINT, {&"picture": MUSHROOMS, &"rim_amount": 0.4, &"stroke_scale": 0.9}))
			continue
		var settings: Dictionary[StringName, Variant] = {
			&"plant_height": box.end.y, &"plant_reach": maxf(box.size.x, box.size.z) * 0.35,
			&"translucency": 0.35, &"rim_amount": 0.0, &"rolling_wind": _map.rolling_wind, &"vanish_at": 0.0 if big else SMALL_SIGHT}
		match part:
			"Leaves":
				settings.merge({&"picture": LEAVES, &"base_color": _map.colors.fern_color, &"recolor": 0.5 if plant == &"Fern_1" else 0.0})
			"Flowers":
				settings.merge({&"picture": PETALS, &"translucency": 0.5})
			_: # The leaves of a bush are plain white shapes, colored per bush.
				settings.merge({&"picture": BUSH_LEAVES if part == "Leaves_TwistedTree" else FLOWER_BUSH_LEAVES})
		if plant.begins_with("Bush"):
			settings.merge({&"give": 0.35, &"roundness": 1.0}, true)
			if part == "Flowers":
				settings[&"roundness"] = 0.6
		elif plant == &"Fern_1":
			settings[&"give"] = 0.5
		mesh.surface_set_material(surface, PaintKit.material(PaintKit.UNDERGROWTH, settings))
	return mesh


## One of the trees or rocks, or an open spot if the map has none.
func _pick(from: Array[Vector3]) -> Vector3:
	if from.is_empty():
		var spot := _anywhere()
		return Vector3(spot.x, spot.y, 1.0)
	return from[_random.randi() % from.size()]


func _pick_bush() -> Vector2:
	return _anywhere() if _bushes.is_empty() else _bushes[_random.randi() % _bushes.size()]


func _around(spot: Vector2, nearest: float, farthest: float) -> Vector2:
	return spot + Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(nearest, farthest)


func _anywhere() -> Vector2:
	var area := _terrain.plant_area
	return Vector2(_random.randf_range(area.position.x, area.end.x), _random.randf_range(area.position.y, area.end.y))


## Along the banks, or anywhere if the map has no river.
func _by_water(nearest: float, farthest: float) -> Vector2:
	var river := _terrain.river
	if river == null:
		return _anywhere()
	var z := _random.randf_range(river.banks_end, river.pool.y if river.pool_radius > 0.0 else river.starts)
	var side := 1.0 if _random.randf() < 0.5 else -1.0
	return Vector2(river.center(z) + side * _random.randf_range(nearest, farthest), z)


## A spot next to a log, this far from its bark.
func _beside_log(gap: float) -> Vector2:
	var place := logs[_random.randi() % logs.size()]
	var side := (1.0 if _random.randf() < 0.5 else -1.0) * (place.basis.z.length() + gap)
	var at := place.origin + place.basis.y * _random.randf_range(-1.0, 1.0) + place.basis.x * side
	return Vector2(at.x, at.z)


func _from_log(spot: Vector2, place: Transform3D) -> float:
	var half := Vector2(place.basis.y.x, place.basis.y.z)
	var middle := Vector2(place.origin.x, place.origin.z)
	return spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, middle - half, middle + half))


## Whether plants may grow here: on gentle land, out of the water and away from cleared places.
func _free(spot: Vector2, edge: float, from_water: float, kind: MapLand.Growth = MapLand.Growth.PLANT) -> bool:
	return (_terrain.fits(spot, edge, 2.0, from_water)
			and _terrain.is_clear(spot, kind)
			and _terrain.slope(spot).y > 0.8)
