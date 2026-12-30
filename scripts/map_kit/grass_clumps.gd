class_name GrassClumps
extends RefCounted
## Where grass gathers into clumps, for any map. Blades of one clump share a direction, a height and a shade,
## so a field gets locks like hair instead of looking like an even lawn.
## Clumps come from the map's seed alone, so squares grown apart still fit together and every computer grows the same.

## The way the wind blows, as x and z. The same as GUST_WAY in wind.gdshaderinc.
const GUST_WAY := Vector2(0.49, 0.872)

## What the last `find` found.
var lean := Vector2.RIGHT ## Which way blades lie here.
var tall: float = 1.0 ## How high they stand, 1 being usual.
var shade: float = 1.0 ## How bright the clump is.
var root: float = 1.0 ## How light it is at the root. Dark between two clumps.
var tilt := Vector2.ZERO ## How far this side of the clump turns to one side, for the light.

var _map: GameMap
var _first: Vector2i
var _count: int
var _middles := PackedVector2Array()
var _leans := PackedVector2Array()
var _looks := PackedVector2Array() # Height and shade.


## Prepares all clumps that touch a square piece of land.
func _init(map: GameMap, corner: Vector2, size: float) -> void:
	_map = map
	var wide := map.clump_width
	_first = Vector2i((corner / wide).floor()) - Vector2i.ONE * 2
	_count = ceili(size / wide) + 5
	var random := RandomNumberGenerator.new()
	for index in _count * _count:
		var cell := _first + Vector2i(index % _count, index / _count)
		random.seed = hash(Vector3i(cell.x, cell.y, map.map_seed + 7919))
		var middle := (Vector2(cell) + Vector2(random.randf_range(0.1, 0.9), random.randf_range(0.1, 0.9))) * wide
		# Mostly with the wind, turning slowly over the land, and each clump a little its own way.
		var turn := map.terrain.detail_noise(middle.x * 0.6 + 700.0, middle.y * 0.6) * 2.5 + random.randf_range(-0.9, 0.9)
		_middles.append(middle)
		_leans.append(GUST_WAY.rotated(turn))
		_looks.append(Vector2(random.randf_range(0.78, 1.22), random.randf_range(0.86, 1.14)))


func find(spot: Vector2) -> void:
	var cell := Vector2i((spot / _map.clump_width).floor()) - _first
	var nearest := 0
	var first := INF
	var second := INF
	for y in range(maxi(cell.y - 1, 0), mini(cell.y + 2, _count)):
		for x in range(maxi(cell.x - 1, 0), mini(cell.x + 2, _count)):
			var away := spot.distance_squared_to(_middles[y * _count + x])
			if away < first:
				second = first
				first = away
				nearest = y * _count + x
			elif away < second:
				second = away
	# 0 in the middle of a clump, 1 where it meets the next.
	var rim := sqrt(first / maxf(second, 0.0001))
	rim *= rim
	var strength := _map.clumpiness
	var outward := (spot - _middles[nearest]) / _map.clump_width
	lean = (_leans[nearest] + outward * 1.3).normalized()
	var area := clampf(_map.terrain.detail_noise(spot.x * 1.1 + 900.0, spot.y * 1.1 + 60.0) * 2.4, -1.0, 1.0)
	tall = (1.0 + area * _map.height_change) * lerpf(1.0, _looks[nearest].x * lerpf(1.2, 0.62, rim), strength)
	shade = lerpf(1.0, _looks[nearest].y, strength)
	root = 1.0 - 0.28 * rim * strength
	tilt = outward * 0.22 * strength
