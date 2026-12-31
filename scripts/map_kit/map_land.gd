class_name MapLand
extends RefCounted
## The shape of a map's land. Every map extends this and answers the same few questions:
## how high is the ground, how far is the edge, is there a cliff or water, and what color is it?
## Everything in the map kit asks these, so what you see, what you stand on and
## (later) the combat grid all agree.

## Kinds of things that keep away from a cleared place.
enum Growth { PLANT, BUSH, LOG, TREE }

## Detailed ground, in whole metres, around the middle of the map.
var size_x: int = 160
var size_z: int = 176
## Metres between the points of the drawn ground. 2 or more suits large maps: see WideGround.
var grid: float = 1.0
## Points per metre of the drawn ground. A Settlement asks for 2, or lanes and terraces have ragged edges. Where `grid` is
## more than 1, only the pieces that touch one of the `fine_areas` are drawn like that.
var fine: int = 1
var fine_areas: Array[Rect2] = []
## How far the coarse land beyond it reaches. 0 means there is none.
var far_radius: float = 4200.0
## How much dry, yellow grass there is near the middle, against the usual amount.
var dry_share: float = 1.0
## The same for the land beyond the map.
var far_dry_share: float = 1.0
## The grown landscape around the map, or null for the simple hills of its own.
var far_land: FarLand
## Height its plains lie at, on maps without lakes.
var far_level: float = 0.0
## Height of the lakes far below, or NAN for none.
var lake_level: float = NAN
## Height of the walls that close off the map, in metres. 0 means it has none.
var wall_height: float = 0.0
## The river, or null.
var river: RiverCourse
## Streams that found their own way, in any direction and as many as a map likes. Use `add_stream`.
var streams: Array[RiverRun] = []
## Every trodden path and how wide it is. Where one crosses a stream, a bridge is built.
var trodden: Array[Array] = []
## A lake people can swim and row on, or null. Set `lake_level` to its level too.
var lake: LakeShape
## Cliffs that the land made by itself, or null. GameMap grows them. See LandLedges.
var ledges: LandLedges
## The village that grew here, or null. See Settlement.
var settlement: Settlement
## Between these distances from the middle, the map's own land hands over to the `far_land`. Large maps need it farther out.
var blend_from: float = FarLand.BLEND_FROM
var blend_to: float = FarLand.BLEND_TO
## Where trees and rocks, smaller plants, and grass are tried. x and z.
var tree_area: Rect2
var plant_area: Rect2
var grass_area: Rect2

## Turf holds on slopes up to here (1 is level, 0.5 is 60 degrees), and bare rock begins from there down to `rock_from`.
## Maps with `broken_rock` keep turf on steep hills: their rock shows as cliffs, never as gray grass.
var turf_to: float = 0.82
var rock_from: float = 0.62

const BARE_CELL: float = 8.0
const NO_STREAMS: PackedInt32Array = []

var _noise := FastNoiseLite.new() # Bumps, tens of metres wide.
var _broad := FastNoiseLite.new() # Hills, about a kilometre wide.
var _peaks := FastNoiseLite.new() # Mountain ridges.
var _corners: Dictionary[Vector2i, float] = {}
var _corner_step: float = 0.0
var _paved: Dictionary[Vector2i, Array] = {} # Pieces of street: two ends and half the width, in the same squares.
var _bare: Dictionary[Vector2i, PackedVector3Array] = {} # x, z and radius, sorted into squares BARE_CELL wide.
var _lie: LandGrid # Roughly how high the land lies, for streams looking for a way.
var _stream_cells: Dictionary[Vector2i, PackedInt32Array] = {} # Which streams are near, for each small square.
var _stream_pieces: Dictionary[Vector2i, bool] = {} # Pieces of a WideGround that a stream runs through.
var _cleared: Array[Array] = [] # Place, and how far each kind of growth stays away.


func _init(map_seed: int) -> void:
	_noise.seed = map_seed
	_noise.frequency = 0.03
	_noise.fractal_octaves = 3
	_broad.seed = map_seed + 1
	_broad.frequency = 0.0011
	_broad.fractal_octaves = 5
	_peaks.seed = map_seed + 2
	_peaks.frequency = 0.0008
	_peaks.fractal_octaves = 4
	_peaks.fractal_gain = 0.4
	set_play_area(Rect2(-50.0, -50.0, 100.0, 100.0))


# --- Questions each map answers ---

## Called once before anything is built, when the `far_land` is known. Large maps can work out a LandGrid here.
func measure() -> void:
	pass


## Height of the ground.
func height_at(_x: float, _z: float) -> float:
	return 0.0


## 0 at the middle of the play area and about 1 where it ends.
## Where a wall ends it, nobody should be able to climb past 0.94.
func edge_distance(_x: float, _z: float) -> float:
	return 0.0


## Metres inward from the nearest cliff that falls away, negative beyond it. INF if there is none.
func from_drop(_x: float, _z: float) -> float:
	return INF


## 0 at the foot of the walls and 1 on top of them.
func wall_at(_x: float, _z: float) -> float:
	return 0.0


## Height of a cave's roof, or INF under open sky. Let it dip below the top of the walls
## at the edge, so that no gap shows. Keep it at least 3.5 metres above the ground elsewhere.
func ceiling_at(_x: float, _z: float) -> float:
	return INF


## Whether a tree here would spoil a view the map wants to keep open.
func blocks_view(_x: float, _z: float) -> bool:
	return false


## Whether a cliff here would be in the way: of a view, or of things the map puts down later.
func blocks_form(x: float, z: float) -> bool:
	return blocks_view(x, z)


## A place for one tree of the distant forest, or Vector2.INF if this try did not work out.
func far_tree_spot(random: RandomNumberGenerator) -> Vector2:
	var spot := Vector2.from_angle(random.randf() * TAU) * random.randf_range(minf(size_x, size_z) * 0.5, 700.0)
	if edge_distance(spot.x, spot.y) < 1.2 or absf(from_drop(spot.x, spot.y)) < 14.0:
		return Vector2.INF
	if detail_noise(spot.x * 0.35, spot.y * 0.35 + 60.0) < -0.05:
		return Vector2.INF
	if not is_nan(lake_level) and height_at(spot.x, spot.y) < lake_level + 1.0:
		return Vector2.INF
	return spot


# --- Answers that follow from those ---

func from_water(x: float, z: float) -> float:
	var away := INF if river == null else river.distance(x, z)
	if not streams.is_empty(): # Counted as for a river, whose edge lies HALF_WIDTH from its middle.
		away = minf(away, maxf(_from_stream(x, z) + RiverCourse.HALF_WIDTH, 0.0))
	return away if lake == null else minf(away, maxf(lake.from_shore(x, z) + LakeShape.RIM, 0.0))


## Height of the water nearest to a place. Only asked where `has_water` says there is some.
func water_level(x: float, z: float) -> float:
	if not streams.is_empty():
		var there := stream_at(x, z)
		if there.x < INF and (lake == null or lake.from_shore(x, z) > there.x or lake.from_shore(x, z) > 0.0 and there.x < 0.0) \
				and (river == null or river.distance(x, z) > there.x + RiverCourse.HALF_WIDTH):
			return there.y
		if river == null and lake == null:
			return there.y
	if lake != null and (river == null or lake.from_shore(x, z) + LakeShape.RIM < river.distance(x, z)):
		return lake.level
	if river.has_source_fall and z > river.fall_foot + 2.9:
		return height_at(river.center(z), z) + 0.35 # The brook on the heights.
	return river.level(z)


## Whether the water reaches this far south or north.
func has_water(z: float) -> bool:
	return lake != null or not streams.is_empty() or river != null and z <= (river.brook_from if river.has_source_fall else river.starts) and z >= river.ends


## The nearest stream at a place, as `RiverRun.nearest` tells it. RiverRun.FAR if there is none near.
func stream_at(x: float, z: float) -> Vector4:
	var best := RiverRun.FAR
	for index in _streams_near(x, z):
		var there := streams[index].nearest(x, z)
		if there.x < best.x:
			best = there
	return best


## Which streams have their valley here. Most places are answered by this one look.
func _streams_near(x: float, z: float) -> PackedInt32Array:
	return _stream_cells.get(Vector2i(floori(x / RiverRun.CELL), floori(z / RiverRun.CELL)), NO_STREAMS)


func is_far_from_streams(x: float, z: float) -> bool:
	return _streams_near(x, z).is_empty()


## The corners of all squares, 8 m wide, that can hold places between two distances from the lake's shore. Whatever grows along it
## tries only these, which is many times quicker than trying the whole map.
func along_shore(from: float, to: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	for column in ceili(size_x / 8.0):
		for row in ceili(size_z / 8.0):
			var corner := Vector2(column, row) * 8.0 - Vector2(size_x, size_z) * 0.5
			var away := lake.from_shore(corner.x + 4.0, corner.y + 4.0)
			if away > from - 9.0 and away < to + 9.0:
				found.append(corner)
	return found


func _from_stream(x: float, z: float) -> float:
	return stream_at(x, z).x


## Height of the running water over a place, or -INF where no stream flows. Out in a lake, the lake's own water counts.
func stream_level(x: float, z: float) -> float:
	if streams.is_empty() or lake != null and lake.from_shore(x, z) < -1.0:
		return -INF
	var there := stream_at(x, z)
	return there.y if there.x < 0.7 else -INF


func can_stand(x: float, z: float) -> bool:
	return edge_distance(x, z) < 0.9 and from_drop(x, z) > 2.5 and (lake == null or lake.from_shore(x, z) > -4.0)


## Whether a spot is this far inside the edge, from the cliff and from the middle of the river.
func fits(spot: Vector2, edge: float, drop: float, water: float) -> bool:
	return edge_distance(spot.x, spot.y) < edge and from_drop(spot.x, spot.y) > drop and from_water(spot.x, spot.y) > water \
			and (ledges == null or ledges.leaves_room(spot, drop))


## Height of the ground as it is drawn: flat triangles between points measured `grid` metres apart.
## Use it for things that must lie exactly on the ground, such as tracks.
func surface_at(x: float, z: float) -> float:
	var grid := self.grid if fine == 1 else 1.0 / fine
	if self.grid > 1.0:
		var each := fineness(Vector2(x, z))
		grid = self.grid if each == 0 else 1.0 / each
	var corner := Vector2i(floori(x / grid), floori(z / grid))
	if grid != _corner_step:
		_corners.clear()
		_corner_step = grid
	var u := x / grid - corner.x
	var v := z / grid - corner.y
	var east := _corner(corner + Vector2i(1, 0))
	var south := _corner(corner + Vector2i(0, 1))
	if u + v <= 1.0:
		var here := _corner(corner)
		return here + (east - here) * u + (south - here) * v
	var across := _corner(corner + Vector2i(1, 1))
	return across + (south - across) * (1.0 - u) + (east - across) * (1.0 - v)


func _corner(place: Vector2i) -> float:
	if not _corners.has(place):
		if _corners.size() > 600:
			_corners.clear()
		_corners[place] = height_at(place.x * _corner_step, place.y * _corner_step)
	return _corners[place]


## On ground with `grid` above 1: whether the piece of ground around a spot is one of the finer ones.
func is_fine(spot: Vector2) -> bool:
	if fine == 1 or fine_areas.is_empty():
		return false
	var long := WideGround.CHUNK * grid
	var half := Vector2(size_x, size_z) * 0.5
	var piece := Rect2(((spot + half) / long).floor() * long - half, Vector2.ONE * long)
	return fine_areas.any(func(area: Rect2) -> bool: return piece.intersects(area))


## On ground with `grid` above 1: how many points per metre the piece around a spot has. 0 for the coarse ones.
func fineness(spot: Vector2) -> int:
	if is_fine(spot):
		return fine
	return 1 if _stream_pieces.has(_piece_at(spot)) else 0


func _piece_at(spot: Vector2) -> Vector2i:
	return Vector2i(((spot + Vector2(size_x, size_z) * 0.5) / (WideGround.CHUNK * grid)).floor())


func ground(spot: Vector2) -> Vector3:
	return Vector3(spot.x, height_at(spot.x, spot.y), spot.y)


## Height of the ground as its mesh is drawn. Beside a ledge it steps up farther in, hidden below the turf.
func under_at(x: float, z: float) -> float:
	var level := height_at(x, z)
	return level if ledges == null else level + ledges.raise(0.0, x, z, ledges.hidden) - ledges.raise(0.0, x, z)


## Which way the ground faces. Beside a ledge, only the ground on this side of it counts.
func slope(spot: Vector2) -> Vector3:
	var rim := INF if ledges == null else ledges.from_rim(spot)
	if absf(rim) < 1.4:
		var here := height_at(spot.x, spot.y)
		var lean := Vector2.ZERO
		for axis in 2:
			var step := Vector2(0.5, 0.0) if axis == 0 else Vector2(0.0, 0.5)
			var before := _beside(spot - step, rim)
			var after := _beside(spot + step, rim)
			if is_nan(before) and is_nan(after):
				continue
			lean[axis] = (here - after) * 2.0 if is_nan(before) else ((before - here) * 2.0 if is_nan(after) else before - after)
		return Vector3(lean.x, 1.0, lean.y).normalized()
	return Vector3(
		height_at(spot.x - 0.5, spot.y) - height_at(spot.x + 0.5, spot.y), 1.0,
		height_at(spot.x, spot.y - 0.5) - height_at(spot.x, spot.y + 0.5)).normalized()


## The height at a spot, or NAN if a ledge runs between it and where one stands.
func _beside(spot: Vector2, rim: float) -> float:
	var there := ledges.from_rim(spot)
	return NAN if (there > 0.0) != (rim > 0.0) or absf(there) < 0.3 else height_at(spot.x, spot.y)


## The way a point of the drawn ground faces: `normal`, unless a ledge nearby has bent it.
func facing_at(x: float, z: float, normal: Vector3) -> Vector3:
	return normal if ledges == null or absf(ledges.from_rim(Vector2(x, z))) > ledges.hidden + grid * 1.6 else slope(Vector2(x, z))


func detail_noise(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z)


func color_at(x: float, z: float, height: float, upness: float, colors: MapColors) -> Color:
	var from_middle := Vector2(x, z).length()
	var dry := smoothstep(-0.12, 0.35, _noise.get_noise_2d(x * 1.2, z * 1.2 + 300.0))
	if from_middle > 150.0:
		dry = smoothstep(-0.25, 0.3, _broad.get_noise_2d(x * 4.0, z * 4.0))
	dry *= lerpf(dry_share, far_dry_share, smoothstep(90.0, 150.0, from_middle))
	var color := colors.grass_color.lerp(colors.dry_grass_color, dry)
	var cliff := colors.cliff_color
	if river != null and from_middle < 110.0:
		# Pebbles and damp earth along the water.
		var shore := 1.0 - smoothstep(2.4, 3.9, from_water(x, z) + _noise.get_noise_2d(x * 9.0, z * 9.0) * 1.6)
		color = color.lerp(colors.shore_color, shore * 0.85)
	if not streams.is_empty():
		color = color.lerp(colors.shore_color, _stream_shore(x, z) * 0.9)
	if lake != null and from_middle < blend_to:
		color = color.lerp(colors.shore_color, _lake_shore(x, z) * 0.9)
	if from_middle > 700.0:
		var far := smoothstep(700.0, 1600.0, from_middle)
		color = color.lerp(colors.far_mountain_color, far * 0.8)
		cliff = cliff.lerp(colors.far_mountain_color, far)
		cliff = cliff.lerp(colors.snow_color, smoothstep(170.0, 300.0, height + dry * 60.0))
		color = color.lerp(colors.snow_color, smoothstep(170.0, 260.0, height + dry * 60.0))
	color = color.lerp(cliff, 1.0 - smoothstep(rock_from, turf_to, upness))
	return color


## How loose the sand is, from 0 (firm) to 1 (wind ripples). Only maps whose ground shader defines SAND show it.
func loose_at(_x: float, _z: float) -> float:
	return 0.0


## How far dried clay covers the ground, from 0 to 1. Like `loose_at`, it needs a ground shader with SAND.
func clay_at(_x: float, _z: float) -> float:
	return 0.0


## What the ground is made of here: bare earth, river bank (the map's `bank_surface`) and rock, each from 0 to 1. The rest is the map's own ground.
func ground_mix(x: float, z: float, upness: float) -> Vector3:
	var bare := bareness(Vector2(x, z))
	var pebbles := 0.0
	if river != null and Vector2(x, z).length() < 110.0:
		pebbles = 1.0 - smoothstep(2.4, 4.4, from_water(x, z) + _noise.get_noise_2d(x * 9.0, z * 9.0) * 1.6)
	if not streams.is_empty():
		pebbles = maxf(pebbles, _stream_shore(x, z))
	if lake != null and Vector2(x, z).length() < blend_to:
		pebbles = maxf(pebbles, _lake_shore(x, z))
	return Vector3(bare, pebbles, 1.0 - smoothstep(rock_from + 0.04, turf_to + 0.02, upness))


## 1 on the bed and banks of a stream, ending unevenly in the grass.
func _stream_shore(x: float, z: float) -> float:
	var away := _from_stream(x, z)
	return 0.0 if away > 4.0 else 1.0 - smoothstep(-0.2, 1.7, away + _noise.get_noise_2d(x * 9.0, z * 9.0) * 1.7)


## 1 on the bed and beach of the lake, ending in ragged tongues between the grass.
func _lake_shore(x: float, z: float) -> float:
	return 1.0 - smoothstep(0.6, 3.2, lake.from_shore(x, z) + _noise.get_noise_2d(x * 5.0, z * 5.0) * 4.0)


# --- Helpers for maps ---

## Lets a stream spring up at `from` and find its own way to `to`: a place in the lake, beyond an older stream (it ends where it meets
## one) or at the edge of the map. `ground` answers how high the land is, usually the same function that ends with `cut_streams`.
## `wide` is its width at the mouth in metres, and `around` lists places to stay out of: x, z and radius. Call it in `_init`,
## the largest stream first, after the lake is known and before a Settlement grows.
func add_stream(ground: Callable, from: Vector2, to: Vector2, wide: float = 5.0, around: PackedVector3Array = []) -> RiverRun:
	if _lie == null:
		_lie = LandGrid.new(ground, maxf(size_x, size_z) * 0.5 + RiverRun.ROUTE, RiverRun.ROUTE)
	var run := RiverRun.new(self, ground, _lie, from, to, wide, around)
	streams.append(run)
	for cell in run.cells():
		var list := _stream_cells.get(cell, PackedInt32Array()) as PackedInt32Array
		list.append(streams.size() - 1)
		_stream_cells[cell] = list
	for index in run.points.size():
		for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_stream_pieces[_piece_at(run.points[index] + side * (run.halves[index] + 2.5))] = true
	return run


## Presses the streams, their banks and valleys into the land. Maps with streams ask this at the end of the height they work out
## themselves, after `lake.carve` and before `settle`.
func cut_streams(level: float, x: float, z: float) -> float:
	var around := _streams_near(x, z)
	if around.is_empty():
		return level
	var rough := _noise.get_noise_2d(x * 1.6 + 500.0, z * 1.6)
	if around.size() == 1:
		var run := streams[around[0]]
		var there := run.nearest(x, z)
		return run.cut(run.fill(level, there), there, rough) if there.x < RiverRun.REACH else level
	var near: Array[Vector4] = []
	for index in around: # First all that is raised, then all that is dug, or one stream would dam another.
		var there := streams[index].nearest(x, z)
		near.append(there)
		if there.x < RiverRun.REACH:
			level = streams[index].fill(level, there)
	for index in around.size():
		var away := near[index].x
		if away >= RiverRun.REACH:
			continue
		# Beside a stream that is nearer, this one may not dig, or it would take away the other's banks and leave its water in the air.
		var nearest := INF
		for other in around.size():
			if other != index:
				nearest = minf(nearest, near[other].x)
		var share := 1.0 - smoothstep(0.5, 4.0, away - nearest) * smoothstep(1.5, 4.5, away)
		if share > 0.0:
			level = lerpf(level, streams[around[index]].cut(level, near[index], rough), share)
	return level


## Sets where things may grow, all at once. Maps can still change each area.
func set_play_area(area: Rect2) -> void:
	tree_area = area
	plant_area = area.grow(3.0)
	grass_area = area.grow(9.0)


## Keeps growth this many metres away from a place, such as the start or a ruin.
## Grass is not affected. Leave out bushes and logs to treat them like small plants.
func keep_clear(place: Vector2, trees: float, plants: float, bushes: float = -1.0, logs: float = -1.0) -> void:
	_cleared.append([place, [plants, maxf(plants, bushes), maxf(plants, logs), trees]])


## Keeps grass off a place, such as a fire or a floor.
func keep_bare(place: Vector2, radius: float) -> void:
	var from := ((place - Vector2.ONE * (radius + 3.0)) / BARE_CELL).floor()
	var to := ((place + Vector2.ONE * (radius + 3.0)) / BARE_CELL).floor()
	for x in range(int(from.x), int(to.x) + 1):
		for y in range(int(from.y), int(to.y) + 1):
			var here := _bare.get(Vector2i(x, y), PackedVector3Array()) as PackedVector3Array
			here.append(Vector3(place.x, place.y, radius))
			_bare[Vector2i(x, y)] = here


## Wears a path into the ground along some points, `wide` metres across. Call it in `_init`, before the ground is drawn.
func wear_path(points: PackedVector2Array, wide: float) -> void:
	trodden.append([points, wide])
	for index in points.size() - 1:
		var count := maxi(ceili(points[index].distance_to(points[index + 1]) / 1.2), 1)
		for step in count + 1:
			var spot := points[index].lerp(points[index + 1], step / float(count))
			keep_bare(spot, wide * (0.5 + 0.22 * _noise.get_noise_2d(spot.x * 3.0, spot.y * 3.0)))
			keep_clear(spot, 2.4, wide * 0.5 + 0.4)


## Like `wear_path`, but a street: as wide everywhere, with a clean edge.
func pave(points: PackedVector2Array, wide: float) -> void:
	for index in points.size() - 1:
		var from := points[index]
		var to := points[index + 1]
		var box := Rect2(from, Vector2.ZERO).expand(to).grow(wide * 0.5 + 0.5)
		for x in range(floori(box.position.x / BARE_CELL), floori(box.end.x / BARE_CELL) + 1):
			for y in range(floori(box.position.y / BARE_CELL), floori(box.end.y / BARE_CELL) + 1):
				(_paved.get_or_add(Vector2i(x, y), []) as Array).append([from, to, wide * 0.5])
		var count := maxi(ceili(from.distance_to(to) / 0.8), 1)
		for step in count + 1:
			keep_clear(from.lerp(to, step / float(count)), 2.8, wide * 0.5 + 0.4)


## 1 on a street, 0 beside it.
func _paved_at(spot: Vector2) -> float:
	var most := 0.0
	for street: Array in _paved.get(Vector2i((spot / BARE_CELL).floor()), []):
		var beyond := Geometry2D.get_closest_point_to_segment(spot, street[0], street[1]).distance_to(spot) - float(street[2])
		most = maxf(most, 1.0 - smoothstep(-0.1, 0.35, beyond))
	return most


func _bare_near(spot: Vector2) -> PackedVector3Array:
	return _bare.get(Vector2i((spot / BARE_CELL).floor()), PackedVector3Array())


func is_bare(spot: Vector2) -> bool:
	for place in _bare_near(spot):
		if Vector2(place.x, place.y).distance_squared_to(spot) < place.z * place.z:
			return true
	return _paved_at(spot) > 0.5


## 1 on a place kept bare, melting into the grass around it over a metre or two.
func bareness(spot: Vector2) -> float:
	var most := _paved_at(spot)
	for place in _bare_near(spot):
		var beyond := Vector2(place.x, place.y).distance_to(spot) - place.z
		if beyond < 3.0:
			beyond += _noise.get_noise_2d(spot.x * 7.0, spot.y * 7.0 + 40.0) * 1.2
			most = maxf(most, 1.0 - smoothstep(-0.4, 2.0, beyond))
	return most


## Walks along the line where `question` (such as `edge_distance`) has a value, starting from the
## middle of the map. Returns the points and, for each, the direction in which the value grows.
## A line that closes ends where it began. One that leaves the detailed ground stops there.
func trace(question: Callable, value: float, step: float) -> Array[PackedVector2Array]:
	var start := Vector2.ZERO
	var side := signf(question.call(0.0, 0.0) - value)
	for angle in 8: # The line may not lie in every direction.
		var way := Vector2.from_angle(PI * 0.5 + angle * TAU / 8.0)
		start = Vector2.ZERO
		while _on_ground(start) and signf(question.call(start.x, start.y) - value) == side:
			start += way * 0.25
		if _on_ground(start):
			break
	if not _on_ground(start):
		return [PackedVector2Array(), PackedVector2Array()]
	var line := _follow(question, value, start, step)
	if line[0][0] != line[0][line[0].size() - 1]:
		# It ran off the map, so follow the other half too and join them.
		var back := _follow(question, value, start, -step)
		for part in 2:
			back[part].reverse()
			back[part].resize(back[part].size() - 1)
			back[part].append_array(line[part])
		return back
	return line


func _follow(question: Callable, value: float, start: Vector2, step: float) -> Array[PackedVector2Array]:
	var points := PackedVector2Array()
	var growing := PackedVector2Array()
	var spot := start
	for count in 6000:
		var way := Vector2.ZERO
		for nudge in 3: # Settle back onto the line.
			way = Vector2(
				question.call(spot.x + 0.1, spot.y) - question.call(spot.x - 0.1, spot.y),
				question.call(spot.x, spot.y + 0.1) - question.call(spot.x, spot.y - 0.1)) / 0.2
			if way.is_zero_approx():
				break
			spot -= (way * (question.call(spot.x, spot.y) - value) / way.length_squared()).limit_length(absf(step))
		if way.is_zero_approx() or not _on_ground(spot):
			break
		if count > 8 and spot.distance_to(points[0]) < absf(step) * 0.75:
			points.append(points[0])
			growing.append(growing[0])
			break
		points.append(spot)
		growing.append(way.normalized())
		spot += way.normalized().orthogonal() * step
	return [points, growing]


func _on_ground(spot: Vector2) -> bool:
	return absf(spot.x) < size_x * 0.5 and absf(spot.y) < size_z * 0.5


func is_clear(spot: Vector2, kind: Growth) -> bool:
	for place: Array in _cleared:
		if spot.distance_to(place[0]) < place[1][kind]:
			return false
	return true


## The smaller of two values, melting them together where they are close. Joins shapes into one.
static func smooth_min(a: float, b: float, melt: float) -> float:
	var mix := maxf(melt - absf(a - b), 0.0) / melt
	return minf(a, b) - mix * mix * melt * 0.25


## Hands the map's own land over to the grown landscape, between `blend_from` and `blend_to` metres from the middle.
## Without one, simple mountains rise instead. Every map ends `height_at` with this.
func settle(level: float, x: float, z: float) -> float:
	if far_land == null:
		return level + mountains(x, z)
	var away := x * x + z * z
	if away <= blend_from * blend_from:
		return level
	return lerpf(level, far_base() + far_land.height(x, z), smoothstep(blend_from, blend_to, sqrt(away)))


## Lets hard layers of rock break out of the land (see LandLedges). Every map asks this last in `height_at`, after anything it
## keeps in a LandGrid, or the grid would blur the edges. What a Settlement digs comes after it.
func break_out(level: float, x: float, z: float) -> float:
	return level if ledges == null else ledges.raise(level, x, z)


func far_base() -> float:
	return far_level if is_nan(lake_level) else lake_level


## Height that far mountains add to the land.
func mountains(x: float, z: float) -> float:
	var share := smoothstep(800.0, 2300.0, Vector2(x, z).length())
	if share <= 0.0:
		return 0.0
	var ridge := 1.0 - absf(_peaks.get_noise_2d(x, z)) * 1.7
	return share * maxf(ridge, 0.0) ** 1.7 * (480.0 + _peaks.get_noise_2d(x * 0.6 + 5000.0, z * 0.6) * 520.0)


# --- Meshes ---

## Heights of the detailed ground, row by row, `fine` to the metre.
func sample_heights() -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	for row in size_z * fine + 1:
		for column in size_x * fine + 1:
			heights.append(under_at(column / float(fine) - size_x * 0.5, row / float(fine) - size_z * 0.5))
	return heights


func build_near_mesh(heights: PackedFloat32Array, colors_used: MapColors) -> ArrayMesh:
	var wide := size_x * fine
	var deep := size_z * fine
	var columns := wide + 1
	var rows := deep + 1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var mixes := PackedVector3Array()
	var indices := PackedInt32Array()
	for row in rows:
		for column in columns:
			var index := row * columns + column
			var left := heights[index - 1 if column > 0 else index]
			var right := heights[index + 1 if column < wide else index]
			var back := heights[index - columns if row > 0 else index]
			var front := heights[index + columns if row < deep else index]
			var normal := Vector3(left - right, 2.0 / fine, back - front).normalized()
			var x := column / float(fine) - size_x * 0.5
			var z := row / float(fine) - size_z * 0.5
			normal = facing_at(x, z, normal)
			points.append(Vector3(x, heights[index], z))
			normals.append(normal)
			colors.append(color_at(x, z, heights[index], normal.y, colors_used).srgb_to_linear())
			mixes.append(ground_mix(x, z, normal.y))
			if row < deep and column < wide:
				indices.append_array([index, index + 1, index + columns])
				indices.append_array([index + 1, index + columns + 1, index + columns])
	return _mesh(points, normals, colors, mixes, indices)


## Rings that spread out toward the mountains, so far land costs little to draw.
func build_far_mesh(colors_used: MapColors) -> ArrayMesh:
	var spokes := 384
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var mixes := PackedVector3Array()
	var indices := PackedInt32Array()
	var radius := minf(size_x, size_z) * 0.5 - 18.0
	var ring := 0
	while radius < far_radius:
		var reach := maxf(radius * 0.012, 1.0)
		for spoke in spokes:
			var angle := spoke * TAU / spokes
			var x := cos(angle) * radius
			var z := sin(angle) * radius
			var height := height_at(x, z)
			var normal := Vector3(
				height - height_at(x + reach, z), reach, height - height_at(x, z + reach)).normalized()
			var color := color_at(x, z, height, normal.y, colors_used)
			if far_land != null and (absf(x) > size_x * 0.5 or absf(z) > size_z * 0.5):
				color = color.lerp(colors_used.pine_color.darkened(0.35), far_land.forest(x, z) * 0.9) # Forest floor.
			colors.append(color.srgb_to_linear())
			mixes.append(ground_mix(x, z, normal.y))
			if absf(x) < size_x * 0.5 - 0.5 and absf(z) < size_z * 0.5 - 0.5:
				height -= 6.0 # Tuck under the detailed ground.
			points.append(Vector3(x, height, z))
			normals.append(normal)
			if ring > 0:
				var next := (spoke + 1) % spokes
				var a := (ring - 1) * spokes + spoke
				var b := (ring - 1) * spokes + next
				var c := ring * spokes + spoke
				var d := ring * spokes + next
				indices.append_array([a, c, b, b, c, d])
		ring += 1
		radius *= 1.045
	return _mesh(points, normals, colors, mixes, indices)


func _mesh(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, mixes: PackedVector3Array, indices: PackedInt32Array) -> ArrayMesh:
	var soft := PackedVector2Array() # Bare earth and pebbles.
	var hard := PackedVector2Array() # Rock.
	for mix in mixes:
		soft.append(Vector2(mix.x, mix.y))
		hard.append(Vector2(mix.z, 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = soft
	arrays[Mesh.ARRAY_TEX_UV2] = hard
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
