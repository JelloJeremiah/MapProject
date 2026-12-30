class_name SiteWork
extends RefCounted
## The digging and filling under a settlement. Lanes, the square, doorways and houses first say what ground they need: some
## places an exact height, others only a lowest and a highest. Then the whole hillside gives way between them until it rests,
## like a sheet laid over all of it, and returns to the untouched land some metres away. So nothing has an edge of its own.
## Where the hill is cut too deep for a bank, a `Wall` parts the ground: it steps there, and MapLinks builds the wall in the step.
## Settlement makes one in `grow`. Every number here is a height above or below the untouched land.

const STEP: float = 0.5 ## Metres between points, the same as those of the drawn ground (`MapLand.fine`).
const REACH: float = 5.0 ## About how many metres a cut or a fill needs to melt into the hill.
const ROUNDS: int = 36
const BEYOND: float = 14.0


## A line where the ground steps. `crest` is the height of the ground behind it, once for every STEP along the way.
class Wall:
	var points: PackedVector2Array
	var crest: PackedFloat32Array

	func crest_at(spot: Vector2) -> float:
		var gone := 0.0
		var near := INF
		var place := 0.0
		for index in points.size() - 1:
			var foot := Geometry2D.get_closest_point_to_segment(spot, points[index], points[index + 1])
			if foot.distance_to(spot) < near:
				near = foot.distance_to(spot)
				place = gone + foot.distance_to(points[index])
			gone += points[index].distance_to(points[index + 1])
		place = clampf(place / STEP, 0.0, crest.size() - 1.0)
		return lerpf(crest[int(place)], crest[mini(int(place) + 1, crest.size() - 1)], fmod(place, 1.0))


var walls: Array[Wall] = []

var _land: MapLand
var _corner: Vector2i
var _size: Vector2i
var _natural: PackedFloat32Array
var _moved: PackedFloat32Array
var _low: PackedFloat32Array
var _high: PackedFloat32Array
var _near: PackedFloat32Array # How deep inside a lane a point lies, so that the nearest lane decides.
var _parted: PackedByteArray # 1: nothing passes to the next point in x, 2: in y.


func _init(land: MapLand, area: Rect2) -> void:
	_land = land
	area = area.grow(BEYOND).intersection(Rect2(-land.size_x * 0.5, -land.size_z * 0.5, land.size_x, land.size_z))
	_corner = Vector2i((area.position / STEP).ceil())
	_size = Vector2i((area.end / STEP).floor()) - _corner + Vector2i.ONE
	var count := _size.x * _size.y
	_natural.resize(count)
	_moved.resize(count)
	_near.resize(count)
	_near.fill(INF)
	_low.resize(count)
	_low.fill(-INF)
	_high.resize(count)
	_high.fill(INF)
	_parted.resize(count)
	for index in count:
		var spot := _spot(index)
		_natural[index] = land.height_at(spot.x, spot.y)
		var column := index % _size.x
		var row := index / _size.x
		var is_rim := column == 0 or row == 0 or column == _size.x - 1 or row == _size.y - 1
		if is_rim or land.from_drop(spot.x, spot.y) < 2.0 or (land.has_water(spot.y) and land.from_water(spot.x, spot.y) < 3.6):
			_low[index] = 0.0
			_high[index] = 0.0
			_near[index] = -INF


## The land it covers.
func area() -> Rect2:
	return Rect2(Vector2(_corner) * STEP, Vector2(_size - Vector2i.ONE) * STEP)


func natural(spot: Vector2) -> float:
	return _between(_natural, spot)


# --- What is needed ---

## A stretch of lane, level from side to side.
func lay_way(from: Vector2, to: Vector2, rise_from: float, rise_to: float, wide: float) -> void:
	var way := to - from
	for index in _around(Rect2(from, Vector2.ZERO).expand(to).grow(wide * 0.5)):
		var spot := _spot(index)
		var along := clampf((spot - from).dot(way) / maxf(way.length_squared(), 0.001), 0.0, 1.0)
		var away := spot.distance_to(from + way * along) - wide * 0.5
		if away < 0.0 and away < _near[index]:
			_near[index] = away
			_fix(index, lerpf(rise_from, rise_to, along))


## A round place whose height `level` gives for any spot on it.
func lay_round(middle: Vector2, radius: float, level: Callable) -> void:
	for index in _around(Rect2(middle, Vector2.ZERO).grow(radius)):
		if _spot(index).distance_to(middle) < radius and _near[index] > -INF:
			_near[index] = -100.0
			_fix(index, level.call(_spot(index)))


## The ground under and around a house: never above `level`, and never more than `deep` below it. Lanes go first.
func lay_floor(plot: Settlement.Plot, more: float, level: float, deep: float) -> void:
	for index in _around(_box(plot.corners(more))):
		if _near[index] < 0.0 or not _is_in(plot, _spot(index), more):
			continue
		_high[index] = minf(_high[index], level - _natural[index])
		_low[index] = minf(level - deep - _natural[index] if _low[index] == -INF else _low[index], _high[index])


## Parts the ground along a wall. Behind it the ground stays below `most`.
func part(line: PackedVector2Array, plot: Settlement.Plot, more: float, most: float) -> void:
	var wall := Wall.new()
	wall.points = line
	walls.append(wall)
	for step in line.size() - 1:
		for index in _around(Rect2(line[step], Vector2.ZERO).expand(line[step + 1]).grow(1.2)):
			var spot := _spot(index)
			if index % _size.x < _size.x - 1 and Geometry2D.segment_intersects_segment(spot, spot + Vector2(STEP, 0.0), line[step], line[step + 1]) != null:
				_parted[index] |= 1
			if index / _size.x < _size.y - 1 and Geometry2D.segment_intersects_segment(spot, spot + Vector2(0.0, STEP), line[step], line[step + 1]) != null:
				_parted[index] |= 2
			if _near[index] > 0.0 and not _is_in(plot, spot, more):
				_high[index] = maxf(minf(_high[index], most - _natural[index]), _low[index])


# --- Letting it rest ---

func rest() -> void:
	var count := _moved.size()
	var wide := _size.x
	var give := 1.0 / (1.0 + STEP * STEP / (4.0 * REACH * REACH))
	var free := PackedInt32Array()
	for index in count:
		if _low[index] < _high[index]:
			free.append(index)
		else:
			_moved[index] = _low[index]
	for turn in ROUNDS:
		var haste := 1.75 if turn < ROUNDS - 6 else 1.0 # Hurry at first, then settle.
		for index in free:
			var sum := 0.0
			var ways := 0
			var parted := _parted[index]
			if not parted & 1:
				sum += _moved[index + 1]
				ways += 1
			if not parted & 2:
				sum += _moved[index + wide]
				ways += 1
			if not _parted[index - 1] & 1:
				sum += _moved[index - 1]
				ways += 1
			if not _parted[index - wide] & 2:
				sum += _moved[index - wide]
				ways += 1
			if ways > 0:
				var here := _moved[index]
				_moved[index] = clampf(here + (sum / ways * give - here) * haste, _low[index], _high[index])
	for wall in walls:
		_find_crest(wall)


func moved_at(x: float, z: float) -> float:
	return _between(_moved, Vector2(x, z))


func _find_crest(wall: Wall) -> void:
	for step in wall.points.size() - 1:
		var from := wall.points[step]
		var to := wall.points[step + 1]
		var side := from.direction_to(to).orthogonal()
		var count := maxi(roundi(from.distance_to(to) / STEP), 1)
		for index in count + (1 if step == wall.points.size() - 2 else 0):
			var spot := from.lerp(to, index / float(count))
			var top := -INF
			for out: float in [-0.8, 0.8]:
				var there := spot + side * out
				top = maxf(top, natural(there) + moved_at(there.x, there.y))
			wall.crest.append(top)
	for turn in 6: # A wall has one calm line on top, whatever the ground behind it does.
		var before := wall.crest.duplicate()
		for index in range(1, before.size() - 1):
			wall.crest[index] = maxf((before[index - 1] + before[index] * 2.0 + before[index + 1]) * 0.25, before[index] - 0.04)


# --- Helpers ---

func _fix(index: int, height: float) -> void:
	_low[index] = height - _natural[index]
	_high[index] = _low[index]


func _spot(index: int) -> Vector2:
	return Vector2(_corner.x + index % _size.x, _corner.y + index / _size.x) * STEP


func _is_in(plot: Settlement.Plot, spot: Vector2, more: float) -> bool:
	return Rect2(plot.size * -0.5, plot.size).grow(more).has_point(plot.into(spot))


func _box(corners: PackedVector2Array) -> Rect2:
	var box := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		box = box.expand(corner)
	return box


func _around(box: Rect2) -> PackedInt32Array:
	var from := (Vector2i((box.position / STEP).floor()) - _corner).clamp(Vector2i.ZERO, _size - Vector2i.ONE)
	var to := (Vector2i((box.end / STEP).ceil()) - _corner).clamp(Vector2i.ZERO, _size - Vector2i.ONE)
	var found := PackedInt32Array()
	for row in range(from.y, to.y + 1):
		for column in range(from.x, to.x + 1):
			found.append(row * _size.x + column)
	return found


func _between(values: PackedFloat32Array, spot: Vector2) -> float:
	var x := spot.x / STEP - _corner.x
	var y := spot.y / STEP - _corner.y
	if x < 0.0 or y < 0.0 or x >= _size.x - 1 or y >= _size.y - 1:
		return 0.0
	var index := int(y) * _size.x + int(x)
	x -= floorf(x)
	y -= floorf(y)
	return lerpf(lerpf(values[index], values[index + 1], x), lerpf(values[index + _size.x], values[index + _size.x + 1], x), y)
