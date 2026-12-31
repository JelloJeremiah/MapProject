class_name RiverRun
extends RefCounted
## A stream that finds its own way. A map says only where it springs up and where it should end (`MapLand.add_stream`): it looks
## for the lowest way there, bends, falls over steps where the land is steep, and cuts a valley for itself. It ends in a lake,
## in an older stream it meets, or at the edge of the map. MapStreams draws the water.
## The older RiverCourse, for rivers in one flat plane with great waterfalls, still works beside it.

## Metres between its points.
const STEP: float = 2.0
## How far from its edge the valley can reach.
const REACH: float = 24.0
## Metres between the places the search for a way looks at.
const ROUTE: float = 6.0
## The last stretch, in points, in which it comes to rest at the height of the water it joins.
const MOUTH: int = 9
## It turns into an older stream that comes this near, in metres.
const MEETS: float = 9.0
const FAR := Vector4(INF, 0.0, 0.0, 0.0)
const CELL: float = 6.0

## Its middle line from the spring to the mouth, and at each point the water's height, half its width, and how fast it falls (metres for each metre).
var points: PackedVector2Array
var levels: PackedFloat32Array
var halves: PackedFloat32Array
var falls: PackedFloat32Array
## The stream it runs into, or null.
var into: RiverRun
var ends_in_lake: bool = false

var _land: MapLand
var _cells: Dictionary[Vector2i, PackedInt32Array] = {} # The pieces that can be nearest, for each small square.


func _init(land: MapLand, ground: Callable, lie: LandGrid, from: Vector2, to: Vector2, wide: float, around: PackedVector3Array) -> void:
	_land = land
	points = _bend(_find_way(lie, from, to, around), wide)
	_end_in_water()
	_settle_levels(ground)
	_widen(wide)
	_sort()


## The lowest way there. Low ground is easy and high ground is hard, so it keeps to valleys. `around` are places to stay out of: x, z and radius.
func _find_way(lie: LandGrid, from: Vector2, to: Vector2, around: PackedVector3Array) -> PackedVector2Array:
	var half := Vector2(_land.size_x, _land.size_z) * 0.5 - Vector2.ONE * ROUTE
	var cells := Vector2i((half * 2.0 / ROUTE).floor()) + Vector2i.ONE
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, cells)
	grid.cell_size = Vector2.ONE * ROUTE
	grid.offset = -half
	grid.update()
	var low := lie.at(to.x, to.y)
	for column in cells.x:
		for row in cells.y:
			var spot := Vector2(column, row) * ROUTE - half
			var weight := 1.0 + maxf(lie.at(spot.x, spot.y) - low, 0.0) * 0.3 + maxf(_land.detail_noise(spot.x * 1.3, spot.y * 1.3 + 700.0), 0.0) * 2.0
			for place in around:
				weight += 40.0 * (1.0 - smoothstep(place.z, place.z + 8.0, Vector2(place.x, place.y).distance_to(spot)))
			grid.set_point_weight_scale(Vector2i(column, row), weight)
	var way := grid.get_point_path(_cell_of(from, half, cells), _cell_of(to, half, cells))
	if way.size() < 3:
		way = PackedVector2Array([from, from.lerp(to, 0.5), to])
	way[0] = from
	way[way.size() - 1] = to
	return way


func _cell_of(spot: Vector2, half: Vector2, cells: Vector2i) -> Vector2i:
	return Vector2i(((spot + half) / ROUTE).round()).clamp(Vector2i.ZERO, cells - Vector2i.ONE)


## Takes the corners out of the way and lets it swing from side to side, wider streams in wider bends.
func _bend(way: PackedVector2Array, wide: float) -> PackedVector2Array:
	var line := _evenly(_smooth(way, 3), STEP)
	var swung := line.duplicate()
	for index in range(1, line.size() - 1):
		var side := (line[index + 1] - line[index - 1]).normalized().orthogonal()
		var ends := smoothstep(0.0, 10.0, minf(index, line.size() - 1 - index))
		swung[index] += side * ends * wide * 0.75 * (sin(index * STEP / (wide * 2.1) + _land.detail_noise(line[index].x, line[index].y) * 5.0)
				+ _land.detail_noise(line[index].x * 2.0 + 90.0, line[index].y * 2.0) * 1.2)
	return _evenly(_smooth(swung, 3), STEP)


static func _smooth(line: PackedVector2Array, times: int) -> PackedVector2Array:
	for time in times:
		var before := line.duplicate()
		for index in range(1, line.size() - 1):
			line[index] = before[index] * 0.5 + (before[index - 1] + before[index + 1]) * 0.25
	return line


static func _evenly(line: PackedVector2Array, step: float) -> PackedVector2Array:
	var found := PackedVector2Array([line[0]])
	var left := step
	for index in range(1, line.size()):
		var from := line[index - 1]
		var long := from.distance_to(line[index])
		while left <= long:
			found.append(from.lerp(line[index], left / long))
			left += step
		left -= long
	return found


## Ends it a little way out in the lake, or in the middle of the first older stream it meets.
func _end_in_water() -> void:
	for index in range(4, points.size()):
		var spot := points[index]
		if _land.lake != null and _land.lake.from_shore(spot.x, spot.y) < -8.0:
			ends_in_lake = true
			points.resize(index + 1)
			return
		for other in _land.streams:
			var there := other.nearest(spot.x, spot.y)
			if there.x < MEETS: # Close enough: it turns in and meets the other a little farther down.
				into = other
				points.resize(index + 1)
				var goal := other.points[mini(roundi(there.w) + 5, other.points.size() - 1)]
				var ahead := spot + (points[index] - points[index - 2]).normalized() * MEETS * 0.6
				var turn := PackedVector2Array()
				for step in 9:
					turn.append(spot.lerp(ahead, step / 8.0).lerp(ahead.lerp(goal, step / 8.0), step / 8.0))
				turn = _evenly(turn, STEP)
				turn.append(goal)
				points.append_array(turn.slice(1))
				return


## Water never climbs: it follows the ground down and cuts through whatever rises again.
func _settle_levels(ground: Callable) -> void:
	var count := points.size()
	var lowest := INF
	var rest := -INF
	if ends_in_lake:
		rest = _land.lake.level
	elif into != null:
		rest = into.nearest(points[count - 1].x, points[count - 1].y).y
	for spot in points:
		lowest = minf(lowest, float(ground.call(spot.x, spot.y)) - 0.5)
		levels.append(maxf(lowest, rest))
	_soften(6)
	# Where it is steep it does not slide down evenly: it rests in small pools and falls over the stones between them.
	var even := levels.duplicate()
	for index in count:
		var here := float(index)
		var steep := (even[maxi(index - 4, 0)] - even[mini(index + 4, count - 1)]) / (8.0 * STEP)
		var long := 5.0
		var pools := floorf(here / long) * long + long * smoothstep(0.35, 0.85, fposmod(here / long, 1.0))
		here = lerpf(here, pools, smoothstep(0.04, 0.1, steep) * lerpf(0.9, 0.3, smoothstep(0.2, 0.5, steep)))
		levels[index] = lerpf(even[int(here)], even[mini(int(here) + 1, count - 1)], fposmod(here, 1.0))
	if rest > -INF:
		for index in count:
			levels[index] = lerpf(rest, levels[index], smoothstep(4.0, 4.0 + MOUTH, count - 1 - index))
	for index in range(1, count):
		levels[index] = minf(levels[index], levels[index - 1])
	for index in count:
		falls.append((levels[maxi(index - 1, 0)] - levels[mini(index + 1, count - 1)]) / (2.0 * STEP))


func _soften(times: int) -> void:
	for time in times:
		var before := levels.duplicate()
		for index in range(1, levels.size() - 1):
			levels[index] = before[index] * 0.5 + (before[index - 1] + before[index + 1]) * 0.25


## Thin at the spring, wide at the mouth, and narrower where it hurries.
func _widen(wide: float) -> void:
	var count := points.size()
	for index in count:
		var spot := points[index]
		var share := lerpf(0.4, 1.0, smoothstep(0.0, 0.65, index / float(count)))
		share *= 1.0 + 0.45 * _land.detail_noise(spot.x * 2.2 + 40.0, spot.y * 2.2) - 0.2 * smoothstep(0.05, 0.2, falls[index])
		if ends_in_lake:
			share *= 1.0 + 0.7 * smoothstep(MOUTH, 0.0, count - 1 - index)
		if index < 3:
			share = maxf(share, 0.62) # The pool it wells up in.
		halves.append(maxf(wide * 0.5 * share, 0.7))
	if into != null:
		into.swell(points[count - 1], halves[count - 1])


## Another stream came in here, so it is wider from here on.
func swell(at: Vector2, half: float) -> void:
	var from := nearest(at.x, at.y).w
	for index in range(int(from), points.size()):
		halves[index] = sqrt(halves[index] ** 2.0 + half * half * 0.6 * smoothstep(0.0, 8.0, index - from))


func _sort() -> void:
	var near: Dictionary[Vector2i, float] = {}
	var reach := ceili((REACH + halves[halves.size() - 1] * 1.6) / CELL) + 1
	for index in points.size():
		var middle := Vector2i((points[index] / CELL).floor())
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var cell := middle + Vector2i(x, y)
				near[cell] = minf(near.get(cell, INF), ((Vector2(cell) + Vector2(0.5, 0.5)) * CELL).distance_to(points[index]))
	for index in points.size() - 1:
		var middle := Vector2i((points[index] / CELL).floor())
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var cell := middle + Vector2i(x, y)
				if ((Vector2(cell) + Vector2(0.5, 0.5)) * CELL).distance_to(points[index]) < near[cell] + CELL * 1.42 + STEP:
					var list := _cells.get(cell, PackedInt32Array()) as PackedInt32Array
					list.append(index)
					_cells[cell] = list


## The small squares, CELL wide, that its valley touches.
func cells() -> Array[Vector2i]:
	return _cells.keys()


## What the stream is like where it comes nearest to a place: metres from its edge (negative in the water), the water's height,
## half its width, and which of its points that is. FAR beyond its valley.
func nearest(x: float, z: float) -> Vector4:
	var near := _cells.get(Vector2i(floori(x / CELL), floori(z / CELL)), PackedInt32Array()) as PackedInt32Array
	if near.is_empty():
		return FAR
	var spot := Vector2(x, z)
	var least := INF
	var found := 0
	var share := 0.0
	for index in near:
		var from := points[index]
		var way := points[index + 1] - from
		var along := clampf((spot - from).dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)
		var away := (from + way * along).distance_squared_to(spot)
		if away < least:
			least = away
			found = index
			share = along
	var half := lerpf(halves[found], halves[found + 1], share)
	return Vector4(sqrt(least) - half, lerpf(levels[found], levels[found + 1], share), half, found + share)


## How deep the water is over its middle.
static func depth(half: float) -> float:
	return clampf(half * 0.32, 0.28, 0.85)


## The height of its bed and of the lip of its banks.
static func bed(there: Vector4) -> float:
	return there.y + 0.28 - (0.28 + depth(there.z)) * (1.0 - smoothstep(-there.z * 0.75, 0.75, there.x))


## Raises ground that lies lower than its banks, so that the water cannot run out sideways.
func fill(ground: float, there: Vector4) -> float:
	var left := points.size() - 1 - there.w
	if (ends_in_lake or into != null) and left < MOUTH:
		return ground # Where it runs out, the shore is as it was.
	var beyond := maxf(there.x - 0.75, 0.0)
	return -MapLand.smooth_min(-ground, -(bed(there) + _lip(there) - beyond * 0.2 - beyond * beyond * 0.03), clampf(beyond, 0.01, 1.5))


## Cuts its bed, its banks and the sides of its valley. `rough` from -1 to 1 makes them steeper or flatter.
func cut(ground: float, there: Vector4, rough: float) -> float:
	var beyond := maxf(there.x - 0.75, 0.0)
	var round := minf(beyond, 6.5) # Farther out the side of the valley is an even slope, never a wall.
	var climb := beyond * 0.14 + round * round * 0.036 + (beyond - round) * 0.468
	return MapLand.smooth_min(ground, bed(there) + _lip(there) + climb * (1.0 + rough * 0.7), clampf(beyond, 0.01, 1.8))


## Banks stand higher beside a fall.
func _lip(there: Vector4) -> float:
	return minf(falls[int(there.w)], 1.0) * 0.6 * smoothstep(-0.2, 0.9, there.x)


## Which way it flows at a point.
func way_at(index: int) -> Vector2:
	return (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]).normalized()


## The point nearest to a place, however far off that is.
func closest(spot: Vector2) -> int:
	var best := 0
	for index in range(0, points.size(), 2):
		if points[index].distance_squared_to(spot) < points[best].distance_squared_to(spot):
			best = index
	return best


func at(index: int) -> Vector3:
	return Vector3(points[index].x, levels[index], points[index].y)
