class_name LandForms
extends RefCounted
## Sudden shapes in the land, anywhere on a map: bluffs with a way up, steps on top of them, gorges, and spires of rock.
## Smooth noise can only roll. These have a flat top, a steep side and a clear edge, so a place gets a silhouette.
## `grow` finds places for them by rules; `add_bluff` and `add_gorge` put one where a map needs it.
## MapLand.settle adds them to the height of any map, so people, plants and the combat grid all agree. SlabRock dresses their sides.

const TURNS: int = 128 # Directions in which the outline of a bluff is stored.
const CELL: float = 12.0 # Metres. Heights are asked for millions of times, so each square of land knows its forms.
const RAMP: float = 2.7 # Metres of ramp for every metre of height: an easy walk.
const STEEPEST: float = 0.56 # How steeply a ramp may climb once the slope of the land below it is counted too.


class Form:
	var middle: Vector2
	var reach: float # Nothing changes farther from the middle than this.
	var rise: float # Metres up, or down for a gorge.
	var steep: float # Metres across which the side falls.
	var rims := PackedFloat32Array() # Bluffs: metres from the middle to the edge, in each direction.
	var way: Vector2 # Bluffs: where the ramp leads down. Gorges: along it.
	var ramp_wide: float
	var long: float # Gorges.
	var half_wide: float
	var bend: float

	func is_gorge() -> bool:
		return rise < 0.0

	func rim_at(angle: float) -> float:
		var at := fposmod(angle / TAU, 1.0) * TURNS
		var index := int(at)
		return lerpf(rims[index % TURNS], rims[(index + 1) % TURNS], at - index)

	## How far a gorge has come down, from 0 at its ends to 1.
	func depth_at(along: float) -> float:
		var ends := -rise * RAMP
		return smoothstep(0.0, ends, along) * smoothstep(0.0, ends, long - along)

	func center_at(along: float) -> float:
		return sin(along / long * TAU * 0.8) * bend

	func half_at(along: float) -> float:
		return half_wide * (1.0 + 0.16 * sin(along * 0.31 + bend) + 0.06 * sin(along * 0.83))

	## Metres inside the edge; negative outside.
	func inside(spot: Vector2) -> float:
		var from := spot - middle
		if is_gorge():
			var along := from.dot(way) + long * 0.5
			if along < 0.0 or along > long:
				return -INF
			return half_at(along) - absf(from.dot(way.orthogonal()) - center_at(along))
		return (rim_at(from.angle()) - from.length()) * 0.92

	## 1 on the ramp, 0 beside it.
	func on_ramp(spot: Vector2) -> float:
		if is_gorge():
			return 0.0
		var from := spot - middle
		if from.dot(way) < 0.0:
			return 0.0
		return 1.0 - smoothstep(ramp_wide * 0.5, ramp_wide * 0.5 + rise * 2.6, absf(from.dot(way.orthogonal())))

	## How much of the rise a place gets.
	func share(spot: Vector2) -> float:
		var deep := inside(spot)
		if is_gorge():
			if deep <= 0.0:
				return 0.0
			return smoothstep(0.0, steep, deep) * depth_at((spot - middle).dot(way) + long * 0.5)
		if deep >= 0.0:
			return 1.0
		var edge := smoothstep(-steep, 0.0, deep)
		var ramp := on_ramp(spot)
		if ramp > 0.0:
			var down := ((spot - middle).dot(way) - rim_at(way.angle())) / (rise * RAMP)
			edge = maxf(edge, clampf(1.0 - down, 0.0, 1.0) * ramp)
		return edge


## One line of cliff: its upper edge, which way the open air is, and whether it closes.
class Edge:
	var tops := PackedVector2Array()
	var out := PackedVector2Array()
	var closed: bool
	var steep: float
	var open := PackedByteArray() # 1 where a ramp comes up: nothing may stand there.
	var narrow: bool # The foot is a path between two walls.


var all: Array[Form] = []
var spires: Array[Vector3] = [] # x, z and height.
var steep: float = 1.1

var _random := RandomNumberGenerator.new()
var _box := Rect2()
var _near: Dictionary[Vector2i, Array] = {} # The forms that reach into each square of land.


func _init(form_seed: int, land_grid: float = 1.0) -> void:
	_random.seed = form_seed + 610
	steep = maxf(1.1, land_grid * 1.05)


# --- Questions MapLand asks ---

func raise(level: float, x: float, z: float) -> float:
	var spot := Vector2(x, z)
	if not _box.has_point(spot):
		return level
	var near: Array = _near.get(Vector2i(floori(x / CELL), floori(z / CELL)), [])
	for form: Form in near:
		if spot.distance_squared_to(form.middle) < form.reach * form.reach:
			level += form.rise * form.share(spot)
	return level


## Metres to the nearest steep side. INF far from any, and on ramps.
func from_rim(spot: Vector2) -> float:
	if not _box.has_point(spot):
		return INF
	var nearest := INF
	var near: Array = _near.get(Vector2i(floori(spot.x / CELL), floori(spot.y / CELL)), [])
	for form: Form in near:
		if spot.distance_squared_to(form.middle) > form.reach * form.reach or form.on_ramp(spot) > 0.6:
			continue
		var deep := form.inside(spot)
		if deep == -INF:
			continue
		var low := deep - form.steep if form.is_gorge() else -deep - form.steep
		var high := -deep if form.is_gorge() else deep
		nearest = minf(nearest, maxf(maxf(low, high), 0.0))
	return nearest


# --- Building ---

## A flat-topped rise. `toward` is where its ramp leads. Give a second one on top of it for a step.
func add_bluff(middle: Vector2, radius: float, rise: float, toward: Vector2, ramp_wide: float = 4.0) -> Form:
	var form := _bluff(middle, radius, rise, toward, ramp_wide)
	_keep(form)
	return form


## A cut in the land that people walk down into at both ends.
func add_gorge(from: Vector2, to: Vector2, wide: float, deep: float) -> Form:
	var form := _gorge(from, to, wide, deep)
	_keep(form)
	return form


## Finds places by rules. Bluffs like to be seen from the start and stand clear of water, paths, buildings and views;
## each one tall enough gets a step on top, away from its ramp, as a lookout. Gorges cut through open ground.
func grow(land: MapLand, start: Vector2, bluffs: int, high: float, gorges: int, spire_count: int) -> void:
	for count in bluffs:
		var best: Form = null
		var most := -INF
		var found := 0
		for attempt in 1400: # Where there is little room, they get smaller and lower.
			var middle := _somewhere(land)
			var radius := _random.randf_range(7.5, 14.0) * lerpf(1.0, 0.7, attempt / 1400.0)
			var toward := (start.lerp(land.tree_area.get_center(), _random.randf()) - middle).rotated(_random.randf_range(-0.6, 0.6)).normalized()
			if land.blocks_form(middle.x, middle.y) or not _is_open(land, middle, 0.86):
				continue
			var form := _bluff(middle, radius, high * _random.randf_range(0.8, 1.25) * lerpf(1.0, 0.65, attempt / 1400.0), toward, 3.0)
			if not _lead_down(land, form, toward) or not _suits(land, form, start):
				continue
			var worth := -absf(middle.distance_to(start) - 38.0) / 30.0 + radius / 14.0 + _random.randf() * 0.7
			if worth > most:
				most = worth
				best = form
			found += 1
			if found >= 14:
				break
		if best == null:
			break
		_keep(best)
		_clear_way(land, best)
		if best.rims[0] > 7.0 and _random.randf() < 0.75:
			var step := _bluff(best.middle - best.way * best.rims[0] * 0.34, best.rims[0] * 0.48, best.rise * _random.randf_range(0.55, 0.75), best.way.rotated(_random.randf_range(-0.5, 0.5)), 1.8)
			if _lead_down(land, step, step.way) and _ends_on(step, best):
				_keep(step)
				_clear_way(land, step)
	for count in gorges:
		for attempt in 700:
			var middle := _somewhere(land)
			var along := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(17.0, 30.0) * lerpf(1.0, 0.75, attempt / 700.0)
			var form := _gorge(middle - along, middle + along, steep * 2.0 + _random.randf_range(5.6, 7.6), high * _random.randf_range(0.65, 0.9))
			if _suits(land, form, start) and _is_level(land, form):
				_keep(form)
				_clear_way(land, form)
				break
	for attempt in 900:
		if spires.size() >= spire_count:
			break
		var spot := _somewhere(land)
		# Spires stand at the foot of something, never alone in the middle of a field.
		var near := from_rim(spot)
		if near < 1.0 or (near > 5.0 and land.edge_distance(spot.x, spot.y) < 0.74 and attempt < 700):
			continue
		if not _is_open(land, spot, 0.9) or spot.distance_to(start) < 16.0 or land.blocks_form(spot.x, spot.y):
			continue
		if spires.any(func(other: Vector3) -> bool: return Vector2(other.x, other.y).distance_to(spot) < 9.0):
			continue
		spires.append(Vector3(spot.x, spot.y, high * _random.randf_range(1.3, 2.4)))


## The lines of cliff to dress with rock.
func edges() -> Array[Edge]:
	var result: Array[Edge] = []
	for form in all:
		if form.is_gorge():
			for side: float in [-1.0, 1.0]:
				var edge := Edge.new()
				edge.steep = form.steep
				edge.narrow = true
				var along := 0.5
				while along < form.long - 0.5:
					var across := form.center_at(along) + side * form.half_at(along)
					edge.tops.append(form.middle + form.way * (along - form.long * 0.5) + form.way.orthogonal() * across)
					along += 0.5
				edge.open.resize(edge.tops.size())
				_face_air(edge, form.middle)
				result.append(edge)
			continue
		var edge := Edge.new()
		edge.steep = form.steep
		edge.closed = true
		var around := 0.0
		for rim in form.rims:
			around += rim * TAU / TURNS
		var count := maxi(int(around / 0.5), 12)
		for index in count + 1:
			var angle := index % count * TAU / count
			edge.tops.append(form.middle + Vector2.from_angle(angle) * form.rim_at(angle))
			edge.open.append(1 if form.on_ramp(edge.tops[-1]) > 0.35 else 0)
		_face_air(edge, form.middle, -1.0)
		result.append(edge)
	return result


## Walks that must be possible: up every ramp, and through every gorge.
func ways(land: MapLand) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	for form in all:
		var spots := PackedVector2Array()
		if form.is_gorge():
			for step in 13:
				var along := form.long * step / 12.0
				spots.append(form.middle + form.way * (along - form.long * 0.5) + form.way.orthogonal() * form.center_at(along))
		else:
			var rim := form.rim_at(form.way.angle())
			for away: float in [rim + form.rise * RAMP, rim + form.rise * RAMP * 0.5, rim, rim * 0.55]:
				spots.append(form.middle + form.way * away)
		var way := PackedVector3Array()
		for spot in spots:
			way.append(land.ground(spot) + Vector3.UP * 0.1)
		result.append(way)
	return result


## Whether the ramp of a step comes down on top of the bluff below it, not over its edge.
static func _ends_on(step: Form, below: Form) -> bool:
	var foot := step.middle + step.way * (step.rim_at(step.way.angle()) + step.rise * RAMP) - below.middle
	return foot.length() < below.rim_at(foot.angle()) - 1.2


## Turns a bluff's ramp to the side it is easiest to climb from, as near to `toward` as that allows. False if every side is too steep.
func _lead_down(land: MapLand, form: Form, toward: Vector2) -> bool:
	var long := form.rise * RAMP
	var top := land.height_at(form.middle.x, form.middle.y)
	var least := INF
	var found := form.way
	for turn in 10:
		var way := toward.normalized().rotated(turn * TAU / 10.0)
		var rim := form.middle + way * form.rim_at(way.angle())
		var foot := rim + way * long
		var half := rim + way * long * 0.5
		var levels: Array[float] = [land.height_at(rim.x, rim.y) + form.rise, land.height_at(half.x, half.y) + form.rise * 0.5, land.height_at(foot.x, foot.y)]
		var climb := maxf(absf(levels[0] - levels[1]), absf(levels[1] - levels[2])) / (long * 0.5)
		climb = maxf(climb, absf(top + form.rise - levels[0]) / rim.distance_to(form.middle))
		if climb > STEEPEST:
			continue
		var worth := climb - way.dot(toward.normalized()) * 0.25
		if worth < least:
			least = worth
			found = way
	form.way = found
	return least < INF


## Whether people can walk down into a gorge and out again: not on the side of a steep hill.
func _is_level(land: MapLand, form: Form) -> bool:
	var before := NAN
	for step in 13:
		var along := form.long * step / 12.0
		var spot := form.middle + form.way * (along - form.long * 0.5) + form.way.orthogonal() * form.center_at(along)
		var level := land.height_at(spot.x, spot.y) + form.rise * form.depth_at(along)
		if not is_nan(before) and absf(level - before) > form.long / 12.0 * STEEPEST:
			return false
		before = level
	return true


## Keeps trees and rocks off the way up a bluff, or along the bottom of a gorge.
func _clear_way(land: MapLand, form: Form) -> void:
	if form.is_gorge():
		var along := 0.0
		while along <= form.long:
			land.keep_clear(form.middle + form.way * (along - form.long * 0.5) + form.way.orthogonal() * form.center_at(along), 3.0, 0.6, 1.6, 3.0)
			along += 3.0
		return
	var rim := form.rim_at(form.way.angle())
	var away := rim * 0.4
	while away <= rim + form.rise * RAMP:
		land.keep_clear(form.middle + form.way * away, 3.4, 0.6, 1.8, 3.6)
		away += 3.0


func _bluff(middle: Vector2, radius: float, rise: float, toward: Vector2, ramp_wide: float) -> Form:
	var form := Form.new()
	form.middle = middle
	form.rise = rise
	form.steep = steep
	form.way = toward.normalized()
	form.ramp_wide = ramp_wide
	# A few great corners and small ones on them, as rock breaks, rather than a round hill.
	var corners: Array[Vector2] = []
	for corner in 7:
		corners.append(Vector2((corner + _random.randf_range(-0.3, 0.3)) * TAU / 7.0, _random.randf_range(0.76, 1.2)))
	var widest := 0.0
	for index in TURNS:
		var angle := index * TAU / TURNS
		var next := 0
		while next < corners.size() and corners[next].x < angle:
			next += 1
		var a := corners[(next + 6) % 7]
		var b := corners[next % 7]
		var way := Vector2.from_angle(angle)
		var from := Vector2.from_angle(a.x) * a.y
		var to := Vector2.from_angle(b.x) * b.y
		var side := (to - from).orthogonal()
		var rim := radius * from.dot(side) / way.dot(side) + sin(angle * 9.0 + middle.x) * 0.25 + sin(angle * 17.0 + middle.y) * 0.18
		form.rims.append(rim)
		widest = maxf(widest, rim)
	form.reach = widest + maxf(form.steep, rise * RAMP) + 4.0
	return form


func _gorge(from: Vector2, to: Vector2, wide: float, deep: float) -> Form:
	var form := Form.new()
	form.middle = (from + to) * 0.5
	form.way = (to - from).normalized()
	form.long = from.distance_to(to)
	form.half_wide = wide * 0.5
	form.rise = -minf(deep, form.long * 0.3 / RAMP)
	form.steep = steep
	form.bend = _random.randf_range(2.0, 4.5) * (1.0 if _random.randf() < 0.5 else -1.0)
	form.reach = form.long * 0.5 + wide + 6.0
	return form


func _keep(form: Form) -> void:
	all.append(form)
	var box := Rect2(form.middle, Vector2.ZERO).grow(form.reach)
	_box = box if all.size() == 1 else _box.merge(box)
	var from := Vector2i((box.position / CELL).floor())
	var to := Vector2i((box.end / CELL).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var cell := Rect2(Vector2(x, y) * CELL, Vector2.ONE * CELL)
			if form.middle.distance_to(form.middle.clamp(cell.position, cell.end)) < form.reach:
				_near.get_or_add(Vector2i(x, y), []).append(form)


## Which way each step of the line faces: across it, and away from `middle` or toward it.
func _face_air(edge: Edge, middle: Vector2, toward: float = 1.0) -> void:
	var count := edge.tops.size()
	for index in count:
		var before := edge.tops[index - 2 if index > 1 else (count - 3 + index if edge.closed else 0)]
		var after := edge.tops[index + 2 if index < count - 2 else (index + 3 - count if edge.closed else count - 1)]
		var out := (after - before).orthogonal().normalized()
		if toward < 0.0: # A bluff: away from its middle.
			out *= signf(out.dot(edge.tops[index] - middle))
		edge.out.append(out)
	if toward > 0.0 and count > 0: # The side of a gorge: toward the other side, the same for the whole line.
		var half := count / 2
		if edge.out[half].dot(middle - edge.tops[half]) < 0.0:
			for index in count:
				edge.out[index] = -edge.out[index]


func _somewhere(land: MapLand) -> Vector2:
	var area := land.tree_area
	return Vector2(_random.randf_range(area.position.x, area.end.x), _random.randf_range(area.position.y, area.end.y))


func _is_open(land: MapLand, spot: Vector2, edge: float) -> bool:
	return (land.edge_distance(spot.x, spot.y) < edge and land.from_drop(spot.x, spot.y) > 6.0 and land.from_water(spot.x, spot.y) > 7.5
			and not land.is_bare(spot) and land.is_clear(spot, MapLand.Growth.TREE))


## Whether a form fits here, with its ramp. A bluff may lean against the wall that ends the map, but its ramp may not.
func _suits(land: MapLand, form: Form, start: Vector2) -> bool:
	if land.blocks_form(form.middle.x, form.middle.y) or not _is_open(land, form.middle, 0.86):
		return false
	for other in all:
		if other.middle.distance_to(form.middle) < (other.reach + form.reach) * 0.62:
			return false
	var spots := PackedVector2Array()
	var edge := 0.84
	if form.is_gorge():
		var along := -3.0
		while along < form.long + 3.0:
			for side: float in [-1.4, -0.7, 0.0, 0.7, 1.4]:
				spots.append(form.middle + form.way * (along - form.long * 0.5) + form.way.orthogonal() * (form.center_at(clampf(along, 0.0, form.long)) + side * form.half_wide))
			along += 2.0
	else:
		edge = 0.95
		for turn in 24:
			var angle := turn * TAU / 24.0
			for share: float in [0.35, 0.7, 1.0]:
				spots.append(form.middle + Vector2.from_angle(angle) * (form.rim_at(angle) + form.steep + 1.0) * share)
		var rim := form.rim_at(form.way.angle())
		for step in 7:
			for side: float in [-5.0, 0.0, 5.0]:
				var spot := form.middle + form.way * (rim + form.rise * RAMP * step / 5.0) + form.way.orthogonal() * side
				if land.edge_distance(spot.x, spot.y) > 0.84:
					return false
				spots.append(spot)
	for spot in spots:
		if spot.distance_to(start) < 11.0 or not _is_open(land, spot, edge):
			return false
	return true
