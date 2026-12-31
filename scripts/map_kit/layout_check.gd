class_name LayoutCheck
## Looks at where a map's buildings stand and says what makes the plan dull: rows, equal gaps, one direction, one height,
## empty stretches, houses that tell nothing. These are advice, never failures: a barracks or a planned street may want them.
## tests/layout_plan.gd draws the plan and prints this in a few seconds, before any detail is built.

const FEW: int = 5 ## Fewer buildings than this make no village.


## What a check needs to know about one building.
class House:
	var title: String
	var why: String
	var spot: Vector2
	var turn: float
	var size: Vector2
	var level: float
	var tall: float = 0.0 ## 0 while only planned.
	var is_plain: bool = false ## One rectangle with nothing added.
	var is_joined: bool = false


static func from_plan(town: Settlement) -> Array[House]:
	var houses: Array[House] = []
	for plot in town.plots:
		var one := House.new()
		one.title = plot.title
		one.why = plot.why
		one.spot = plot.spot
		one.turn = plot.turn
		one.size = plot.size
		one.level = plot.level
		one.is_joined = not plot.joined.is_empty()
		houses.append(one)
	return houses


static func from_map(map: GameMap) -> Array[House]:
	var houses: Array[House] = []
	if map.buildings == null:
		return houses
	var town := map.terrain.settlement
	for building in map.buildings.all:
		if building.part_of != null:
			continue
		var one := House.new()
		one.title = building.name
		one.why = building.why
		if one.why == "" and town != null:
			for plot in town.plots:
				if plot.title == one.title:
					one.why = plot.why
		one.spot = Vector2(building.position.x, building.position.z)
		one.turn = rad_to_deg(building.rotation.y)
		one.size = building.size
		one.level = building.position.y
		one.tall = building.levels[-1]
		one.is_plain = building.is_plain()
		one.is_joined = not building.joined.is_empty()
		houses.append(one)
	return houses


## Everything worth a second look, in plain words. `scenes` is how many small scenes the map has, or -1 if not known yet.
static func problems(houses: Array[House], town: Settlement = null, scenes: int = -1) -> Array[String]:
	var said: Array[String] = []
	if houses.size() < FEW:
		return said
	var row := _longest_row(houses)
	if row.size() >= 4:
		said.append("%d houses stand in one row, facing the same way: %s. Let the lane bend, or move some forward or back" % [
				row.size(), ", ".join(row.map(func(one: House) -> String: return one.title))])
	var ways := _same_way(houses)
	if ways > 0.6:
		said.append("%d%% of the houses face the same way or its opposite. Let them face their lane, the water or the square" % roundi(ways * 100.0))
	var gaps := PackedFloat32Array()
	for one in houses:
		var near := INF
		for other in houses:
			if other != one:
				near = minf(near, _gap(one, other))
		if near < 40.0: # A hermit is alone on purpose.
			gaps.append(near)
	gaps.sort()
	if gaps.size() >= FEW:
		var middle := gaps[gaps.size() / 2]
		if middle > 5.0:
			said.append("houses stand far apart (%.0f m to the nearest, usually). Below 3 m makes lanes and corners" % middle)
		var sum := 0.0
		for gap in gaps:
			sum += gap
		var mean := sum / gaps.size()
		var spread := 0.0
		for gap in gaps:
			spread += (gap - mean) ** 2.0
		if mean > 1.5 and sqrt(spread / gaps.size()) < mean * 0.3:
			said.append("all gaps are nearly the same (%.1f m). Crowd some together and leave others room" % mean)
	var levels := houses.map(func(one: House) -> float: return one.level)
	if levels.max() - levels.min() < 2.0:
		said.append("all houses stand on nearly level ground (%.1f m from lowest to highest). A slope puts roofs above roofs" % (levels.max() - levels.min()))
	var areas := houses.map(func(one: House) -> float: return one.size.x * one.size.y)
	areas.sort()
	if areas[-1] < areas[areas.size() / 2] * 1.7:
		said.append("no building stands out in size. Who has power here, and where do they live?")
	if houses.all(func(one: House) -> bool: return one.tall > 0.0):
		var plain := houses.filter(func(one: House) -> bool: return one.is_plain).size()
		if plain > houses.size() * 0.6:
			said.append("%d of %d buildings are one plain box. Add wings, lean-tos or shared walls to some" % [plain, houses.size()])
	var silent := houses.filter(func(one: House) -> bool: return one.why == "").map(func(one: House) -> String: return one.title)
	if not silent.is_empty():
		said.append("nobody knows why these are here (give them a `why`): " + ", ".join(silent))
	if scenes >= 0 and scenes < 3:
		said.append("%d small scenes tell what happens here. Three to five make a place feel lived in (MapScenes)" % scenes)
	if town != null:
		for lane in town.lanes:
			var empty := _empty_stretch(lane, houses, town)
			if empty > 26.0:
				said.append("%.0f m of the lane %s pass nothing at all. Bring something to it, such as a scene, a shrine or a wall" % [empty, lane.title])
	return said


## Free metres between two houses, near enough for judging.
static func _gap(one: House, other: House) -> float:
	var near := INF
	for pair: Array in [[one, other], [other, one]]:
		var corners := _corners(pair[1])
		for index in 4:
			for step in 5:
				var spot := (corners[index].lerp(corners[(index + 1) % 4], step / 5.0) - (pair[0] as House).spot).rotated(deg_to_rad(pair[0].turn))
				near = minf(near, (spot.abs() - (pair[0] as House).size * 0.5).max(Vector2.ZERO).length())
	return near


static func _corners(one: House) -> PackedVector2Array:
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		corners.append(one.spot + (corner * one.size).rotated(-deg_to_rad(one.turn)))
	return corners


static func _turned(a: float, b: float) -> float:
	return absf(wrapf(a - b, -90.0, 90.0))


static func _longest_row(houses: Array[House]) -> Array[House]:
	var longest: Array[House] = []
	for first in houses:
		var row: Array[House] = []
		for other in houses:
			var at := (other.spot - first.spot).rotated(deg_to_rad(first.turn))
			if _turned(first.turn, other.turn) < 13.0 and absf(at.y) < 3.2 and absf(at.x) < 110.0:
				row.append(other)
		if row.size() > longest.size():
			longest = row
	return longest


static func _same_way(houses: Array[House]) -> float:
	var most := 0
	for one in houses:
		most = maxi(most, houses.filter(func(other: House) -> bool: return _turned(one.turn, other.turn) < 12.0).size())
	return most / float(houses.size())


static func _empty_stretch(lane: Settlement.Lane, houses: Array[House], town: Settlement) -> float:
	var longest := 0.0
	var run := 0.0
	for index in lane.points.size() - 1:
		var spot := lane.points[index]
		var near := spot.distance_to(town.heart) < 14.0 or town.told.any(func(place: Vector2) -> bool: return place.distance_to(spot) < 12.0) or town.is_wet(spot)
		for one in houses:
			near = near or one.spot.distance_to(spot) < one.size.length() * 0.5 + 9.0
		run = 0.0 if near else run + spot.distance_to(lane.points[index + 1])
		longest = maxf(longest, run)
	return longest
