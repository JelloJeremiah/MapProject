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
## With `thickets`, plants shrink away one by one instead: metres where that begins and ends, the share left there,
## and metres where the last are gone (0 is never). `standing` in graphic_leaves.gdshaderinc does the same sum.
const THIN_BUSHES := Vector4(45.0, 130.0, 0.5, 0.0)
const THIN_SMALL := Vector4(18.0, 48.0, 0.3, 95.0)
## Bushes in a thicket, on average.
const TOGETHER: float = 8.0

## Why a thicket grows where it does.
enum Why { GROVE, ROCK, CLIFF, DAMP, NEGLECT }


## Bushes that grew together, with everything that lives in their shade and at their edge.
class Thicket:
	var heart: Vector2
	var along: Vector2 ## Which way it stretches.
	var reach: Vector2 ## Half its length and half its width.
	var why: Why

	## 1 at its ragged edge, less inside.
	func share(spot: Vector2) -> float:
		var way := spot - heart
		return Vector2(way.dot(along) / reach.x, way.dot(along.orthogonal()) / reach.y).length()


## A patch of plants that thins out with distance. The plants are sorted by when they go.
class Thinned:
	var node: MultiMeshInstance3D
	var corner: Vector2
	var order: PackedFloat32Array
	var how: Vector4
	var small: bool

## Where each fallen log lies: its middle, and the direction along it times half its length.
var logs: Array[Transform3D] = []
var thickets: Array[Thicket] = []

var _terrain: MapLand
var _map: GameMap
var _random := RandomNumberGenerator.new()
var _trees: Array[Vector3] = [] # x, z and size.
var _rocks: Array[Vector3] = []
var _bushes: Array[Vector2] = []
var _bush_sizes: Array[float] = []
var _small: Array[MultiMeshInstance3D] = []
var _places: Dictionary[StringName, Array] = {} # Plant name to an array of [transform, color, number of its drift].
var _thinned: Array[Thinned] = []
var _share: float = 1.0
var _eye := Vector2.INF
# How many already grew in thickets and meadows.
var _ferns: int = 0
var _leaves: int = 0
var _flowers: int = 0


func build(map: GameMap, trees: Array[Vector3], rocks: Array[Vector3]) -> void:
	_terrain = map.terrain
	_map = map
	_trees = trees
	_rocks = rocks
	add_to_group(&"foliage")
	# Each kind has its own seed, so changing one never moves the others.
	_random.seed = map.map_seed + 40
	_lay_logs()
	if map.thickets > 0.0:
		_random.seed = map.map_seed + 45
		_grow_thickets()
		_random.seed = map.map_seed + 46
		_grow_meadow_flowers()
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
	_share = share
	_eye = Vector2.INF


## Leaves out the plants the shader has already shrunk to nothing.
func _process(_delta: float) -> void:
	if _thinned.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	if eye.distance_to(_eye) < 1.5:
		return
	_eye = eye
	for patch in _thinned:
		var away := maxf(eye.distance_to(eye.clamp(patch.corner, patch.corner + Vector2.ONE * PATCH)) - 1.5, 0.0)
		var left := _standing(patch.how, away) * 1.08
		if patch.small:
			left = minf(left, _share)
		var shown := patch.order.bsearch(left)
		patch.node.visible = shown > 0
		if shown > 0 and patch.node.multimesh.visible_instance_count != shown:
			patch.node.multimesh.visible_instance_count = shown


## The share of plants still standing this far away. The same sum as `standing` in graphic_leaves.gdshaderinc.
static func _standing(how: Vector4, away: float) -> float:
	var left := lerpf(1.0, how.z, smoothstep(how.x, how.y, away))
	return left if how.w <= 0.0 else left * (1.0 - smoothstep(how.w * 0.7, how.w, away))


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


## Plants keep each other company: thickets with a dense heart, ferns and broad leaves in their shade, flowers
## on their sunny side, and open meadow in between. Each stands where it has a reason to.
func _grow_thickets() -> void:
	var wanted := roundi(_map.bush_count * _map.thickets)
	var number := maxi(roundi(wanted / TOGETHER), 1)
	var area := _terrain.plant_area
	var apart := clampf(sqrt(area.get_area() / number) * 0.45, 7.0, 18.0)
	for attempt in number * 30:
		if _bushes.size() >= wanted:
			break
		var why := _any_reason()
		var heart := _heart_for(why)
		if heart == Vector2.INF or not _bush_fits(heart) or _terrain.bareness(heart) > 0.15:
			continue
		if thickets.any(func(other: Thicket) -> bool: return other.heart.distance_to(heart) < apart):
			continue
		if why == Why.NEGLECT and _is_tended(heart):
			continue
		_grow_thicket(heart, why, mini(_random.randi_range(5, 12), wanted - _bushes.size()), number)


func _any_reason() -> Why:
	var chance := _random.randf()
	if chance < 0.2 and not _map.hedges.is_empty():
		return Why.NEGLECT
	if chance < 0.38 and (_terrain.river != null or _terrain.lake != null or not _terrain.streams.is_empty()):
		return Why.DAMP
	if chance < 0.7 and not _trees.is_empty():
		return Why.GROVE
	return Why.ROCK if _random.randf() < 0.45 and not _rocks.is_empty() else Why.CLIFF


## A place to begin, or INF if this try found none.
func _heart_for(why: Why) -> Vector2:
	match why:
		Why.NEGLECT:
			var line := _map.hedges[_random.randi() % _map.hedges.size()]
			var piece := _random.randi() % maxi(line.size() - 1, 1)
			var end := line[mini(piece + 1, line.size() - 1)]
			var side := (end - line[piece]).normalized().orthogonal() * (1.0 if _random.randf() < 0.5 else -1.0)
			return line[piece].lerp(end, _random.randf()) + side * 1.1
		Why.DAMP:
			return _damp_spot(4.0, 7.0)
		Why.GROVE:
			# At the edge of the trees, where light still reaches, rather than below their crowns.
			var tree := _pick(_trees)
			return _around(Vector2(tree.x, tree.y), 1.6, 4.2)
		Why.ROCK:
			var rock := _pick(_rocks)
			return _around(Vector2(rock.x, rock.y), rock.z + 0.6, rock.z + 1.5)
	# Along the foot of the walls, where bushes soften the seam with the rock.
	for attempt in 8:
		var spot := _anywhere()
		var edge := _terrain.edge_distance(spot.x, spot.y)
		if edge > 0.78 and edge < 0.95:
			return spot
	return Vector2.INF


## Whether somebody lives near enough to keep a place tidy.
func _is_tended(spot: Vector2) -> bool:
	if _map.buildings == null:
		return false
	for building in _map.buildings.all:
		if Vector2(building.global_position.x, building.global_position.z).distance_to(spot) < building.size.length() * 0.5 + 2.5:
			return true
	return false


func _grow_thicket(heart: Vector2, why: Why, wanted: int, number: int) -> void:
	var thicket := Thicket.new()
	thicket.heart = heart
	thicket.why = why
	# It stretches along what it leans on: the bank, the wall, the edge of the wood, or else along the slope.
	var slope := _terrain.slope(heart)
	var down := Vector2(slope.x, slope.z)
	thicket.along = Vector2.from_angle(_random.randf() * TAU)
	if why == Why.NEGLECT:
		thicket.along = _nearest_hedge_way(heart)
	elif why == Why.GROVE:
		var tree := _nearest_of(_trees, heart)
		thicket.along = (heart - Vector2(tree.x, tree.y)).normalized().orthogonal()
	elif down.length() > 0.06:
		thicket.along = down.normalized().orthogonal()
	var half := sqrt(float(wanted)) * 0.78
	# Dry land feeds only small bushes, and each keeps its distance to the next.
	var thirst := 0.62 if _map.sandy_ground else 1.0
	half /= thirst
	thicket.reach = Vector2(half * 1.5, half * 0.8) if why != Why.NEGLECT else Vector2(half * 2.0, 0.8)
	var thorny: bool = _random.randf() < [0.12, 0.35, 0.3, 0.1, 0.85][why]
	var flowering := _random.randf() < 0.35
	var color := _map.colors.bush_colors[_random.randi() % _map.colors.bush_colors.size()]
	var before := _bushes.size()
	for index in wanted * 3:
		if _bushes.size() - before >= wanted:
			break
		# From the heart outward, the tallest first.
		var out := sqrt((index + 0.3) / (wanted * 1.6))
		var turn := index * 2.39996 + _random.randf_range(-0.5, 0.5)
		var spot := heart + (thicket.along * cos(turn) * thicket.reach.x + thicket.along.orthogonal() * sin(turn) * thicket.reach.y) * out
		var size := lerpf(1.65, 0.6, clampf(out, 0.0, 1.0)) * _random.randf_range(0.78, 1.18) * thirst
		if not _bush_fits(spot, 0.72 * size / (thirst * thirst)) or _terrain.bareness(spot) > 0.3 or _map.sandy_ground and _terrain.clay_at(spot.x, spot.y) > 0.4:
			continue
		_bushes.append(spot)
		_bush_sizes.append(size)
		var kind := &"Bush_Common"
		if thorny and _map.graphic_plants and _random.randf() < 0.8:
			kind = &"Bramble"
		elif flowering and _random.randf() < 0.7:
			kind = &"Bush_Common_Flowers"
		# One color leads, with others between: a whole heap of autumn leaves looks like hay.
		var own := color if _random.randf() < (0.65 if color.h > 0.17 and color.h < 0.5 else 0.3) else _map.colors.bush_colors[_random.randi() % _map.colors.bush_colors.size()]
		_put(kind, spot, size, own.lightened(_random.randf() * 0.08).srgb_to_linear(), 0.06)
	if _bushes.size() - before < 2:
		return # Nothing worth calling a thicket. What little grew stands alone.
	thickets.append(thicket)
	_grow_edge(thicket, number, before)


## What lives around a thicket: ferns on its shaded side, broad leaves everywhere, flowers of one kind in its sun.
func _grow_edge(thicket: Thicket, number: int, first: int) -> void:
	var each := _map.fern_count * _map.thickets / number
	var ferns := roundi(each * float([1.4, 0.8, 0.8, 1.7, 0.4][thicket.why]))
	var leaves := roundi(each * float([1.0, 0.7, 0.8, 1.8, 0.7][thicket.why]))
	for index in ferns:
		if _ferns >= _map.fern_count:
			break
		var spot := _at_edge(thicket, -1.0)
		if _fits_edge(spot, first):
			_put(&"Fern_1", spot, _random.randf_range(0.6, 1.05), Color.WHITE.darkened(_random.randf() * 0.25), 0.0)
			_ferns += 1
	for index in leaves:
		if _leaves >= _map.fern_count:
			break
		var spot := _at_edge(thicket, 0.0)
		if _fits_edge(spot, first):
			var big := _random.randf() < 0.35
			_put(&"Plant_7_Big" if big else &"Plant_7", spot, 0.7 * _random.randf_range(0.7, 1.25), Color.WHITE.darkened(_random.randf() * 0.2), 0.0)
			_leaves += 1
	var kind: StringName = [&"Flower_3_Group", &"Flower_4_Group"][_random.randi() % 2]
	for index in roundi(_map.wildflower_count * _map.thickets * 0.3 / number):
		var spot := _at_edge(thicket, 1.0)
		if _fits_edge(spot, first):
			_put(kind, spot, _random.randf_range(0.24, 0.38), Color.WHITE, 0.0, thickets.size())
			_flowers += 1


## A spot just outside a thicket. `sunny` 1 keeps to the side of the sun (+Z), -1 to the shade, 0 is anywhere.
func _at_edge(thicket: Thicket, sunny: float) -> Vector2:
	var way := Vector2.from_angle(_random.randf() * TAU)
	if sunny != 0.0 and way.y * sunny < 0.0 and _random.randf() < 0.85:
		way.y = -way.y
	var from_heart := Vector2(way.dot(thicket.along) / thicket.reach.x, way.dot(thicket.along.orthogonal()) / thicket.reach.y).length()
	return thicket.heart + way * (_random.randf_range(0.65, 1.1) / from_heart + absf(_random.randfn(0.0, 0.55)))


## Not inside a bush of its thicket, whose bushes begin at `first`, and not on a trodden way.
func _fits_edge(spot: Vector2, first: int) -> bool:
	for index in range(first, _bushes.size()):
		if absf(_bushes[index].x - spot.x) < 0.7 and spot.distance_to(_bushes[index]) < 0.5 * _bush_sizes[index]:
			return false
	return _free(spot, 0.95, 2.9) and _terrain.bareness(spot) < 0.4


## Meadow flowers want sun: long drifts of one kind in the open, away from trees and thickets.
func _grow_meadow_flowers() -> void:
	var kinds: Array[StringName] = [&"Flower_3_Group", &"Flower_4_Group", &"Flower_3_Single", &"Flower_4_Single"]
	var wanted := roundi(_map.wildflower_count * _map.thickets)
	var drift := 1000
	for attempt in wanted:
		if _flowers >= wanted:
			break
		var middle := _anywhere()
		if not _free(middle, 0.88, 3.4) or _is_shaded(middle):
			continue
		drift += 1
		var kind := kinds[_random.randi() % kinds.size()]
		var along := Vector2.from_angle(_random.randf() * TAU)
		var reach := Vector2(_random.randf_range(2.2, 4.2), _random.randf_range(0.9, 1.6))
		for flower in _random.randi_range(18, 40):
			var spot := middle + along * _random.randfn() * reach.x + along.orthogonal() * _random.randfn() * reach.y
			if _free(spot, 0.92, 3.0) and _terrain.bareness(spot) < 0.4:
				_put(kind, spot, _random.randf_range(0.24, 0.4), Color.WHITE, 0.0, drift)
				_flowers += 1
		for clover in 8:
			var spot := middle + along * _random.randfn() * reach.x * 1.3 + along.orthogonal() * _random.randfn() * reach.y * 1.5
			if _free(spot, 0.92, 3.0):
				_put(&"Clover_1" if _random.randf() < 0.5 else &"Clover_2", spot, _random.randf_range(0.2, 0.32), Color.WHITE, 0.0)


func _is_shaded(spot: Vector2) -> bool:
	for tree in _trees:
		if spot.distance_to(Vector2(tree.x, tree.y)) < 2.0 + tree.z * 2.0:
			return true
	return thickets.any(func(thicket: Thicket) -> bool: return thicket.heart.distance_to(spot) < thicket.reach.x + 2.0)


func _nearest_of(from: Array[Vector3], spot: Vector2) -> Vector3:
	var best := from[0]
	for one in from:
		if spot.distance_squared_to(Vector2(one.x, one.y)) < spot.distance_squared_to(Vector2(best.x, best.y)):
			best = one
	return best


## Which way the nearest fence or wall runs.
func _nearest_hedge_way(spot: Vector2) -> Vector2:
	var way := Vector2.RIGHT
	var least := INF
	for line in _map.hedges:
		for piece in line.size() - 1:
			var away := spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, line[piece], line[piece + 1]))
			if away < least and line[piece] != line[piece + 1]:
				least = away
				way = (line[piece + 1] - line[piece]).normalized()
	return way


## Near a bank or a shore. INF if several tries found neither.
func _damp_spot(nearest: float, farthest: float) -> Vector2:
	if not _terrain.streams.is_empty() and _random.randf() < 0.45:
		return _by_water(nearest, farthest)
	if _terrain.river != null and (_terrain.lake == null or _random.randf() < 0.5):
		return _by_water(nearest, farthest)
	for attempt in 12:
		var spot := _anywhere()
		var away := _terrain.from_water(spot.x, spot.y)
		if away > nearest and away < farthest + 3.0:
			return spot
	return Vector2.INF


## Those that stand alone.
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


func _bush_fits(spot: Vector2, apart: float = 0.75) -> bool:
	if not _free(spot, 0.95, 3.6, MapLand.Growth.BUSH):
		return false
	for place in logs:
		if _from_log(spot, place) < 1.0:
			return false
	for other in _bushes:
		if spot.distance_to(other) < apart:
			return false
	return true


func _grow_ferns() -> void:
	for index in _map.fern_count - _ferns:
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
	for index in _map.fern_count - _leaves:
		var spot := _by_water(2.9, 5.5) if _random.randf() < 0.35 else _around(_pick_bush(), 0.5, 1.9)
		if _free(spot, 0.95, 2.8):
			var kind := kinds[_random.randi() % kinds.size()]
			_put(kind, spot, sizes[kind] * _random.randf_range(0.7, 1.25), Color.WHITE.darkened(_random.randf() * 0.2), 0.0)


## Flowers grow in drifts of one kind, with clover between them.
func _grow_wildflowers() -> void:
	var kinds: Array[StringName] = [&"Flower_3_Group", &"Flower_4_Single", &"Flower_3_Single", &"Flower_4_Group"]
	var planted := _flowers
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


func _put(plant: StringName, spot: Vector2, size: float, color: Color, sink: float, drift: int = -1) -> void:
	var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size)
	var tilt := Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(_terrain.slope(spot), 0.6).normalized()))
	_places.get_or_add(plant, []).append([Transform3D(tilt * turn, _terrain.ground(spot) - Vector3.UP * sink), color, drift])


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
		&"Bramble": [GraphicPlants.Plant.BRAMBLE, 1.15],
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
			if place[2] >= 0:
				drift = absi(hash(Vector2i(place[2], _map.map_seed)))
			var blossom := _map.colors.flower_colors[drift % _map.colors.flower_colors.size()]
			var leaf := Color.WHITE
			if GraphicPlants.is_bush(plant):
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
			if _map.thickets > 0.0:
				looks[dress].set_shader_parameter(&"thins", THIN_SMALL if _is_small(plant) else THIN_BUSHES)
		var middle := Vector3((group[4].x + 0.5) * PATCH, 0.0, (group[4].y + 0.5) * PATCH)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = shapes[kind]
		multimesh.use_custom_data = _map.thickets > 0.0
		multimesh.instance_count = groups[group].size()
		var order := PackedFloat32Array()
		if multimesh.use_custom_data:
			groups[group].sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return _goes_at(a) < _goes_at(b))
		for index in groups[group].size():
			var stand: Transform3D = groups[group][index]
			multimesh.set_instance_transform(index, Transform3D(stand.basis, stand.origin - middle))
			if multimesh.use_custom_data:
				order.append(_goes_at(stand))
				multimesh.set_instance_custom_data(index, Color(order[index], 0.0, 0.0, 0.0))
		var patch := MultiMeshInstance3D.new()
		patch.position = middle
		patch.multimesh = multimesh
		patch.name = "%s_%d" % [(GraphicPlants.Plant.find_key(plant) as String).capitalize(), get_child_count()]
		patch.material_override = looks[dress]
		patch.extra_cull_margin = 0.6
		patch.layers = WaterMirror.UNREFLECTED
		if _is_small(plant):
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if _map.thickets <= 0.0:
				patch.visibility_range_end = SMALL_SIGHT + PATCH
				_small.append(patch)
		if _map.thickets > 0.0:
			var thinned := Thinned.new()
			thinned.node = patch
			thinned.corner = Vector2(group[4]) * PATCH
			thinned.order = order
			thinned.how = THIN_SMALL if _is_small(plant) else THIN_BUSHES
			thinned.small = _is_small(plant)
			_thinned.append(thinned)
		add_child(patch)


static func _is_small(plant: GraphicPlants.Plant) -> bool:
	return plant > GraphicPlants.Plant.FERN and not GraphicPlants.is_bush(plant)


## When a plant shrinks away as one walks off: the highest numbers go first.
static func _goes_at(stand: Transform3D) -> float:
	return (absi(hash(Vector2i(roundi(stand.origin.x * 50.0), roundi(stand.origin.z * 50.0)))) % 997) / 997.0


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
	if river == null and not _terrain.streams.is_empty():
		var run := _terrain.streams[_random.randi() % _terrain.streams.size()]
		var index := _random.randi_range(0, run.points.size() - 1)
		var out := run.way_at(index).orthogonal() * (1.0 if _random.randf() < 0.5 else -1.0)
		return run.points[index] + out * maxf(run.halves[index] + 0.9, _random.randf_range(nearest, farthest) + run.halves[index] - 2.4)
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
