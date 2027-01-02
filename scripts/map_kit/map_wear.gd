class_name MapWear
extends Node3D
## What standing somewhere for years does to a building and to the ground around it. It looks at the walls that stand on the
## ground, so whatever a map builds is included by itself:
## - soil gathers against every wall, highest in corners that nobody crosses, and none where people go in and out;
## - corners that stick out are worn bare, and down some of them the rain of the whole roof comes;
## - the shaded side and closed corners stay damp and mossy, what lies under a roof stays dry;
## - engines and fires leave oil and soot (`GameMap.add_stain`).
## The picture it bakes is read by shaders/wear.gdshaderinc, for the ground and for the foot of walls.

const FINE: int = 3 ## Dots for each metre.
const REACH: float = 1.6 ## How far from a wall it still matters, in metres. The same number stands in the shader.
const CLOSED: float = 10.0 ## A place with walls this near on three sides, and a roof, is indoors.
const DAMP: int = 1
const TRODDEN: int = 2
const STAINED: int = 3
const PATCH: float = 24.0
const SIGHT: float = 48.0
const AROUND: Array[Vector2i] = [Vector2i(3, 0), Vector2i(2, 2), Vector2i(0, 3), Vector2i(-2, 2), Vector2i(-3, 0), Vector2i(-2, -2), Vector2i(0, -3), Vector2i(2, -2)]

## One box seen from above: its middle, its two directions and half its size.
class Print:
	var middle: Vector2
	var right: Vector2
	var ahead: Vector2
	var half: Vector2

	func _init(place: Transform3D, size: Vector3) -> void:
		middle = Vector2(place.origin.x, place.origin.z)
		right = Vector2(place.basis.x.x, place.basis.x.z)
		ahead = Vector2(place.basis.z.x, place.basis.z.z)
		half = Vector2(size.x * right.length(), size.z * ahead.length()) * 0.5
		right = right.normalized()
		ahead = ahead.normalized()

	## Metres from the nearest side, 0 inside.
	func away(spot: Vector2) -> float:
		var off := spot - middle
		return Vector2(maxf(absf(off.dot(right)) - half.x, 0.0), maxf(absf(off.dot(ahead)) - half.y, 0.0)).length()

	func reach() -> Vector2:
		return Vector2(absf(right.x) * half.x + absf(ahead.x) * half.y, absf(right.y) * half.x + absf(ahead.y) * half.y)

var _map: GameMap
var _land: MapLand
var _random := RandomNumberGenerator.new()
var _wide: int
var _high: int
var _corner: Vector2
var _walls: Array[Print] = []
var _roofs: Array[Print] = []
var _near := PackedByteArray() # 255 at a wall, 0 from REACH on.
var _roofed := PackedByteArray()
var _spots := PackedInt32Array() # Every dot near a wall.
var _closed := PackedByteArray() # For each of those: how much around it is wall or indoors.
var _indoors := PackedByteArray()
var _wear := PackedByteArray() # Four numbers for each dot: near a wall, damp, trodden, stained.
var _picture: ImageTexture # Kept here, because shaders do not keep it alive.


static func clear() -> void:
	RenderingServer.global_shader_parameter_set(&"wear_amount", 0.0)


## Call when everything stands and `measured` has been laid. `rocks` are x, z and size: small stones gather around them.
func build(map: GameMap, rocks: Array[Vector3], measured: MapNearby) -> void:
	_map = map
	_land = map.terrain
	_random.seed = map.map_seed + 900
	_wide = _land.size_x * FINE
	_high = _land.size_z * FINE
	_corner = Vector2(_land.size_x, _land.size_z) * 0.5
	var steps := _find_prints()
	_near.resize(_wide * _high)
	_roofed.resize(_wide * _high)
	for one in _walls:
		_stamp_wall(one)
	for one in _roofs:
		_stamp_roof(one)
	_find_closed()
	_wear.resize(_wide * _high * 4)
	for step in steps:
		_dab(TRODDEN, step.x, step.y, step.z, 1.0)
	for stain in map.stains:
		_dab(STAINED, stain.x, stain.y, stain.z, stain.w)
	_find_damp()
	_bank_up(measured)
	_scatter(rocks)
	_show()


# --- What stands here ---

## Sorts the solid boxes of the map into walls and roofs. Returns the places people step out to, as x, z and reach.
func _find_prints() -> Array[Vector3]:
	var steps: Array[Vector3] = []
	for shape: CollisionShape3D in _map.find_children("*", "CollisionShape3D", true, false):
		var body := shape.get_parent() as StaticBody3D
		if body == null or body.collision_layer & 1 == 0 or body.is_in_group(&"unseen") or not shape.shape is BoxShape3D:
			continue
		var place := shape.global_transform
		var size := (shape.shape as BoxShape3D).size
		var tall := absf(place.basis.x.y) * size.x + absf(place.basis.y.y) * size.y + absf(place.basis.z.y) * size.z
		var spot := Vector2(place.origin.x, place.origin.z)
		if absf(spot.x) > _corner.x - 3.0 or absf(spot.y) > _corner.y - 3.0 or maxf(size.x, size.z) > 60.0:
			continue
		var foot := place.origin.y - tall * 0.5 - _land.height_at(spot.x, spot.y)
		if foot > 1.8:
			if size.x * size.z > 1.5 and foot < 14.0:
				_roofs.append(Print.new(place, size))
		elif foot < 0.6 and foot + tall > 0.9 and maxf(size.x, size.z) > 0.4 and not (minf(size.x, size.z) > 0.35 and maxf(size.x, size.z) < 0.95): # Drums and crates get moved.
			_walls.append(Print.new(place, size))
		elif absf(foot) < 0.3 and tall < 0.2 and minf(size.x, size.z) > 0.7 and maxf(size.x, size.z) < 6.5: # A doorstep.
			steps.append(Vector3(spot.x, spot.y, maxf(size.x, size.z) * 0.5 + 0.9))
	if _map.buildings != null:
		for house in _map.buildings.all:
			for door in house.doors:
				var at := door.global_transform
				var out := Vector2(at.basis.z.x, at.basis.z.z).normalized()
				var middle := Vector2(at.origin.x, at.origin.z) + Vector2(at.basis.x.x, at.basis.x.z) * 0.5
				if (middle + out - Vector2(house.global_position.x, house.global_position.z)).length() < (middle - out - Vector2(house.global_position.x, house.global_position.z)).length():
					out = -out
				middle += out * 0.8
				steps.append(Vector3(middle.x, middle.y, 1.5))
	return steps


func _spot_of(index: int) -> Vector2:
	return (Vector2(index % _wide, index / _wide) + Vector2.ONE * 0.5) / FINE - _corner


func _index_of(spot: Vector2) -> int:
	var dot := Vector2i(((spot + _corner) * FINE).floor()).clamp(Vector2i.ZERO, Vector2i(_wide - 1, _high - 1))
	return dot.y * _wide + dot.x


func _frame(middle: Vector2, reach: Vector2) -> Rect2i:
	var from := Vector2i(((middle - reach + _corner) * FINE).floor()).clamp(Vector2i.ONE * 4, Vector2i(_wide - 5, _high - 5))
	var to := Vector2i(((middle + reach + _corner) * FINE).ceil()).clamp(Vector2i.ONE * 4, Vector2i(_wide - 5, _high - 5))
	return Rect2i(from, to - from)


func _stamp_wall(one: Print) -> void:
	var frame := _frame(one.middle, one.reach() + Vector2.ONE * REACH)
	for y in range(frame.position.y, frame.end.y + 1):
		for x in range(frame.position.x, frame.end.x + 1):
			var index := y * _wide + x
			var near := int(255.0 * (1.0 - one.away(_spot_of(index)) / REACH))
			if near > _near[index]:
				if _near[index] == 0:
					_spots.append(index)
				_near[index] = near


func _stamp_roof(one: Print) -> void:
	var frame := _frame(one.middle, one.reach())
	for y in range(frame.position.y, frame.end.y + 1):
		for x in range(frame.position.x, frame.end.x + 1):
			var index := y * _wide + x
			if _roofed[index] == 0 and one.away(_spot_of(index)) < 0.2:
				_roofed[index] = 1


func _dab(layer: int, x: float, z: float, reach: float, strong: float) -> void:
	var frame := _frame(Vector2(x, z), Vector2.ONE * reach)
	for row in range(frame.position.y, frame.end.y + 1):
		for column in range(frame.position.x, frame.end.x + 1):
			var index := row * _wide + column
			var at := index * 4 + layer
			var here := 1.0 - _spot_of(index).distance_to(Vector2(x, z)) / reach
			_wear[at] = maxi(_wear[at], int(255.0 * clampf(here * 1.5, 0.0, 1.0) * strong))


# --- What that means for each spot ---

## Runs `work(first, last)` over all dots near walls on several threads.
func _share_out(work: Callable) -> void:
	var piece := ceili(_spots.size() / float(LandGrid.THREADS * 3))
	if piece == 0:
		return
	var parts := ceili(_spots.size() / float(piece))
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(
			func(part: int) -> void: work.call(part, part * piece, mini((part + 1) * piece, _spots.size())), parts, LandGrid.THREADS, true))


## Indoors is where a roof is overhead and walls stand on at least three sides. Eaves and porches are not.
func _find_closed() -> void:
	var found: Array[PackedByteArray] = []
	found.resize(LandGrid.THREADS * 3)
	_share_out(func(part: int, first: int, last: int) -> void:
		var spots := _spots
		var near := _near
		var roofed := _roofed
		var wide := _wide
		var most := int(CLOSED * FINE)
		var own := PackedByteArray()
		for number in range(first, last):
			var index := spots[number]
			var sides := 0
			if near[index] > 235:
				sides = 4 # Inside the wall itself.
			elif roofed[index] == 1:
				for way: int in [1, -1, wide, -wide]:
					var at := index
					for step in most:
						at += way
						if at < 0 or at >= near.size() or roofed[at] == 0:
							break
						if near[at] > 235:
							sides += 1
							break
			own.append(1 if sides >= 3 else 0)
		found[part] = own)
	_indoors.resize(_wide * _high)
	var number := 0
	for part in found:
		for one in part:
			_indoors[_spots[number]] = one
			number += 1
	# How much of the circle around a spot is built up: half beside a straight wall, three quarters in a corner that
	# closes around it, a quarter at a corner that sticks out.
	_closed.resize(_spots.size())
	for index in _spots.size():
		var count := 0
		for off in AROUND:
			count += _indoors[_spots[index] + off.y * _wide + off.x]
		_closed[index] = count


## Rain runs off roofs at some of the corners that stick out, and closed corners and shaded sides never dry.
func _find_damp() -> void:
	for number in _spots.size():
		var index := _spots[number]
		if _indoors[index] == 1 and _near[index] <= 235:
			continue
		var spot := _spot_of(index)
		var closed := _closed[number]
		var near := _near[index] / 255.0
		var wet := 0.0
		if closed >= 5:
			wet = 0.45 + (closed - 5) * 0.2
		var shaded := _indoors[index + _wide * 3] # A wall right to the south keeps the sun away.
		wet = maxf(wet, 0.38 * shaded)
		wet *= (0.45 if _roofed[index] == 1 else 1.0) * (0.6 if _map.sandy_ground else 1.0) # A dry land soaks it up.
		if closed <= 2 and closed > 0 and near > 0.62 and near < 0.9:
			if absi(hash(Vector2i((spot / 3.5).floor()))) % 100 < 42: # A downpipe, or the low end of a gutter.
				_dab(DAMP, spot.x, spot.y, 0.9, 0.62 if _map.sandy_ground else 0.9)
			else: # Everyone cuts this corner.
				_dab(TRODDEN, spot.x, spot.y, 0.8, 0.6)
		_wear[index * 4 + DAMP] = maxi(_wear[index * 4 + DAMP], int(255.0 * wet * smoothstep(0.0, 0.6, near)))


## Height of the soil that has gathered here, in metres.
func _bank_at(number: int) -> float:
	var index := _spots[number]
	if _closed[number] == 8 or _indoors[index] == 1 and _near[index] <= 235: # Deep inside, where nobody can see it.
		return -0.06
	var away := (1.0 - _near[index] / 255.0) * REACH
	var closed := clampf((_closed[number] - 4) / 3.0, -1.0, 1.0)
	var spot := _spot_of(index)
	var uneven := _land.detail_noise(spot.x * 9.0, spot.y * 9.0)
	var tall := 0.20 + 0.14 * maxf(closed, 0.0) - 0.08 * maxf(-closed, 0.0) + uneven * 0.09
	var wide := 0.75 + 0.45 * maxf(closed, 0.0) + uneven * 0.25
	tall *= 1.0 - _wear[index * 4 + TRODDEN] / 255.0
	if _land.bareness(spot) > 0.5: # A swept street, or a trodden path.
		tall *= 0.35
	var share := clampf(1.0 - away / maxf(wide, 0.2), 0.0, 1.0)
	return tall * _map.ground_wear * share * share - 0.035 * (1.0 - share)


## Soil against the walls, made of the same ground, so it melts into it.
func _bank_up(measured: MapNearby) -> void:
	var count := _spots.size()
	var high := PackedFloat32Array()
	high.resize(count)
	var rows: Array[Array] = []
	rows.resize(LandGrid.THREADS * 3)
	_share_out(func(part: int, first: int, last: int) -> void:
		var own := PackedFloat32Array()
		var tones := PackedColorArray()
		var mixes := PackedVector4Array()
		var normals := PackedVector3Array()
		for number in range(first, last):
			var bank := _bank_at(number)
			own.append(bank)
			if bank < -0.034:
				tones.append(Color.BLACK)
				mixes.append(Vector4.ZERO)
				normals.append(Vector3.UP)
				continue
			var spot := _spot_of(_spots[number])
			var tone := measured.tone_at(spot)
			var normal := Vector3(tone.a - measured.tone_at(spot + Vector2(1.0, 0.0)).a, 1.0, tone.a - measured.tone_at(spot + Vector2(0.0, 1.0)).a).normalized()
			tone.a = 1.0 - _land.loose_at(spot.x, spot.y)
			var mix := _land.ground_mix(spot.x, spot.y, maxf(normal.y, 0.9))
			var soil := clampf(bank * 9.0, 0.0, 0.85)
			tones.append(tone)
			mixes.append(Vector4(maxf(mix.x, soil), minf(mix.y, 1.0 - soil), 0.0, 0.0))
			normals.append(normal)
		rows[part] = [own, tones, mixes, normals])
	var place_of: Dictionary[int, int] = {}
	var tones := PackedColorArray()
	var mixes := PackedVector4Array()
	var normals := PackedVector3Array()
	high.clear()
	for part in rows:
		if part.is_empty():
			continue
		high.append_array(part[0])
		tones.append_array(part[1])
		mixes.append_array(part[2])
		normals.append_array(part[3])
	for number in count:
		if high[number] > -0.034:
			place_of[_spots[number]] = number
	var patches: Dictionary[Vector2i, PackedInt32Array] = {}
	for index: int in place_of:
		if not (place_of.has(index + 1) and place_of.has(index + _wide) and place_of.has(index + _wide + 1)):
			continue
		if maxf(maxf(high[place_of[index]], high[place_of[index + 1]]), maxf(high[place_of[index + _wide]], high[place_of[index + _wide + 1]])) <= 0.0:
			continue
		var cell := Vector2i((_spot_of(index) / PATCH).floor())
		var list: PackedInt32Array = patches.get(cell, PackedInt32Array())
		list.append(index)
		patches[cell] = list
	for cell in patches:
		_lay_patch(patches[cell], place_of, high, tones, mixes, normals)


func _lay_patch(squares: PackedInt32Array, place_of: Dictionary[int, int], high: PackedFloat32Array, tones: PackedColorArray, mixes: PackedVector4Array, normals: PackedVector3Array) -> void:
	var used: Dictionary[int, int] = {}
	var points := PackedVector3Array()
	var facing := PackedVector3Array()
	var colors := PackedColorArray()
	var soft := PackedVector2Array()
	var hard := PackedVector2Array()
	var indices := PackedInt32Array()
	for square in squares:
		var corners: Array[int] = [square, square + 1, square + _wide, square + _wide + 1]
		for corner in corners:
			if used.has(corner):
				continue
			used[corner] = points.size()
			var number := place_of[corner]
			var spot := _spot_of(corner)
			points.append(Vector3(spot.x, _land.surface_at(spot.x, spot.y) + high[number], spot.y))
			var lean := Vector2.ZERO
			for axis in 2:
				var step := 1 if axis == 0 else _wide
				var before := high[place_of[corner - step]] if place_of.has(corner - step) else high[number]
				var after := high[place_of[corner + step]] if place_of.has(corner + step) else high[number]
				lean[axis] = (before - after) * FINE * 0.5
			facing.append((normals[number] + Vector3(lean.x, 0.0, lean.y)).normalized())
			colors.append(tones[number])
			soft.append(Vector2(mixes[number].x, mixes[number].y))
			hard.append(Vector2.ZERO)
		indices.append_array([used[corners[0]], used[corners[1]], used[corners[2]], used[corners[1]], used[corners[3]], used[corners[2]]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = facing
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = soft
	arrays[Mesh.ARRAY_TEX_UV2] = hard
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var drawn := PaintKit.add_mesh(self, mesh, _map.ground_look)
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.layers = WaterMirror.UNREFLECTED
	drawn.visibility_range_end = 130.0


# --- Small things that gather ---

## Weeds where nobody treads, thickest in damp corners, and stones the rain has washed out from under the eaves or that broke
## off the rocks.
func _scatter(rocks: Array[Vector3]) -> void:
	var stones: Dictionary[Vector3i, Array] = {}
	var weeds: Dictionary[Vector3i, Array] = {}
	for number in _spots.size():
		var index := _spots[number]
		if _indoors[index] == 1 or _wear[index * 4 + TRODDEN] > 90 or _near[index] < 110:
			continue
		var luck := _random.randf()
		var wet := _wear[index * 4 + DAMP] / 255.0
		var spot := _spot_of(index) + Vector2(_random.randf_range(-0.16, 0.16), _random.randf_range(-0.16, 0.16))
		if luck < 0.035 + 0.05 * wet:
			_put(stones, spot, _random.randf_range(0.05, 0.13) * (1.0 + wet * 0.5), 0.25)
		elif luck > 1.0 - (0.012 + 0.10 * wet) * _map.ground_wear and _near[index] > 150 and _roofed[index] == 0 and _land.bareness(spot) < 0.5:
			_put(weeds, spot, _random.randf_range(0.28, 0.6), 0.02)
	for rock in rocks:
		for count in int(5.0 + rock.z * 7.0):
			var out := Vector2.from_angle(_random.randf() * TAU) * (rock.z * 0.85 + _random.randf() ** 2.0 * rock.z * 1.3)
			var spot := Vector2(rock.x, rock.y) + out
			if _land.from_water(spot.x, spot.y) > 0.5 and _land.edge_distance(spot.x, spot.y) < 0.95:
				_put(stones, spot, _random.randf_range(0.08, 0.22) * (0.6 + rock.z * 0.4), 0.25)
	var rough := RockForm.look(_map, true)
	rough.set_shader_parameter(&"base_color", _map.colors.cliff_color.lerp(_map.colors.stone_color, 0.35))
	_draw(stones, func(kind: int) -> Mesh: return RockForm.pebble(kind), rough)
	var green := GraphicPlants.look(GraphicPlants.Plant.BROAD, Color.WHITE, Color.WHITE)
	if _map.sandy_ground: # Dry weeds.
		var tones: Array = ["c2b06a", "93854a", "8f8558", "6f6a48"].map(func(code: String) -> Color: return Color(code))
		green = GraphicTree.leaf_look(tones, Vector4(0.0, 0.3, 0.0, 0.6))
		green.set_shader_parameter(&"give", 0.6)
	_draw(weeds, func(kind: int) -> Mesh: return GraphicPlants.shape(GraphicPlants.Plant.BROAD, _map.map_seed + 40 + kind), green)


func _put(into: Dictionary[Vector3i, Array], spot: Vector2, size: float, sink: float) -> void:
	var cell := Vector3i(floori(spot.x / PATCH), floori(spot.y / PATCH), _random.randi() % 3)
	var turn := Basis.from_euler(Vector3(_random.randf_range(-0.2, 0.2), _random.randf() * TAU, _random.randf_range(-0.2, 0.2)))
	var place := Vector3(spot.x, _land.surface_at(spot.x, spot.y) - size * sink + 0.03, spot.y)
	(into.get_or_add(cell, []) as Array).append(Transform3D(turn.scaled(Vector3.ONE * size), place))


func _draw(places: Dictionary[Vector3i, Array], shape: Callable, look: Material) -> void:
	var shapes: Dictionary[int, Mesh] = {}
	for cell in places:
		if not shapes.has(cell.z):
			shapes[cell.z] = shape.call(cell.z)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = shapes[cell.z]
		many.instance_count = places[cell].size()
		var middle := Vector3((cell.x + 0.5) * PATCH, 0.0, (cell.y + 0.5) * PATCH)
		for index in places[cell].size():
			var place: Transform3D = places[cell][index]
			many.set_instance_transform(index, Transform3D(place.basis, place.origin - middle))
		var patch := MultiMeshInstance3D.new()
		patch.position = middle
		patch.multimesh = many
		patch.material_override = look
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.layers = WaterMirror.UNREFLECTED
		patch.visibility_range_end = SIGHT
		add_child(patch)


# --- For the shaders ---

func _show() -> void:
	for index in _spots: # Rooms are swept.
		_wear[index * 4] = 0 if _indoors[index] == 1 and _near[index] <= 235 else _near[index]
	_picture = ImageTexture.create_from_image(Image.create_from_data(_wide, _high, false, Image.FORMAT_RGBA8, _wear))
	RenderingServer.global_shader_parameter_set(&"wear_map", _picture.get_rid())
	RenderingServer.global_shader_parameter_set(&"wear_amount", _map.ground_wear)
	for used: PackedByteArray in [_near, _roofed, _indoors, _wear, _closed]:
		used.clear()
	_spots.clear()
