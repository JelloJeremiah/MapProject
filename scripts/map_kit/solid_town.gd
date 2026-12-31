class_name SolidTown
extends RefCounted
## Old towns and castles far away, in whole solid shapes: every house has four walls and a real roof, and stands on the land where it is.
## So they keep their shape from any side, throw light and shade like everything near, and never look like cut-outs.
## Drawn by vista.gdshader in one mesh for each place.

const TOWN_REACH: float = 118.0 ## Metres from the market to the town wall.
const DEEP: float = 7.0 ## How far walls go into the ground, so slopes never show a gap.

var _terrain: MapLand
var _random: RandomNumberGenerator
var _tool := SurfaceTool.new()
var _spot: Vector2
var _level: float


func _init(terrain: MapLand, random: RandomNumberGenerator) -> void:
	_terrain = terrain
	_random = random


## Houses in rings around a market with its church, lanes between them, and a wall with towers. The mesh is relative to `spot` at `level`.
func town(spot: Vector2, level: float, wall: Color, roof: Color) -> ArrayMesh:
	_begin(spot, level)
	var lanes := _random.randi_range(4, 6)
	var first := _random.randf() * TAU
	for ring in 5:
		var away := 27.0 + ring * 18.5
		var angle := first
		while angle < first + TAU - 6.0 / away:
			var long := _random.randf_range(8.0, 13.0)
			var step := (long + _random.randf_range(0.6, 4.0)) / away
			var lane := absf(wrapf((angle + step * 0.5 - first) * lanes, -PI, PI)) / lanes * away # Metres from the nearest lane.
			if lane > 5.5 and _random.randf() < 1.0 - ring * 0.09:
				var at := Vector2.from_angle(angle + step * 0.5) * (away + _random.randf_range(-2.5, 2.5))
				var tall := _random.randf_range(5.0, 8.5) * (1.12 - ring * 0.07)
				_house(at, -angle - step * 0.5 + PI * 0.5 + _random.randf_range(-0.12, 0.12), Vector3(long, tall, _random.randf_range(7.0, 9.5)),
						wall.darkened(_random.randf() * 0.22), roof.lerp(Color("5d5558"), _random.randf() * 0.65))
			angle += step
	var turn := _random.randf() * TAU
	_house(Vector2.ZERO, turn, Vector3(25.0, 12.0, 11.0), wall, roof.darkened(0.25))
	_tower(Vector2(cos(turn), -sin(turn)) * 15.0, 4.2, 27.0, 17.0, 4, wall, roof.darkened(0.3), turn)
	_ring_wall(TOWN_REACH, 7.5, 10, wall.darkened(0.2), roof.darkened(0.15))
	return _tool.commit()


## A keep, a hall and a high tower inside a wall that follows the hill.
func castle(spot: Vector2, level: float, wall: Color, roof: Color) -> ArrayMesh:
	_begin(spot, level)
	_ring_wall(46.0, 12.0, 7, wall.darkened(0.1), roof)
	var turn := _random.randf() * TAU
	var way := Vector2(cos(turn), -sin(turn))
	_tower(Vector2.ZERO, 13.0, 34.0, 0.0, 4, wall, roof, turn)
	_tower(way * 12.0, 5.5, 56.0, 19.0, 10, wall.lightened(0.05), roof)
	_tower(-way.rotated(0.9) * 14.0, 4.5, 43.0, 15.0, 10, wall.darkened(0.05), roof)
	_house(way.orthogonal() * 25.0, turn, Vector3(30.0, 13.0, 12.0), wall.darkened(0.06), roof)
	_house(-way.orthogonal() * 28.0, turn + 0.3, Vector3(20.0, 8.0, 9.0), wall.darkened(0.12), roof)
	return _tool.commit()


func _begin(spot: Vector2, level: float) -> void:
	_spot = spot
	_level = level
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _ground(at: Vector2) -> float:
	return _terrain.height_at(_spot.x + at.x, _spot.y + at.y) - _level


func _dry(at: Vector2) -> bool:
	return is_nan(_terrain.lake_level) or _ground(at) + _level > _terrain.lake_level + 0.8


func _ring_wall(away: float, tall: float, towers: int, wall: Color, roof: Color) -> void:
	var first := _random.randf() * TAU
	var parts := towers * 4
	for part in parts:
		var a := Vector2.from_angle(first + part * TAU / parts) * away
		var b := Vector2.from_angle(first + (part + 1) * TAU / parts) * away
		if not _dry(a) or not _dry(b):
			continue
		if part % 4 == 0:
			_tower(a, 5.0, tall * 1.55, tall * 0.85, 8, wall, roof)
		var out := ((a + b) * 0.5).normalized() * 1.2
		var foot_a := _ground(a)
		var foot_b := _ground(b)
		for side: float in [1.0, -1.0]:
			var from := a + out * side
			var to := b + out * side
			_face([Vector3(from.x, foot_a - DEEP, from.y), Vector3(to.x, foot_b - DEEP, to.y), Vector3(to.x, foot_b + tall, to.y), Vector3(from.x, foot_a + tall, from.y)],
					Vector3(out.x, 0.0, out.y) * side, wall, 0.2, 0.95)
		_face([Vector3(a.x + out.x, foot_a + tall, a.y + out.y), Vector3(b.x + out.x, foot_b + tall, b.y + out.y), Vector3(b.x - out.x, foot_b + tall, b.y - out.y), Vector3(a.x - out.x, foot_a + tall, a.y - out.y)],
				Vector3.UP, wall, 1.0, 1.0)


## `size` is length, height of the walls and depth. The ridge runs along the length.
func _house(at: Vector2, turn: float, size: Vector3, wall: Color, roof: Color) -> void:
	if not _dry(at):
		return
	var here := Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, _ground(at), at.y))
	var x := size.x * 0.5
	var z := size.z * 0.5
	var ridge := size.y + size.z * _random.randf_range(0.5, 0.72)
	for side: float in [1.0, -1.0]:
		_face(_put(here, [Vector3(-x, -DEEP, z * side), Vector3(x, -DEEP, z * side), Vector3(x, size.y, z * side), Vector3(-x, size.y, z * side)]), here.basis.z * side, wall, 0.2, 0.9)
		_face(_put(here, [Vector3(x * side, -DEEP, -z), Vector3(x * side, -DEEP, z), Vector3(x * side, size.y, z), Vector3(x * side, size.y, -z)]), here.basis.x * side, wall, 0.2, 0.9)
		_corners(_put(here, [Vector3(x * side, size.y, -z), Vector3(x * side, size.y, z), Vector3(x * side, ridge, 0.0)]), here.basis.x * side, wall, [0.9, 0.9, 1.0])
		var slope := (here.basis * Vector3(0.0, z, (ridge - size.y) * side)).normalized()
		_face(_put(here, [Vector3(-x - 0.6, size.y - 0.5, (z + 0.7) * side), Vector3(x + 0.6, size.y - 0.5, (z + 0.7) * side), Vector3(x + 0.6, ridge + 0.2, 0.0), Vector3(-x - 0.6, ridge + 0.2, 0.0)]), slope, roof, 0.55, 1.0)
		for story in maxi(int(size.y / 3.6), 1):
			var across := -x + 1.8
			while across < x - 1.6:
				if _random.randf() < 0.55:
					_window(here, Vector3(across, 1.2 + story * 3.4, (z + 0.08) * side))
				across += 2.9
	if _random.randf() < 0.7:
		_box(here * Transform3D(Basis.IDENTITY, Vector3(x * _random.randf_range(-0.7, 0.7), size.y, z * 0.35)), Vector3(0.6, ridge - size.y + 1.4, 0.6), wall.darkened(0.3))


## With 4 sides a square tower, with more a round one. With no spire it gets battlements.
func _tower(at: Vector2, half: float, tall: float, spire: float, sides: int, wall: Color, roof: Color, turn: float = 0.0) -> void:
	if not _dry(at):
		return
	var here := Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, _ground(at), at.y))
	var reach := half / cos(PI / sides)
	for side in sides:
		var a := Vector3(reach, 0.0, 0.0).rotated(Vector3.UP, (side + 0.5) * TAU / sides)
		var b := Vector3(reach, 0.0, 0.0).rotated(Vector3.UP, (side + 1.5) * TAU / sides)
		var out := here.basis * (a + b).normalized()
		_face(_put(here, [a + Vector3.DOWN * DEEP, b + Vector3.DOWN * DEEP, b + Vector3.UP * tall, a + Vector3.UP * tall]), out, wall, 0.2, 1.0)
		if spire > 0.0:
			_corners(_put(here, [a * 1.18 + Vector3.UP * (tall - 0.4), b * 1.18 + Vector3.UP * (tall - 0.4), Vector3.UP * (tall + spire)]), (out * spire + Vector3.UP * half).normalized(), roof, [0.5, 0.5, 1.0])
		else:
			_corners(_put(here, [a + Vector3.UP * tall, b + Vector3.UP * tall, Vector3.UP * tall]), Vector3.UP, wall, [0.9, 0.9, 0.9])
			for notch in 4:
				var middle := a.lerp(b, (notch + 0.5) / 4.0) * 0.96
				_box(here * Transform3D(Basis(Vector3.UP, -atan2((b - a).z, (b - a).x)), middle + Vector3.UP * tall), Vector3(half * 0.13, 2.2, 0.6), wall)
		if side % 2 == 0:
			for story in range(1, int(tall / 8.0) + 1):
				var middle := (a + b) * 0.5 * 1.02 + Vector3.UP * (story * 8.0 - 3.0)
				_window(here * Transform3D(Basis(Vector3.UP, atan2((a + b).x, (a + b).z)), middle), Vector3.ZERO)


## `half` is half its width, its whole height and half its depth.
func _box(here: Transform3D, half: Vector3, color: Color) -> void:
	for side: float in [1.0, -1.0]:
		_face(_put(here, [Vector3(-half.x, 0.0, half.z * side), Vector3(half.x, 0.0, half.z * side), Vector3(half.x, half.y, half.z * side), Vector3(-half.x, half.y, half.z * side)]), here.basis.z * side, color, 0.8, 1.0)
		_face(_put(here, [Vector3(half.x * side, 0.0, -half.z), Vector3(half.x * side, 0.0, half.z), Vector3(half.x * side, half.y, half.z), Vector3(half.x * side, half.y, -half.z)]), here.basis.x * side, color, 0.8, 1.0)
	_face(_put(here, [Vector3(-half.x, half.y, -half.z), Vector3(half.x, half.y, -half.z), Vector3(half.x, half.y, half.z), Vector3(-half.x, half.y, half.z)]), Vector3.UP, color, 1.0, 1.0)


## UV.x of 1 tells the shader that it is glass, which lights up at night.
func _window(here: Transform3D, at: Vector3) -> void:
	var points := _put(here, [at + Vector3(-0.55, 0.0, 0.0), at + Vector3(0.55, 0.0, 0.0), at + Vector3(0.55, 1.6, 0.0), at + Vector3(-0.55, 1.6, 0.0)])
	for index: int in [0, 1, 2, 0, 2, 3]:
		_tool.set_normal(here.basis.z)
		_tool.set_color(Color.WHITE)
		_tool.set_uv(Vector2(1.0, 0.5))
		_tool.add_vertex(points[index])


func _put(here: Transform3D, points: Array[Vector3]) -> Array[Vector3]:
	var placed: Array[Vector3] = []
	for point in points:
		placed.append(here * point)
	return placed


func _face(points: Array[Vector3], normal: Vector3, color: Color, low: float, high: float) -> void:
	_corners([points[0], points[1], points[2]], normal, color, [low, low, high])
	_corners([points[0], points[2], points[3]], normal, color, [low, high, high])


func _corners(points: Array[Vector3], normal: Vector3, color: Color, heights: Array[float]) -> void:
	for index in 3:
		_tool.set_normal(normal.normalized())
		_tool.set_color(color.srgb_to_linear())
		_tool.set_uv(Vector2(0.0, heights[index]))
		_tool.add_vertex(points[index])
