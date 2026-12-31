class_name MapNearby
extends RefCounted
## Tells every shader what stands and lies close by: where things touch the ground, what color the ground is and
## where cliffs are. shaders/nearby.gdshaderinc turns that into contact shade and bounced light.
## It looks at the solid shapes on the map, so anything a map puts down is included by itself.

## Dots for each metre. Enough for a tree trunk.
const FINE: int = 3
## Metres over which contact shade melts away from a thing.
const MELT: float = 0.75
## Cliffs throw light this many metres.
const WALL_REACH: float = 9.0

var _land_picture: ImageTexture # Kept here, because shaders do not keep them alive.
var _near_picture: ImageTexture
var _land: MapLand
var _tint := Color.WHITE
var _colors: MapColors
var _rows: Array[PackedColorArray] = []
var _wall_rows: Array[PackedColorArray] = []
var _steep: Array[PackedFloat32Array] = [] # Where the walls are, asked once for each metre.
var _image: Image


## Call when everything stands. `spots` are soft things without a solid shape, such as bushes: x, z and size.
func lay(map: GameMap, spots: Array[Vector3]) -> void:
	_land = map.terrain
	_colors = map.colors
	if map.calm_meadow:
		var here := _colors.middle_patch_color.srgb_to_linear()
		var base := _colors.grass_color.srgb_to_linear()
		_tint = Color(here.r / base.r, here.g / base.g, here.b / base.b)
	_rows.resize(_land.size_z)
	_wall_rows.resize(_land.size_z)
	_steep.resize(_land.size_z)
	if _land.wall_height > 0.0:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_read_steep, _land.size_z, LandGrid.THREADS, true))
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_read_row, _land.size_z, LandGrid.THREADS, true))
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_fill_row, ceili(_land.size_z * 0.5), LandGrid.THREADS, true))
	var bytes := PackedByteArray()
	_image = Image.create_empty(_land.size_x, _land.size_z, false, Image.FORMAT_RGBA8)
	for row in _land.size_z:
		bytes.append_array(_rows[row].to_byte_array())
		for column in _land.size_x:
			_image.set_pixel(column, row, _wall_rows[row][column])
	var land_image := Image.create_from_data(_land.size_x, _land.size_z, false, Image.FORMAT_RGBAF, bytes)
	_image.resize(_land.size_x * FINE, _land.size_z * FINE, Image.INTERPOLATE_BILINEAR)
	for shape: CollisionShape3D in map.find_children("*", "CollisionShape3D", true, false):
		_press(shape)
	for spot in spots:
		_stamp(Transform3D(Basis(), Vector3(spot.x, 0.0, spot.y)), Vector2.ONE * spot.z * 0.35, true, 0.85)
	land_image.convert(Image.FORMAT_RGBAH)
	_land_picture = ImageTexture.create_from_image(land_image)
	_near_picture = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set(&"land_map", _land_picture.get_rid())
	RenderingServer.global_shader_parameter_set(&"nearby_map", _near_picture.get_rid())
	RenderingServer.global_shader_parameter_set(&"nearby_area", Vector4(
			-_land.size_x * 0.5, -_land.size_z * 0.5, 1.0 / _land.size_x, 1.0 / _land.size_z))
	var wall := _colors.cliff_color.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"nearby_wall", Vector3(wall.r, wall.g, wall.b))


## The ground's own color at a spot, and its height in alpha, from what `lay` has measured: far quicker than asking the land.
func tone_at(spot: Vector2) -> Color:
	var x := clampf(spot.x + _land.size_x * 0.5 - 0.5, 0.0, _land.size_x - 1.001)
	var z := clampf(spot.y + _land.size_z * 0.5 - 0.5, 0.0, _land.size_z - 1.001)
	var column := int(x)
	var here := _rows[int(z)]
	var next := _rows[int(z) + 1]
	var tone := here[column].lerp(here[column + 1], x - column).lerp(next[column].lerp(next[column + 1], x - column), z - int(z))
	return Color(tone.r / _tint.r, tone.g / _tint.g, tone.b / _tint.b, tone.a)


## Red is above 252 of 255 where something solid stands. MapNearby.FINE dots for each metre.
func solid_picture() -> Image:
	return _image


static func clear() -> void:
	RenderingServer.global_shader_parameter_set(&"nearby_area", Vector4.ZERO)


func _read_steep(row: int) -> void:
	var steep := PackedFloat32Array()
	steep.resize(_land.size_x)
	var z := row + 0.5 - _land.size_z * 0.5
	for column in _land.size_x:
		steep[column] = _land.wall_at(column + 0.5 - _land.size_x * 0.5, z)
	_steep[row] = steep


## Runs on several threads, so it only reads the land and fills its own row.
func _read_row(row: int) -> void:
	var colors := PackedColorArray()
	var walls := PackedColorArray()
	var z := row + 0.5 - _land.size_z * 0.5
	for column in _land.size_x:
		var x := column + 0.5 - _land.size_x * 0.5
		var height := _land.height_at(x, z)
		var color := Color.BLACK
		var wall := Color(0.0, 0.5, 0.5, 0.0)
		# Heights are needed exactly. Colors are only for soft light, so every second metre will do.
		if row % 2 == 0 and column % 2 == 0:
			color = _land.color_at(x, z, height, 1.0, _colors).srgb_to_linear() * _tint
			wall = _wall_near(x, z)
		color.a = height
		colors.append(color)
		walls.append(wall)
	_rows[row] = colors
	_wall_rows[row] = walls


## Fills in the colors `_read_row` left out: the odd places of one even row, and the whole row below it.
func _fill_row(pair: int) -> void:
	_fill_pair(_rows, pair * 2, true)
	_fill_pair(_wall_rows, pair * 2, false)


func _fill_pair(rows: Array[PackedColorArray], row: int, keeps_alpha: bool) -> void:
	var here := rows[row]
	_fill_between(here, keeps_alpha)
	rows[row] = here
	if row + 1 >= rows.size():
		return
	var below := rows[row + 1]
	for column in here.size():
		var high := below[column].a
		below[column] = here[column]
		if keeps_alpha:
			below[column].a = high
	rows[row + 1] = below


func _fill_between(line: PackedColorArray, keeps_alpha: bool) -> void:
	for column in range(1, line.size(), 2):
		var high := line[column].a
		line[column] = line[column - 1].lerp(line[mini(column + 1, line.size() - 2 + line.size() % 2)], 0.5)
		if keeps_alpha:
			line[column].a = high


## Which way the nearest cliff faces, and how near it is.
func _wall_near(x: float, z: float) -> Color:
	var none := Color(0.0, 0.5, 0.5, 0.0)
	if _land.wall_height <= 0.0 or _land.edge_distance(x, z) < 0.6:
		return none
	var way := Vector2.ZERO
	var most := 0.0
	for index in 8:
		var toward := Vector2.from_angle(index * TAU / 8.0)
		for step: float in [0.25, 0.5, 1.0]:
			var column := clampi(int(x + toward.x * WALL_REACH * step + _land.size_x * 0.5), 0, _land.size_x - 1)
			var row := clampi(int(z + toward.y * WALL_REACH * step + _land.size_z * 0.5), 0, _land.size_z - 1)
			var there := _steep[row][column]
			if there > 0.35:
				way -= toward * (1.15 - step)
				most = maxf(most, 1.15 - step)
				break
	if most <= 0.0:
		return none
	way = way.normalized()
	return Color(0.0, way.x * 0.5 + 0.5, way.y * 0.5 + 0.5, minf(most, 1.0))


## Shade around the foot of one solid shape, if it stands on the ground.
func _press(shape: CollisionShape3D) -> void:
	var body := shape.get_parent() as CollisionObject3D
	if body == null or body.collision_layer & 1 == 0 or body.is_in_group(&"unseen"):
		return
	var half := Vector2.ZERO
	var low := 0.0
	var round := false
	var place := shape.global_transform
	if shape.shape is CylinderShape3D:
		var solid := shape.shape as CylinderShape3D
		round = absf(place.basis.y.normalized().y) > 0.7
		half = Vector2.ONE * solid.radius if round else Vector2(solid.radius, solid.height * 0.5)
		low = place.origin.y - (solid.height * 0.5 if round else solid.radius)
		if not round: # Lies on its side, such as a log.
			var along := place.basis.y.normalized()
			place.basis = Basis(along.cross(Vector3.UP).normalized(), Vector3.UP, along)
	elif shape.shape is BoxShape3D:
		var size := (shape.shape as BoxShape3D).size
		half = Vector2(size.x, size.z) * 0.5
		low = place.origin.y - size.y * 0.5
	elif shape.shape is ConvexPolygonShape3D:
		var box := AABB(place.basis * (shape.shape as ConvexPolygonShape3D).points[0], Vector3.ZERO)
		for point in (shape.shape as ConvexPolygonShape3D).points:
			box = box.expand(place.basis * point)
		half = Vector2(box.size.x, box.size.z) * 0.42
		low = place.origin.y + box.position.y
		place = Transform3D(Basis(), place.origin + Vector3(box.get_center().x, 0.0, box.get_center().z))
		round = true
	else:
		return
	if half.length() > 30.0 or low > _land.height_at(place.origin.x, place.origin.z) + 0.4:
		return
	_stamp(place, half, round, 1.0)


func _stamp(place: Transform3D, half: Vector2, round: bool, dark: float) -> void:
	var middle := Vector2(place.origin.x, place.origin.z)
	var right := Vector2(place.basis.x.x, place.basis.x.z).normalized()
	var ahead := Vector2(place.basis.z.x, place.basis.z.z).normalized()
	var corner := Vector2(_land.size_x, _land.size_z) * 0.5
	var reach := half.length() + MELT
	var from := Vector2i(((middle - Vector2.ONE * reach + corner) * FINE).floor()).clamp(Vector2i.ZERO, _image.get_size() - Vector2i.ONE)
	var to := Vector2i(((middle + Vector2.ONE * reach + corner) * FINE).ceil()).clamp(Vector2i.ZERO, _image.get_size() - Vector2i.ONE)
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var away := (Vector2(x, y) + Vector2.ONE * 0.5) / FINE - corner - middle
			var inside := Vector2(absf(away.dot(right)), absf(away.dot(ahead)))
			var beyond := maxf((inside / half).length() - 1.0, 0.0) * minf(half.x, half.y) if round else (inside - half).max(Vector2.ZERO).length()
			var shade := 1.0 - smoothstep(0.0, MELT, beyond)
			if shade <= 0.0:
				continue
			var color := _image.get_pixel(x, y)
			color.r = maxf(color.r, shade * shade * dark)
			_image.set_pixel(x, y, color)
