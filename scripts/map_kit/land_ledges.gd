class_name LandLedges
extends RefCounted
## Lets the land make its own cliffs. Hard layers of rock run through every hill, a few metres thick and far apart, all leaning
## the same way. Where a slope cuts through one, the soft ground below it has washed out and the layer stands bare: a cliff that
## follows the hillside, rises and fades out again. Nothing is ever placed. A map without slopes gets no cliffs, and where a cliff
## fades out one can walk up. GameMap grows them (`ledge_height`), every map asks `MapLand.break_out` last in its `height_at`,
## and MapCliffs and LedgeDress lay rock, turf and rubble along the `lines`.

## Metres between the points at which the hills are measured. Finer bumps than this never bend a cliff.
const CELL: float = 3.0
## Cliffs lower than this are only a step in the grass and get no rock.
const LOWEST: float = 0.9
## No cliff runs on for longer than this without a way up.
const LONGEST: float = 64.0


## The line along which a hard layer stands bare.
class Line:
	var points := PackedVector2Array()
	var uphill := PackedVector2Array()
	var tall := PackedFloat32Array() # Metres from foot to top at each point.
	var closed: bool = false


## A ledge that people left standing, with a way up. For places a map's story needs.
class Bench:
	var middle: Vector2
	var radius: float
	var rise: float
	var way: Vector2 # Toward the foot of the way up.
	var wide: float
	var long: float


var lines: Array[Line] = []
var benches: Array[Bench] = []
## Where the turf ends above each cliff: places and the way they face, by squares of the grass. LedgeDress fills it in.
var turf_edges: Dictionary[Vector2i, PackedVector3Array] = {}
## The drawn ground steps up this much farther in, below the turf, so its coarse triangles never show beside the rock.
var hidden: float = 1.5

var _seed: int
var _height: float = 0.0
var _spacing: float = 14.0
var _columns: int = 0
var _corner: float
var _layer := PackedFloat32Array() # Which layer is here, with how far up toward the next as its fraction.
var _steep := PackedFloat32Array()
var _tall := PackedFloat32Array()
var _near := PackedByteArray() # 1 for squares with a cliff at any corner.
var _patches := FastNoiseLite.new()
var _bends := FastNoiseLite.new()


func _init(map_seed: int, grid: float) -> void:
	_seed = map_seed
	hidden = grid * 1.3 + 0.15
	_patches.seed = map_seed + 71
	_patches.frequency = 0.011
	_patches.fractal_octaves = 2
	_bends.seed = map_seed + 72
	_bends.frequency = 0.006
	_bends.fractal_octaves = 2


## A ledge around a place, `rise` high, with a way up from `foot` that is `wide` metres across.
func add_bench(middle: Vector2, radius: float, rise: float, foot: Vector2, wide: float) -> void:
	var bench := Bench.new()
	bench.middle = middle
	bench.radius = radius
	bench.rise = rise
	bench.way = (foot - middle).normalized()
	bench.long = middle.distance_to(foot)
	bench.wide = wide
	benches.append(bench)


# --- Questions about the land ---

## The height of the ground with its cliffs. `level` is what it would be without. `back` moves the step that many metres uphill.
func raise(level: float, x: float, z: float, back: float = 0.0) -> float:
	for bench in benches:
		var from := Vector2(x, z) - bench.middle
		if absf(from.x) > bench.long + 6.0 or absf(from.y) > bench.long + 6.0:
			continue
		var on := smoothstep(-0.25, 0.25, _bench_rim(bench, from) - back)
		var along := from.dot(bench.way)
		var ramp := clampf((bench.long - along) / (bench.long - bench.radius * 0.45), 0.0, 1.0)
		ramp *= 1.0 - smoothstep(bench.wide * 0.5, bench.wide * 0.5 + 1.6, absf(from.dot(bench.way.orthogonal())))
		level += bench.rise * maxf(on, ramp if along > 0.0 else 0.0)
	var cell := _cell(x, z)
	if cell < 0 or _near[cell] == 0:
		return level
	var here := _read(cell, x, z)
	var tall := here.y
	if tall < 0.02:
		return level
	var away := here.x
	var soft := lerpf(2.4, 0.25, smoothstep(0.35, LOWEST, tall))
	var reach := 1.25 * tall / (here.z + 0.08)
	var fade := 1.0 - smoothstep(0.0, 1.0, maxf(absf(away) / reach, absf(away) * here.z * 2.0 / _spacing))
	return level + tall * fade * (smoothstep(-soft, soft, away - back * smoothstep(0.35, LOWEST, tall)) - 0.5)


## Metres uphill from the nearest edge, negative below it. INF where there is no cliff.
func from_rim(spot: Vector2) -> float:
	var nearest := INF
	for bench in benches:
		var from := spot - bench.middle
		if from.length() < bench.radius + 12.0 and _bench_tall(bench, from) > LOWEST:
			nearest = _bench_rim(bench, from)
	var cell := _cell(spot.x, spot.y)
	if cell >= 0 and _near[cell] == 1:
		var here := _read(cell, spot.x, spot.y)
		if here.y > LOWEST * 0.6 and absf(here.x) < absf(nearest):
			nearest = here.x
	return nearest


## Whether something may stand here that needs this much room from the edge.
func leaves_room(spot: Vector2, room: float) -> bool:
	var away := from_rim(spot)
	return away > 0.4 + minf(room * 0.4, 1.8) - 0.2 or away < -0.75 - minf(room * 0.5, 2.4)


func _cell(x: float, z: float) -> int:
	if _columns == 0:
		return -1
	var column := int((x - _corner) / CELL)
	var row := int((z - _corner) / CELL)
	return row * _columns + column if x > _corner and z > _corner and column < _columns - 1 and row < _columns - 1 else -1


## Metres uphill from the edge of the nearest layer, how high it stands, and how steep the hill is.
func _read(cell: int, x: float, z: float) -> Vector3:
	var u := (x - _corner) / CELL - cell % _columns
	var v := (z - _corner) / CELL - cell / _columns
	var layer := _blend(_layer, cell, u, v)
	var steep := _blend(_steep, cell, u, v)
	return Vector3((layer - roundf(layer)) * _spacing / steep, _blend(_tall, cell, u, v), steep)


func _blend(from: PackedFloat32Array, cell: int, u: float, v: float) -> float:
	var north := from[cell] + (from[cell + 1] - from[cell]) * u
	var south := from[cell + _columns] + (from[cell + _columns + 1] - from[cell + _columns]) * u
	return north + (south - north) * v


func _bench_rim(bench: Bench, from: Vector2) -> float:
	return bench.radius + _bends.get_noise_2d(from.x * 9.0, from.y * 9.0) * 2.2 - from.length()


func _bench_tall(bench: Bench, from: Vector2) -> float:
	var aside := absf(from.dot(bench.way.orthogonal()))
	return bench.rise if from.dot(bench.way) < 0.0 else bench.rise * smoothstep(bench.wide * 0.5 + 0.2, bench.wide * 0.5 + 2.4, aside)


# --- Growing them ---

## Works out where the layers stand bare. `share` is how much of the fitting slopes gets a cliff.
func grow(land: MapLand, start: Vector2, height: float, share: float) -> void:
	if height <= 0.0:
		for bench in benches:
			_line_bench(bench)
		return
	_height = height
	_spacing = maxf(height * 2.3, 9.0)
	var half := minf(land.size_x, land.size_z) * 0.5
	_columns = floori(half / CELL) * 2 + 1
	_corner = -(_columns / 2) * CELL
	var levels := _soften(_soften(_ask(func(x: float, z: float) -> float: return land.height_at(x, z))))
	_layer.resize(_columns * _columns)
	_steep.resize(_columns * _columns)
	for index in levels.size():
		var row := index / _columns
		var column := index % _columns
		var x := _corner + column * CELL
		var z := _corner + row * CELL
		# Layers lean a little toward one side and swell, so no cliff is as level as a shelf.
		_layer[index] = (levels[index] + x * 0.035 - z * 0.022 + _bends.get_noise_2d(x, z) * 5.0) / _spacing + (_seed % 7) / 7.0
	for index in levels.size():
		var row := clampi(index / _columns, 1, _columns - 2)
		var column := clampi(index % _columns, 1, _columns - 2)
		var at := row * _columns + column
		_steep[index] = maxf(Vector2(_layer[at + 1] - _layer[at - 1], _layer[at + _columns] - _layer[at - _columns]).length() * _spacing / (2.0 * CELL), 0.12)
	var judge := func(x: float, z: float) -> float: return _allowed(land, start, half, share, x, z)
	_tall = _soften(_soften(_ask(judge)))
	for turn in 4:
		_mark()
		lines.clear()
		for bench in benches:
			_line_bench(bench)
		if not _trace_all():
			break


func _ask(question: Callable) -> PackedFloat32Array:
	var rows: Array[PackedFloat32Array] = []
	rows.resize(_columns)
	var read := func(row: int) -> void:
		var answers := PackedFloat32Array()
		for column in _columns:
			answers.append(question.call(_corner + column * CELL, _corner + row * CELL))
		rows[row] = answers
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(read, _columns, LandGrid.THREADS, true))
	var all := PackedFloat32Array()
	for row in rows:
		all.append_array(row)
	return all


func _soften(from: PackedFloat32Array) -> PackedFloat32Array:
	var result := from
	for way: int in [1, _columns]:
		var before := result
		result = before.duplicate()
		for index in range(_columns, before.size() - _columns):
			result[index] = (before[index - way] + before[index] * 2.0 + before[index + way]) * 0.25
	return result


## How high a cliff may stand here: 0 where the hill is too flat or too steep, on paths, by the water, in villages and in the way of what the map builds.
func _allowed(land: MapLand, start: Vector2, half: float, share: float, x: float, z: float) -> float:
	var index := roundi((z - _corner) / CELL) * _columns + roundi((x - _corner) / CELL)
	var steep := _steep[index]
	var fit := smoothstep(0.15, 0.25, steep) * (1.0 - smoothstep(0.75, 1.0, steep))
	if fit <= 0.0 or maxf(absf(x), absf(z)) > half - 10.0:
		return 0.0
	var layer := roundf(_layer[index])
	fit *= smoothstep(-0.10, 0.08, _patches.get_noise_2d(x + layer * 531.0, z) + share - 0.5)
	if fit <= 0.0 or Vector2(x, z).distance_to(start) < 18.0 or land.from_drop(x, z) < 16.0 or land.wall_at(x, z) > 0.0 or land.from_water(x, z) < 12.0:
		return 0.0
	if not land.is_clear(Vector2(x, z), MapLand.Growth.TREE):
		return 0.0
	for turn in 9:
		var spot := Vector2(x, z) + (Vector2.ZERO if turn == 8 else Vector2.from_angle(turn * TAU / 8.0) * 8.5)
		if land.blocks_form(spot.x, spot.y) or land.bareness(spot) > 0.1:
			return 0.0
	return _height * fit * (0.85 + 0.55 * _patches.get_noise_2d(x * 3.0, z * 3.0 + 900.0))


func _mark() -> void:
	_near.resize(_columns * _columns)
	_near.fill(0)
	for row in _columns - 1:
		for column in _columns - 1:
			var cell := row * _columns + column
			_near[cell] = 1 if maxf(maxf(_tall[cell], _tall[cell + 1]), maxf(_tall[cell + _columns], _tall[cell + _columns + 1])) > 0.02 else 0


## Lowers the cliffs around a spot to nothing.
func _open(spot: Vector2, wide: float) -> void:
	for index in _tall.size():
		if _tall[index] > 0.0:
			var away := Vector2(_corner + index % _columns * CELL, _corner + index / _columns * CELL).distance_to(spot)
			_tall[index] *= smoothstep(wide * 0.4, wide, away)


## Finds every line. True if some had to be opened or removed, so that all must be found anew.
func _trace_all() -> bool:
	var changed := false
	for chain in _chains():
		var spots := _even(chain, 0.55)
		if spots.size() < 3:
			continue
		var closed := chain[0].distance_to(chain[chain.size() - 1]) < 0.01
		var line := Line.new()
		var begin := 0
		if closed: # Start where it is lowest.
			for index in spots.size():
				if _tall_at(spots[index]) < _tall_at(spots[begin]):
					begin = index
			spots = spots.slice(begin, spots.size() - 1) + spots.slice(0, begin + 1)
		for index in spots.size() + 1:
			var tall := _tall_at(spots[index]) if index < spots.size() else 0.0
			if tall > LOWEST * 0.75:
				line.points.append(spots[index])
				line.uphill.append(_uphill(spots[index]))
				line.tall.append(tall)
				continue
			if line.points.is_empty():
				continue
			var long := line.points.size() * 0.55
			var highest := 0.0
			for one in line.tall:
				highest = maxf(highest, one)
			if long < 9.0 or highest < LOWEST * 1.5:
				_open(line.points[line.points.size() / 2], long * 0.5 + 9.0)
				changed = true
			elif long > LONGEST:
				# The easiest place to climb becomes a way up.
				var best := line.points.size() / 2
				for place in range(line.points.size() / 3, line.points.size() * 2 / 3):
					if _steep_at(line.points[place]) < _steep_at(line.points[best]) - 0.01:
						best = place
				_open(line.points[best], 15.0)
				changed = true
			else:
				lines.append(line)
			line = Line.new()
	return changed


func _tall_at(spot: Vector2) -> float:
	var cell := _cell(spot.x, spot.y)
	return _read(cell, spot.x, spot.y).y if cell >= 0 else 0.0


func _steep_at(spot: Vector2) -> float:
	var cell := _cell(spot.x, spot.y)
	return _read(cell, spot.x, spot.y).z if cell >= 0 else 9.0


func _uphill(spot: Vector2) -> Vector2:
	var way := Vector2.ZERO
	for side: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var ahead := _cell(spot.x + side.x * 2.0, spot.y + side.y * 2.0)
		var behind := _cell(spot.x - side.x * 2.0, spot.y - side.y * 2.0)
		if ahead >= 0 and behind >= 0:
			way += side * (_layer_at(ahead, spot + side * 2.0) - _layer_at(behind, spot - side * 2.0))
	return way.normalized() if way.length() > 0.0 else Vector2.RIGHT


func _layer_at(cell: int, spot: Vector2) -> float:
	return _blend(_layer, cell, (spot.x - _corner) / CELL - cell % _columns, (spot.y - _corner) / CELL - cell / _columns)


## The lines along which some layer comes out of the ground, as chains of points.
func _chains() -> Array[PackedVector2Array]:
	var spots: Dictionary[int, Vector2] = {}
	var beside: Dictionary[int, PackedInt32Array] = {}
	for row in _columns - 1:
		for column in _columns - 1:
			var cell := row * _columns + column
			if _near[cell] == 0:
				continue
			var corners: Array[int] = [cell, cell + 1, cell + _columns + 1, cell + _columns]
			var layer := roundf((_layer[corners[0]] + _layer[corners[2]]) * 0.5)
			var crossed := PackedInt32Array()
			for side in 4:
				var a := corners[side]
				var b := corners[(side + 1) % 4]
				var from := _layer[a] - layer
				var to := _layer[b] - layer
				if (from < 0.0) == (to < 0.0):
					continue
				var key := mini(a, b) * 2 + (0 if absi(a - b) == 1 else 1)
				crossed.append(key)
				var share := from / (from - to)
				spots[key] = Vector2(_corner + lerpf(a % _columns, b % _columns, share) * CELL, _corner + lerpf(a / _columns, b / _columns, share) * CELL)
			for pair in crossed.size() / 2:
				var a := crossed[pair * 2]
				var b := crossed[pair * 2 + 1]
				beside[a] = beside.get(a, PackedInt32Array()) + PackedInt32Array([b])
				beside[b] = beside.get(b, PackedInt32Array()) + PackedInt32Array([a])
	var result: Array[PackedVector2Array] = []
	var done: Dictionary[int, bool] = {}
	for round_trip in 2: # First the lines with ends, then the rings.
		for key: int in beside:
			if done.has(key) or (round_trip == 0 and beside[key].size() != 1):
				continue
			var chain := PackedVector2Array([spots[key]])
			done[key] = true
			var here := key
			while true:
				var next := -1
				for other in beside[here]:
					if not done.has(other):
						next = other
						break
				if next < 0:
					break
				done[next] = true
				chain.append(spots[next])
				here = next
			if round_trip == 1:
				chain.append(chain[0])
			result.append(chain)
	return result


## The same line with a point every `step` metres, without its corners.
static func _even(chain: PackedVector2Array, step: float) -> PackedVector2Array:
	var curve := Curve2D.new()
	for index in chain.size():
		var along := (chain[mini(index + 1, chain.size() - 1)] - chain[maxi(index - 1, 0)]) / 6.0
		curve.add_point(chain[index], -along, along)
	curve.bake_interval = step * 0.5
	var long := curve.get_baked_length()
	var result := PackedVector2Array()
	var count := maxi(roundi(long / step), 1)
	for index in count + 1:
		result.append(curve.sample_baked(long * index / count))
	return result


func _line_bench(bench: Bench) -> void:
	var line := Line.new()
	var count := ceili(TAU * bench.radius / 0.55)
	var begin := bench.way.angle()
	for index in count + 1:
		var way := Vector2.from_angle(begin + TAU * index / count)
		var from := way * bench.radius
		for nudge in 3:
			from += way * _bench_rim(bench, from)
		var tall := _bench_tall(bench, from)
		if tall > LOWEST * 0.75:
			line.points.append(bench.middle + from)
			line.uphill.append(-way)
			line.tall.append(tall)
	lines.append(line)


## The ways up past the ends of the longer cliffs, for `map_check` to walk.
func ways(land: MapLand) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	for bench in benches:
		var way := PackedVector3Array()
		for away: float in [bench.long + 1.0, bench.long * 0.7, bench.radius * 0.5, 0.0]:
			way.append(land.ground(bench.middle + bench.way * away) + Vector3.UP * 0.1)
		result.append(way)
	for line in lines:
		if result.size() > 14 or line.points.size() < 40:
			continue
		var last := line.points.size() - 1
		for end: int in [0, last]:
			var beyond := (line.points[end] - line.points[8 if end == 0 else last - 8]).normalized()
			var spot := line.points[end] + beyond * 5.5
			var up := line.uphill[end]
			var way := PackedVector3Array()
			var free := true
			for away: float in [-7.0, -3.0, 0.0, 3.0, 7.0]:
				var at := spot + up * away
				free = free and absf(from_rim(at)) > 1.2 and land.can_stand(at.x, at.y) and land.slope(at).y > 0.8
				way.append(land.ground(at) + Vector3.UP * 0.1)
			if free:
				result.append(way)
				break
	return result
