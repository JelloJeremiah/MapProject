class_name GranvaleQuarters
extends RefCounted
## What stands in the cuts around the town, and why. The town itself is in granvale.gd.
##
## The story. Oreskos was built from this rock. For forty years the stone went the same way: cut in the west, drawn on
## wagons through the middle of the camp, let down the Incline on a cable and across the plain. Then the Deep Cut broke
## into old water. It filled in one night, with the night shift below. Oreskos closed the quarry, kept the stone and
## forgot the people. What it sends now is its rubbish, tipped off the scrap line where it crosses the pit.
##
## So: scrap comes down the chute, is broken in the fields, sorted at the foot of the Shelves and sold back as metal.
## Water comes up from the drowned pit, runs along the pipes to the great boiler, and is paid for at the taps. The boiler
## keeps the first ring of houses warm. The farther from it, the poorer; and whoever holds the pump holds the town.
## Two months ago the city's men came up the Dry Road. It has been shut with whatever was at hand ever since, and the
## traders who were inside that night are still there.

## Model, place, turn, and for some: tilt sideways, sunk.
const DEEP_CUT: Array[Array] = [
	["pump", Vector2.INF, 90.0], # Finds the shore by itself: see `_place_pump`.
	["home_2", GranvaleLand.PUMP_BENCH + Vector2(-1.0, -1.0), -28.0], # The pump master looks down on the water and on whoever comes for it.
	["memorial", Vector2(-103.4, 58.6), 118.0], # On the way to the water, so that nobody passes without seeing it.
	["stone_wagon", Vector2(-91.0, 40.6), -28.0], # The last load, cut for the dome of Oreskos. It never left.
	["stones", Vector2(-97.0, 71.0), 20.0], ["stone_one", Vector2(-160.0, 58.0), 40.0], ["stones", Vector2(-150.0, 66.0), -12.0],
	["crane", Vector2(-124.0, 64.0), 8.0], # It lifted blocks out of the pit.
	["wagon_tipped", Vector2(-86.0, 30.0), 60.0]]
## The digging machine that broke through still stands where it did, up to its roof in water.
const DROWNED: Array = ["digger", Vector2(-142.0, 22.0), 24.0, -8.6]
const CARAVANS: Array[Array] = [
	["taps", Vector2(-9.0, 66.4), 118.0], # Water costs money, and strangers pay double: right where they come in.
	["steam_stall", Vector2(-20.6, 112.4), 58.0], ["steam_stall", Vector2(-20.8, 120.4), 112.0], ["steam_stall", Vector2(-9.0, 109.6), -8.0], # Traders who meant to stay one night,
	["van", Vector2(-13.4, 126.6), 262.0], ["pickup", Vector2(-3.6, 121.6), -38.0], ["buggy", Vector2(1.6, 112.6), 160.0], ["wreck_truck", Vector2(-29.0, 121.0), 12.0], # and stand in a ring, as on the road.
	["watch_post", Vector2(3.6, 160.0), 160.0], ["watch_post", Vector2(20.4, 158.0), 185.0], # They watch the road, not the town.
	["stones", Vector2(1.0, 152.4), 70.0], ["stone_one", Vector2(16.6, 151.6), -20.0]] # Stone nobody bought makes good cover.
const SHELVES: Array[Array] = [
	["sorting", GranvaleLand.SORTING + Vector2(-3.4, 4.6), 180.0], ["sorting", GranvaleLand.SORTING + Vector2(3.4, -5.0), 10.0],
	["heap_small", GranvaleLand.SORTING + Vector2(-6.4, -3.6), 40.0],
	["tank", Vector2(97.0, -34.0), 60.0], ["flare", Vector2(88.0, -34.0), 0.0]] # Copper is melted down away from the houses.
## Racks of pipe, end to end, from the pump to the taps and on under the street to the great boiler.
const PIPELINE: Array[Vector2] = [Vector2(-108.0, 38.0), Vector2(-98.0, 58.0), Vector2(-76.0, 73.6), Vector2(-40.0, 75.6), Vector2(-14.6, 66.6)]
## The old stone line, where it can still be seen: from the pit to the camp, and from the bridge to the Incline.
const PIT_LINE: Array[Vector2] = [Vector2(-94.0, 45.0), Vector2(-84.0, 57.0), Vector2(-66.0, 64.4), Vector2(-38.0, 65.6), Vector2(-18.0, 60.0)]
const EDGE_LINE: Array[Vector2] = [Vector2(4.8, -49.0), Vector2(5.0, -57.0), Vector2(9.4, -68.0), Vector2(11.5, -78.0)]
const INCLINE := Vector2(11.5, -96.0) ## Where it goes over the edge.
const TRACK: float = 6.0

var _map: GranvaleMap
var _land: GranvaleLand
var _tracks: Dictionary[String, Array] = {}


func build(map: GranvaleMap) -> void:
	_map = map
	_land = map.terrain
	_build_deep_cut()
	_build_road()
	_build_shelves()
	_build_incline()
	for title in _tracks:
		_map.draw_many(title, _tracks[title], 170.0)


func _stand_all(things: Array[Array], reach: float) -> void:
	for thing in things:
		if thing[1] != Vector2.INF:
			_map.stand(thing[0], thing[1], thing[2], thing[3] if thing.size() > 3 else 0.0, thing[4] if thing.size() > 4 else 0.0, reach)


# --- The Deep Cut: water, and what it cost ---

func _build_deep_cut() -> void:
	_stand_all(DEEP_CUT, 150.0)
	_place_pump()
	var sunk: Vector2 = DROWNED[1]
	_map.add_model(DROWNED[0], Transform3D(Basis(Vector3.UP, deg_to_rad(DROWNED[2])) * Basis(Vector3.BACK, 0.07), Vector3(sunk.x, DROWNED[3], sunk.y)))
	for index in PIPELINE.size() - 1:
		_lay_racks(PIPELINE[index], PIPELINE[index + 1])
	_lay_track(PIT_LINE, 5)
	MapScenes.play(_map, MapScenes.Scene.VIGIL, Vector2(-101.2, 55.2), 298.0)
	for fire: Vector2 in [Vector2(-97.0, 49.0), Vector2(-100.0, 12.0)]:
		_map.light_drum(fire)


## At the shore below the pump master's house, its rod in the water.
func _place_pump() -> void:
	var spot := Vector2(-100.0, 34.0)
	while _land.lake.from_shore(spot.x, spot.y) > 2.2 and spot.x > -130.0:
		spot.x -= 0.25
	_map.stand("pump", spot, 90.0, 0.0, 0.0, 150.0)


## Racks are twelve metres long. A stretch is filled with as many as fit, pulled a little to meet.
func _lay_racks(from: Vector2, to: Vector2) -> void:
	var count := maxi(roundi(from.distance_to(to) / 12.0), 1)
	var a := _land.ground(from)
	for index in count:
		var b := _land.ground(from.lerp(to, (index + 1.0) / count))
		var along := b - a
		var level := (a + b) * 0.5 - Vector3.UP * (0.25 + absf(along.y) * 0.3)
		var side := along.normalized().cross(Vector3.UP).normalized()
		_map.add_model("rack", Transform3D(Basis(along / 12.0, Vector3.UP, side), level), null, 150.0)
		for step in 4:
			_land.keep_clear(Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), step / 3.0), 5.0, 1.8)
		a = b


# --- The stone line ---

## Rails along a rounded way, on the ground. Every `gap`th piece is torn up.
func _lay_track(way: Array[Vector2], gap: int) -> void:
	var points := GranvaleLand._rounded(PackedVector2Array(way))
	var long := 0.0
	for index in points.size() - 1:
		long += points[index].distance_to(points[index + 1])
	var count := roundi(long / TRACK)
	var last := points[0]
	for index in count:
		var next := _along(points, long * (index + 1.0) / count)
		_add_track(_land.ground(last), _land.ground(next), index % gap == gap - 1)
		_land.keep_clear(last.lerp(next, 0.5), 5.0, 1.6)
		last = next


func _add_track(from: Vector3, to: Vector3, is_torn: bool) -> void:
	var along := to - from
	var side := along.cross(Vector3.UP).normalized()
	var place := Transform3D(Basis(-side, side.cross(along).normalized() * -1.0, along / TRACK), (from + to) * 0.5)
	if place.basis.y.y < 0.0:
		place.basis.y = -place.basis.y
		place.basis.x = -place.basis.x
	(_tracks.get_or_add("track_broken" if is_torn else "track", []) as Array).append(place)


static func _along(points: PackedVector2Array, far: float) -> Vector2:
	for index in points.size() - 1:
		var step := points[index].distance_to(points[index + 1])
		if far <= step:
			return points[index].move_toward(points[index + 1], far)
		far -= step
	return points[-1]


## Wagons went over the edge here, down to the plain on a cable. The lower half fell when the cable was let go.
func _build_incline() -> void:
	_lay_track(EDGE_LINE, 6)
	_map.stand("winch", Vector2(11.5, -86.4), 180.0)
	var top := _land.ground(INCLINE + Vector2(0.0, 2.0)) + Vector3.UP * 0.1
	var foot := Vector3(INCLINE.x, GranvaleLand.LOWLAND - 1.0, INCLINE.y - 58.0)
	var count := roundi(top.distance_to(foot) / TRACK)
	var piers: Array[Transform3D] = []
	for index in count:
		var a := top.lerp(foot, index / float(count))
		var b := top.lerp(foot, (index + 1.0) / count)
		if index in [5, 6]: # A gap, and what hangs over it.
			continue
		_add_track(a, b, index in [4, 7])
		var ground := _land.height_at(b.x, b.z)
		if index not in [4, 7] and b.y - ground > 0.6:
			piers.append(Transform3D(Basis.from_scale(Vector3(0.62, b.y - ground + 2.0, 0.55)), Vector3(b.x, b.y - 0.12, b.z)))
	_map.draw_many("line_pier", piers, 0.0)
	_map.stand("chute", Vector2(33.4, GranvaleMap.BRIDGE_Z - 2.9), 180.0)


# --- The Dry Road: how people came, until it was shut ---

func _build_road() -> void:
	_stand_all(CARAVANS, 150.0)
	var across := (GranvaleLand.DRY_ROAD[5] - GranvaleLand.DRY_ROAD[4] as Vector2).normalized().orthogonal()
	var middle := GranvaleLand.BARRICADE
	var turn := rad_to_deg(atan2(-across.y, across.x)) # Its braces are on the town's side.
	for index in range(-4, 5):
		var spot := middle + across * index * 3.9
		if _land.edge_distance(spot.x, spot.y) < 1.08:
			_map.stand("barricade", spot, turn + fposmod(index * 3.7, 6.0) - 3.0, 0.0, 0.0, 150.0)
	_map.add_block(Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), _land.ground(middle) + Vector3.UP * 8.0), [44.0, 24.0, 0.8])
	MapScenes.play(_map, MapScenes.Scene.FIRESIDE, Vector2(-12.4, 117.4), 30.0)
	MapScenes.play(_map, MapScenes.Scene.QUARREL, Vector2(-5.4, 68.6), 60.0) # About the price of water.
	MapScenes.play(_map, MapScenes.Scene.GRAVES, Vector2(19.0, 143.0), -60.0) # From the night the city's men came.
	for fire: Vector2 in [Vector2(9.0, 154.0)]:
		_map.light_drum(fire)


# --- The Shelves: those who came last ---

func _build_shelves() -> void:
	var town := _land.settlement
	for plot in town.plots:
		_map.stand_home(plot, 150.0)
	MapLinks.join_up(_map, town)
	_stand_all(SHELVES, 150.0)
	_map.light_drum(GranvaleLand.SORTING + Vector2(5.6, 3.4))
	MapScenes.play(_map, MapScenes.Scene.FIRESIDE, town.lane("Last lane").points[town.lane("Last lane").points.size() / 2] + Vector2(3.4, 2.6), 200.0)
	var shelf := town.lane("Shelf way").points
	MapScenes.play(_map, MapScenes.Scene.BROKEN_CART, shelf[int(shelf.size() * 0.55)] + Vector2(-0.6, 3.2), 20.0) # Too heavy for the climb.
	var last := town.plot("Newcomers")
	if last != null: # Nothing warms the last lane but this.
		_map.light_drum(last.out(Vector2(3.6, last.size.y * 0.5 + 1.5)))
	var carriers := town.plot("Water carriers")
	if carriers != null: # Barrels by the door: the tap of the whole hill.
		for index in 5:
			var spot := carriers.out(Vector2(-3.8 + index * 0.72, carriers.size.y * 0.5 + 0.5 + 0.2 * (index % 2)))
			_map.drop("barrel", Transform3D(Basis(Vector3.UP, index * 1.3), _land.ground(spot)))
	for plot in town.plots: # Tin fences: whoever has little shows where it begins.
		if plot.yard.has_area() and plot.title not in ["Old driller", "Rail walkers"]:
			MapLinks.enclose(_map, plot, MapLinks.Fence.SHEETS)
			var line := plot.yard.grow(-0.9)
			if plot.title in ["The long family", "Two sisters", "Widow Marr"]:
				MapLinks.washing_line(_map, _land.ground(plot.out(Vector2(line.position.x, line.get_center().y))) + Vector3.UP * 1.9,
						_land.ground(plot.out(Vector2(line.end.x, line.get_center().y))) + Vector3.UP * 1.9, true)
