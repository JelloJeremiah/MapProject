class_name Settlement
extends RefCounted
## Grows a village, hamlet or street the way real ones grow, instead of from a list of places.
## It begins with a reason (`heart`: a harbor, a well, a crossing). Feet wear lanes from there to wherever people must go,
## bending along the slope. Households then settle one after another, oldest first, each where its own wishes are met best
## among what is left, so the important ones get the good spots and the latecomers squeeze in.
## A land makes one at the end of `_init`, calls `grow`, and passes its ground through `shape`:
## see tests/places/hillfold/hillfold_land.gd.

const CELL: float = 8.0
const STEEP: float = 0.26 ## Lanes steeper than this get steps.
const MARGIN: float = 0.45 ## Level ground around a house.
const MELT: float = 1.1 ## Metres over which that melts into the hill.
const LANE_MELT: float = 1.6
const TOLD: Array[String] = ["heart", "water", "high", "view", "crowd", "lane"]


## A way people walk. `rises` holds the height of each point.
class Lane:
	var title: String
	var wide: float
	var points: PackedVector2Array
	var rises: PackedFloat32Array

	func length() -> float:
		var sum := 0.0
		for index in points.size() - 1:
			sum += points[index].distance_to(points[index + 1])
		return sum


## Where one household lives. `why` says what it adds to the story of the place.
class Plot:
	var title: String
	var model: String = "" ## In a style with a `town`: which of its houses stands here. The plot has its size.
	var why: String
	var size: Vector2
	var wishes: Dictionary
	var spot := Vector2.INF
	var turn: float = 0.0 ## Degrees, as for `buildings.add`: 0 faces south, 90 east.
	var level: float = 0.0
	var wealth: float = NAN ## From 0 to 1. Unless told, those who settled first have most.
	var purpose: BuildStyle.Purpose = BuildStyle.Purpose.HOME
	var beside: String = "" ## The house it shares a wall with.
	var joined: Array[int] = [] ## Sides that touch a neighbor, as MapBuilding.Wall.
	var yard := Rect2() ## Free ground behind the house, in the house's own metres (y toward the front). Empty if none.

	## A place in the house's own metres, on the map.
	func out(at: Vector2) -> Vector2:
		return spot + at.rotated(-deg_to_rad(turn))

	func into(place: Vector2) -> Vector2:
		return (place - spot).rotated(deg_to_rad(turn))

	func front() -> Vector2:
		return Vector2(0.0, 1.0).rotated(-deg_to_rad(turn))

	func corners(more: float = 0.0) -> PackedVector2Array:
		return box(Rect2(size * -0.5, size).grow(more))

	func box(area: Rect2) -> PackedVector2Array:
		return [out(area.position), out(Vector2(area.end.x, area.position.y)), out(area.end), out(Vector2(area.position.x, area.end.y))]

	## The three outer sides of the yard, for a fence or wall.
	func yard_line() -> PackedVector2Array:
		return [out(Vector2(yard.position.x, yard.end.y)), out(yard.position), out(Vector2(yard.end.x, yard.position.y)), out(yard.end)]


class Router extends AStarGrid2D:
	var town: Settlement
	var heights: Dictionary[Vector2i, Vector3] = {} # Height, 1 on water, 1 where there is a lane.

	func look(at: Vector2i) -> Vector3:
		if not heights.has(at):
			var spot := get_point_position(at)
			heights[at] = Vector3(town.land.height_at(spot.x, spot.y), 1.0 if town.is_wet(spot) else 0.0, 1.0 if town.near_lane(spot, 1.2) else 0.0)
		return heights[at]

	func _compute_cost(from: Vector2i, to: Vector2i) -> float:
		var a := look(from)
		var b := look(to)
		var long := get_point_position(from).distance_to(get_point_position(to))
		var grade := absf(a.x - b.x) / long if a.y + b.y == 0.0 else 0.0
		var cost := long * (1.0 + grade * grade / 0.012 + (b.y * 7.0))
		var spot := get_point_position(to)
		cost *= 1.0 + 1.1 * absf(town.land.detail_noise(spot.x * 2.2 + 31.0, spot.y * 2.2)) # Nobody treads a ruled line.
		return cost * (0.62 if a.z + b.z == 2.0 else 1.0)

	func _estimate_cost(from: Vector2i, to: Vector2i) -> float:
		return get_point_position(from).distance_to(get_point_position(to)) * 0.62


var land: MapLand
## Why the place exists. People meet here, and the oldest households live near it.
var heart: Vector2
## What people like to look at, for households that wish for a `view`.
var sight: Vector2
var lanes: Array[Lane] = []
var plots: Array[Plot] = []
## Places where a scene, shrine or the like tells something, so that a lane there is not empty. Scenes add themselves.
var told: Array[Vector2] = []

var _random := RandomNumberGenerator.new()
var _open: Array[Vector3] = [] # x, z and radius.
var _views: Array[Array] = [] # From, to, width.
var _router: Router
var _shapes: Dictionary[Vector2i, Array] = {} # What changes the ground, by square.
var _is_grown: bool = false


## How people build here. GameMap sets it before the land is made, so that plots fit the houses of the style.
static var style: BuildStyle

## The radius of the open square around `heart`, or 0.
var square: float = 0.0

var _models: Dictionary[String, int] = {}


func _init(on: MapLand, middle: Vector2, growth_seed: int) -> void:
	land = on
	heart = middle
	sight = middle
	_random.seed = growth_seed


# --- Saying what is there ---

## A way from one place to another. It finds its own course: around steep ground, along lanes that are already there, and
## straight over water where it must (see `crossings`). Lay the most important first, and leave no gaps between lanes.
func add_lane(title: String, from: Vector2, to: Vector2, wide: float = 2.4) -> Lane:
	if _router == null:
		_router = Router.new()
		_router.town = self
		var cells := Vector2i(land.size_x, land.size_z) / 4
		_router.region = Rect2i(cells * -1, cells * 2)
		_router.cell_size = Vector2(2.0, 2.0)
		_router.update()
		for x in range(-cells.x, cells.x):
			for y in range(-cells.y, cells.y):
				if land.edge_distance(x * 2.0, y * 2.0) > 0.88 or land.from_drop(x * 2.0, y * 2.0) < 3.0:
					_router.set_point_solid(Vector2i(x, y))
	var lane := Lane.new()
	lane.title = title
	lane.wide = wide
	var course := _router.get_point_path(Vector2i((from / 2.0).round()), Vector2i((to / 2.0).round()))
	if course.is_empty():
		push_error("The lane %s finds no way from %.0v to %.0v; both must lie inside the map's edge" % [title, from, to])
		course = [from, to]
	var points := PackedVector2Array([from])
	for index in range(2, course.size() - 2, 3):
		points.append(course[index])
	points.append(to)
	for round_off in 3:
		var softer := PackedVector2Array([points[0]])
		for index in points.size() - 1:
			softer.append(points[index].lerp(points[index + 1], 0.25))
			softer.append(points[index].lerp(points[index + 1], 0.75))
		softer.append(points[-1])
		points = softer
	lane.points = _even(points, 1.5)
	lanes.append(lane)
	_router.heights.clear()
	return lane


## Ground nobody builds on, such as a square.
func keep_open(spot: Vector2, radius: float) -> void:
	_open.append(Vector3(spot.x, spot.y, radius))
	if spot.distance_to(heart) < 1.0:
		square = radius


## Keeps a view free of houses: what somebody standing at `from` should see at `to`. Trees ask `in_view`.
func keep_view(from: Vector2, to: Vector2, wide: float = 6.0) -> void:
	_views.append([from, to, wide])


## A household. Those named first settle first. Wishes go from -1 (hates it) to 1 (longs for it):
## `heart` near the middle, `water` near water, `high` on high ground, `view` looking at `sight`, `crowd` close to others,
## `lane` right at the lane. `wealth` from 0 to 1 and `purpose` ("shop", "inn", "works", "store" or "hall") say what the house looks
## like in the style of the place. `beside`: the title of a house to share a wall with. `on`: the title of its lane.
func want(title: String, why: String, size: Vector2, wishes: Dictionary = {}) -> void:
	for wish: String in wishes:
		if wish not in TOLD + ["beside", "on", "wealth", "purpose"]:
			push_error("%s wishes for `%s`, which a settlement does not know" % [title, wish])
	var plot := Plot.new()
	plot.title = title
	plot.why = why
	plot.size = size
	plot.wishes = wishes
	plot.wealth = wishes.get("wealth", NAN)
	var purposes := BuildStyle.Purpose.keys()
	var purpose := purposes.find(String(wishes.get("purpose", "home")).to_upper())
	if purpose < 0:
		push_error("%s has the purpose `%s`; there are: %s" % [title, wishes.purpose, ", ".join(purposes).to_lower()])
	plot.purpose = maxi(purpose, 0) as BuildStyle.Purpose
	plots.append(plot)


## A building whose place is already certain, such as a ruin on a hilltop.
func set_down(title: String, why: String, spot: Vector2, turn: float, size: Vector2) -> void:
	want(title, why, size)
	plots[-1].spot = spot
	plots[-1].turn = turn


# --- Growing ---

func grow() -> void:
	for index in plots.size():
		if is_nan(plots[index].wealth):
			plots[index].wealth = lerpf(0.85, 0.15, index / maxf(plots.size() - 1, 1.0))
	for lane in lanes:
		_find_rises(lane)
	if _has_town():
		for plot in plots:
			_fit_model(plot, Vector2.ZERO if plot.spot == Vector2.INF else plot.size)
	for plot in plots:
		if plot.spot == Vector2.INF:
			_settle(plot)
			while plot.spot == Vector2.INF and _has_town() and _take_smaller(plot):
				_settle(plot)
		plot.level = _level_for(plot)
	for index in range(plots.size() - 1, -1, -1):
		if plots[index].spot == Vector2.INF:
			push_error("No room for %s; make it smaller, or add a lane" % plots[index].title)
			plots.remove_at(index)
	for plot in plots:
		_find_yard(plot)
	for lane in lanes:
		_lay(lane)
	if _is_paved():
		_pave()
	for plot in plots:
		_note(plot, plot.corners(MARGIN + MELT))
	_is_grown = true


## The ground with lanes and level places for houses worked into it. Call it in `height_at`, before walls and drops.
func shape(level: float, x: float, z: float) -> float:
	if not _is_grown:
		return level
	var here: Array = _shapes.get(Vector2i(floori(x / CELL), floori(z / CELL)), [])
	if here.is_empty():
		return level
	var spot := Vector2(x, z)
	var most := 0.0
	var sum := 0.0
	var share := 0.0
	var pad := 0.0
	var pad_level := 0.0
	for thing: Array in here:
		if thing.size() == 5: # A piece of lane: two ends, two heights and its width.
			var way: Vector2 = thing[1] - thing[0]
			var along := clampf((spot - thing[0]).dot(way) / way.length_squared(), 0.0, 1.0)
			var away := spot.distance_to(thing[0] + way * along)
			var pull := 1.0 - smoothstep(thing[4] * 0.5, thing[4] * 0.5 + LANE_MELT, away)
			if pull > 0.0:
				most = maxf(most, pull)
				share += pull * pull
				sum += lerpf(thing[2], thing[3], along) * pull * pull
		else:
			var plot: Plot = thing[0]
			var beyond := plot.into(spot).abs() - plot.size * 0.5 - Vector2.ONE * MARGIN
			var pull := 1.0 - smoothstep(0.0, MELT, beyond.max(Vector2.ZERO).length())
			if pull > pad:
				pad = pull
				pad_level = plot.level
	if share > 0.0:
		level = lerpf(level, sum / share, most)
	return lerpf(level, pad_level, pad)


# --- Asking about it ---

func plot(title: String) -> Plot:
	for one in plots:
		if one.title == title:
			return one
	push_error("The settlement has no plot called " + title)
	return null


## How far the ground rises within `reach` metres behind a house: above 2.5 there is room for a back door upstairs
## (`MapBuilding.add_landing`).
func hill_behind(one: Plot, reach: float = 6.0) -> float:
	var spot := one.out(Vector2(0.0, -one.size.y * 0.5 - reach))
	return land.height_at(spot.x, spot.y) - one.level


## The lane of that name.
func lane(title: String) -> Lane:
	for one in lanes:
		if one.title == title:
			return one
	push_error("The settlement has no lane called " + title)
	return null


func is_wet(spot: Vector2) -> bool:
	return land.has_water(spot.y) and land.from_water(spot.x, spot.y) < 3.4


func near_lane(spot: Vector2, more: float) -> bool:
	return from_lanes(spot) < more


## Metres from the edge of the nearest lane, negative on it.
func from_lanes(spot: Vector2) -> float:
	var near := INF
	for lane in lanes:
		near = minf(near, from_lane(lane, spot))
	return near


func from_lane(lane: Lane, spot: Vector2) -> float:
	var near := INF
	for index in range(0, lane.points.size() - 1, 2): # Every other point is near enough: they lie 1.5 m apart.
		var to := lane.points[mini(index + 2, lane.points.size() - 1)]
		near = minf(near, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, lane.points[index], to)) - lane.wide * 0.5)
	return near


## For `blocks_view`: whether a spot lies in a view that must stay free, or among the houses.
func in_view(spot: Vector2) -> bool:
	for view: Array in _views:
		if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, view[0], view[1])) < view[2]:
			return true
	return false


## Where lanes meet water: pairs of dry ends, for bridges.
func crossings() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for lane in lanes:
		var begun := -1
		for index in lane.points.size():
			if is_wet(lane.points[index]):
				if begun < 0:
					begun = maxi(index - 1, 0)
			elif begun >= 0:
				var pair := PackedVector2Array([lane.points[begun], lane.points[index]])
				var twice := found.any(func(other: PackedVector2Array) -> bool:
					return other[0].lerp(other[1], 0.5).distance_to(pair[0].lerp(pair[1], 0.5)) < 6.0)
				if not twice:
					found.append(pair)
				begun = -1
	return found


## Stretches of lane too steep to walk without steps.
func climbs() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for lane in lanes:
		var run := PackedVector2Array()
		for index in lane.points.size() - 1:
			var grade := absf(lane.rises[index + 1] - lane.rises[index]) / lane.points[index].distance_to(lane.points[index + 1])
			if grade > STEEP and not is_wet(lane.points[index]):
				if run.is_empty():
					run.append(lane.points[index])
				run.append(lane.points[index + 1])
			elif run.size() > 0:
				if run.size() > 2:
					found.append(run)
				run = PackedVector2Array()
		if run.size() > 2:
			found.append(run)
	return found


## Edges of house plots where the hill stands at least `least` metres higher or lower: lines for retaining walls.
func terraces(least: float = 0.8) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for one in plots:
		var corners := one.corners(MARGIN + MELT * 0.5)
		for side in 4:
			if side == 2: # The front stays open for the door.
				continue
			var from := corners[side]
			var to := corners[(side + 1) % 4]
			var out := (to - from).orthogonal().normalized() * (MELT * 0.5 + 0.5)
			if (from + out).distance_to(one.spot) < from.distance_to(one.spot):
				out = -out
			var run := PackedVector2Array()
			var steps := maxi(roundi(from.distance_to(to)), 1)
			for step in steps + 1:
				var spot := from.lerp(to, step / float(steps))
				var beyond := land.height_at(spot.x + out.x, spot.y + out.y)
				var is_free := from_lanes(spot) > 0.5 and not is_wet(spot) and not _in_a_house(spot, 0.3)
				if is_free and absf(beyond - one.level) > least:
					run.append(spot)
				elif run.size() > 0:
					if run.size() > 2:
						found.append(run)
					run = PackedVector2Array()
			if run.size() > 2:
				found.append(run)
	return found


# --- Styles whose houses are whole models ---

static func _has_town() -> bool:
	return style != null and style.town != ""


static func _is_paved() -> bool:
	return style != null and style.paving >= 0


## Gives a household the house that suits it, and its plot the size of that house.
func _fit_model(one: Plot, room: Vector2) -> void:
	one.model = TownModels.choose(style.town, one.purpose, one.wealth, room, _models, _random.randf())
	_models[one.model] = _models.get(one.model, 0) + 1
	one.size = TownModels.box_of(style.town, one.model).size


## Whoever finds no room builds smaller. False if there is nothing smaller.
func _take_smaller(one: Plot) -> bool:
	var before := one.model
	var area := one.size.x * one.size.y
	_models[before] -= 1
	_fit_model(one, one.size - Vector2.ONE * 0.05)
	return one.size.x * one.size.y < area - 0.01


## The square, and a way from every door to its lane.
func _pave() -> void:
	if square > 0.0:
		land.keep_bare(heart, square + 0.2)
	for one in plots:
		var from := one.out(Vector2(0.0, one.size.y * 0.5))
		var to := from
		var near := 9.0
		for lane in lanes:
			for spot in lane.points:
				if spot.distance_to(from) < near:
					near = spot.distance_to(from)
					to = spot
		if near < 9.0:
			land.pave([from, to], 2.4)


# --- How it works that out ---

func _even(points: PackedVector2Array, step: float) -> PackedVector2Array:
	var even := PackedVector2Array([points[0]])
	var left := step
	for index in points.size() - 1:
		var at := points[index]
		while at.distance_to(points[index + 1]) >= left:
			at = at.move_toward(points[index + 1], left)
			even.append(at)
			left = step
		left -= at.distance_to(points[index + 1])
	if even[-1].distance_to(points[-1]) < step * 0.5 and even.size() > 1:
		even[-1] = points[-1]
	else:
		even.append(points[-1])
	return even


func _find_rises(lane: Lane) -> void:
	var raw := PackedFloat32Array()
	for spot in lane.points:
		raw.append(land.height_at(spot.x, spot.y))
	lane.rises.clear()
	for index in raw.size():
		var sum := 0.0
		var count := 0
		for near in range(maxi(index - 2, 0), mini(index + 3, raw.size())):
			sum += raw[near]
			count += 1
		lane.rises.append(sum / count)


func _lay(lane: Lane) -> void:
	var run := PackedVector2Array()
	for index in lane.points.size():
		var spot := lane.points[index]
		var is_wet_here := is_wet(spot)
		if not is_wet_here:
			run.append(spot)
		if is_wet_here or index == lane.points.size() - 1:
			if run.size() > 1:
				if _is_paved():
					land.pave(run, lane.wide)
				else:
					land.wear_path(run, lane.wide)
			run = PackedVector2Array()
		if index > 0 and land.from_water(spot.x, spot.y) > 7.0 and land.from_water(lane.points[index - 1].x, lane.points[index - 1].y) > 7.0:
			var before := lane.points[index - 1]
			_note_box([before, spot, lane.rises[index - 1], lane.rises[index], lane.wide], Rect2(before, Vector2.ZERO).expand(spot).grow(lane.wide * 0.5 + LANE_MELT))


func _note(plot_here: Plot, corners: PackedVector2Array) -> void:
	var box := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		box = box.expand(corner)
	_note_box([plot_here], box)


func _note_box(thing: Array, box: Rect2) -> void:
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			(_shapes.get_or_add(Vector2i(x, y), []) as Array).append(thing)


## The ground floor lies as near to the lane at its door as the hill allows.
func _level_for(one: Plot) -> float:
	var sum := 0.0
	for corner in one.corners():
		sum += land.height_at(corner.x, corner.y) * 0.25
	var door := one.out(Vector2(0.0, one.size.y * 0.5 + 1.0))
	var near := INF
	var lane_level := sum
	for lane in lanes:
		for index in lane.points.size():
			var away := lane.points[index].distance_to(door)
			if away < minf(near, 6.0):
				near = away
				lane_level = lane.rises[index]
	return clampf(lane_level + 0.05, sum - 1.6, sum + 1.0)


## Nobody is sent away: whoever finds no room where they wished tries again farther from the lane, then at any lane.
func _settle(one: Plot) -> void:
	for attempt in 3:
		_seek(one, attempt)
		if one.spot != Vector2.INF:
			return


func _seek(one: Plot, attempt: int) -> void:
	var tries: Array[Array] = [] # Score, spot, turn and joined side.
	if one.wishes.has("beside") and attempt == 0:

		var host := plot(one.wishes.beside)
		if host == null or host.spot == Vector2.INF:
			push_error("%s wants to stand beside %s, which must be named before it" % [one.title, one.wishes.beside])
			return
		for side: float in [-1.0, 1.0]:
			for back: float in [0.0, 0.5, -0.5]: # Fronts in one row are seldom quite in line.
				var at := Vector2(side * ((host.size.x + one.size.x) * 0.5 + (0.35 if _has_town() else 0.0)), (host.size.y - one.size.y) * 0.5 + back)
				var wall := 3 if side > 0.0 else 2 # MapBuilding.Wall.RIGHT or LEFT of the host.
				tries.append([_worth(one, host.out(at), host.turn) + _random.randf() * 0.3, host.out(at), host.turn, wall])
	else:
		for lane in lanes:
			if attempt < 2 and one.wishes.get("on", lane.title) != lane.title:
				continue
			for index in range(1, lane.points.size() - 1):
				var along := (lane.points[index + 1] - lane.points[index - 1]).normalized()
				for side: float in [-1.0, 1.0]:
					var out := along.orthogonal() * side
					var setback := _random.randf_range(0.7, 3.4) if one.wishes.get("lane", 0.4) < 0.7 else _random.randf_range(0.6, 1.0)
					setback += _random.randf() * 3.0 * attempt
					var spot := lane.points[index] + out * (lane.wide * 0.5 + setback + one.size.y * 0.5)
					var turn := rad_to_deg(atan2(-out.x, -out.y)) + _random.randf_range(-6.0, 6.0)
					tries.append([_worth(one, spot, turn) - setback * 0.05 * float(one.wishes.get("lane", 0.4)), spot, turn, -1])
	tries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for place in tries:
		if place[0] == -INF:
			break
		one.spot = place[1]
		one.turn = place[2]
		if _is_free(one):
			if place[3] >= 0 and not _has_town(): # Whole models have windows on every side, and only stand close.
				var host := plot(one.wishes.beside)
				one.beside = host.title
				host.joined.append(place[3])
				one.joined.append(5 - int(place[3]))
			return
	one.spot = Vector2.INF


## How well a place meets a household's wishes.
func _worth(one: Plot, spot: Vector2, turn: float) -> float:
	var reach := one.size.length() * 0.5
	if land.edge_distance(spot.x, spot.y) > 0.84 or land.from_drop(spot.x, spot.y) < reach + 3.0:
		return -INF
	var water := land.from_water(spot.x, spot.y) if land.has_water(spot.y) else 60.0
	if water < reach + 3.0:
		return -INF
	var wishes := one.wishes
	var middle := land.height_at(spot.x, spot.y)
	var worth := _random.randf() * 0.25
	worth += float(wishes.get("heart", 0.2)) * (1.0 - spot.distance_to(heart) / 26.0)
	worth += float(wishes.get("water", 0.0)) * (1.0 - minf(water, 40.0) / 20.0)
	worth += float(wishes.get("high", 0.0)) * (middle - land.height_at(heart.x, heart.y)) / 5.0
	var front := Vector2(0.0, 1.0).rotated(-deg_to_rad(turn))
	worth += float(wishes.get("view", 0.0)) * front.dot((sight - spot).normalized())
	# Digging a house into a steep hill is work.
	var fall := 0.0
	for way: Vector2 in [front, -front, front.orthogonal(), -front.orthogonal()]:
		fall = maxf(fall, absf(land.height_at(spot.x + way.x * reach, spot.y + way.y * reach) - middle))
	worth -= maxf(fall - 1.2, 0.0) * 0.6
	var gap := INF
	for other in plots:
		if other.spot == Vector2.INF or other == one:
			continue
		var away := spot.distance_to(other.spot)
		gap = minf(gap, away - (one.size.x + other.size.x) * 0.5)
		if away < 26.0 and other.title != wishes.get("beside", ""):
			# Two that face the same way on the same line begin a row. People avoid it, and so does the eye.
			var same_way := absf(wrapf(turn - other.turn, -90.0, 90.0)) < 8.0
			if same_way and absf(other.into(spot).y) < 1.0:
				worth -= 0.45
	if gap < INF:
		worth += float(wishes.get("crowd", 0.35)) * (1.0 - clampf(gap, 0.0, 16.0) / 8.0)
	return worth


func _is_free(one: Plot) -> bool:
	var room := 0.1 if one.wishes.has("beside") else -0.55 # Neighbors leave at least a narrow gap, or share a wall.
	var mine := one.corners(-room)
	for other in plots:
		if other != one and other.spot != Vector2.INF:
			if not Geometry2D.intersect_polygons(mine, other.corners(-0.1 if one.wishes.get("beside", "") == other.title else 0.55)).is_empty():
				return false
	return _is_ground_free(mine)


## No lane, square, view or water in the way.
func _is_ground_free(area: PackedVector2Array) -> bool:
	for index in 4:
		for step in 4:
			var spot := area[index].lerp(area[(index + 1) % 4], step / 4.0)
			if from_lanes(spot) < 0.35 or is_wet(spot) or land.edge_distance(spot.x, spot.y) > 0.87 or land.from_drop(spot.x, spot.y) < 3.0:
				return false
	for place in _open:
		var spot := Vector2(place.x, place.y)
		if Geometry2D.is_point_in_polygon(spot, area):
			return false
		for index in 4:
			if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, area[index], area[(index + 1) % 4])) < place.z:
				return false
	for lane in lanes: # One could run right through the middle.
		for spot in lane.points:
			if Geometry2D.is_point_in_polygon(spot, area):
				return false
	for view: Array in _views:
		var line := PackedVector2Array([view[0], view[1]])
		for strip in Geometry2D.offset_polyline(line, view[2]):
			if not Geometry2D.intersect_polygons(strip, area).is_empty():
				return false
	return true


func _in_a_house(spot: Vector2, more: float) -> bool:
	for one in plots:
		if Rect2(one.size * -0.5, one.size).grow(more).has_point(one.into(spot)):
			return true
	return false


func _find_yard(one: Plot) -> void:
	for deep: float in [7.0, 5.0, 3.2]:
		for wide: float in [one.size.x + 3.0, one.size.x, one.size.x * 0.7]:
			var area := Rect2(-wide * 0.5, -one.size.y * 0.5 - deep, wide, deep)
			var ground := one.box(area.grow_side(SIDE_BOTTOM, -0.4))
			if not _is_ground_free(ground):
				continue
			var is_free := true
			for other in plots:
				if other == one:
					continue
				var taken: Array[PackedVector2Array] = [other.corners(0.6)]
				if other.yard.has_area():
					taken.append(other.box(other.yard))
				for area_taken in taken:
					is_free = is_free and Geometry2D.intersect_polygons(ground, area_taken).is_empty()
			var lowest := INF
			var highest := -INF
			for corner in ground:
				var height := land.height_at(corner.x, corner.y)
				lowest = minf(lowest, height)
				highest = maxf(highest, height)
			if is_free and highest - lowest < 2.6:
				one.yard = area
				return
