class_name GranvaleLand
extends MapLand
## A worked-out quarry in red rock, where Granvale hides. Every hollow was dug, or worn, for a reason:
## the town stands in the first cut and the wreck fields in the second, open to the plain where Oreskos lies;
## the Deep Cut in the west is where they struck water; the Shelves in the east are the slope where the useless rock was
## tipped, and where those who came last have built; and the Dry Road in the south is how anybody gets here.

const LOWLAND: float = -30.0
const PLAIN: float = -36.0 ## Height of the great plain around it all.
const DROP: float = 98.0 ## Metres north of the middle where the ground falls away.
## Where the city stands, seen from the middle of the town.
const CITY := Vector3(0.0, -30.0, -2150.0)
const CITY_SIZE: float = 2.1
## Hollows that melt together into the quarry: x, z, and their reach along each.
const HOLLOWS: Array[Vector4] = [Vector4(0.0, 12.0, 55.0, 64.0), Vector4(0.0, -76.0, 74.0, 46.0),
	Vector4(-128.0, 28.0, 48.0, 54.0), Vector4(132.0, -14.0, 50.0, 53.0), Vector4(-10.0, 118.0, 32.0, 25.0)]
## Cuts that join them, as half their width and then their way.
const DEEP_CUT_WAY: Array = [11.0, Vector2(-8.0, 58.0), Vector2(-40.0, 68.0), Vector2(-72.0, 66.0), Vector2(-100.0, 48.0)]
const SHELF_WAY: Array = [12.0, Vector2(54.0, -78.0), Vector2(84.0, -74.0), Vector2(104.0, -56.0), Vector2(118.0, -34.0)]
const DRY_ROAD: Array = [13.0, Vector2(0.0, 60.0), Vector2(5.0, 92.0), Vector2(-10.0, 118.0), Vector2(-4.0, 146.0), Vector2(16.0, 172.0), Vector2(12.0, 196.0), Vector2(-14.0, 230.0), Vector2(-40.0, 290.0)]
const CARAVANS := Vector2(-10.0, 118.0) ## Where the Dry Road widens and strangers have to stop.
const BARRICADE := Vector2(13.6, 169.0) ## Nobody comes in or out beyond this.
const POND := Vector4(-138.0, 22.0, 25.0, 31.0) ## The drowned pit: its middle and its reach.
const POND_LEVEL: float = -4.0
const PUMP_BENCH := Vector2(-111.0, -6.0) ## A ledge the quarry left standing, above the water.
const SORTING := Vector2(114.0, -28.0) ## The yard at the foot of the Shelves.
const AROUND: Array[Vector2] = [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1)]
const TOWN := Rect2(-42.0, -50.0, 84.0, 100.0)
const YARD := Vector2(0.0, 6.0) ## The middle of the open yard where the lanes meet, around the great boiler.


var _edges: LandGrid
var _heights: LandGrid
var _feet: LandGrid


## The pit filled in one night, to the height the old water had always had.
class Pond extends LakeShape:
	var land: GranvaleLand

	func shore_at(x: float, z: float) -> float:
		# A quarry has straight sides and cut corners, not a round shore.
		var out := Vector2(absf(x - POND.x) / POND.z, absf(z - POND.y) / POND.w)
		var away := pow(pow(out.x, 4.0) + pow(out.y, 4.0), 0.25) - 1.0
		return away * 27.0 + land.detail_noise(x * 2.0, z * 2.0 + 60.0) * 2.0


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 408
	size_z = 408
	grid = 2
	far_level = PLAIN
	wall_height = 21.0
	blend_from = 225.0
	set_play_area(Rect2(-185.0, -94.0, 370.0, 270.0))
	_edges = LandGrid.new(_edge_at, size_x * 0.5 + 6.0, 1.0)
	var pond := Pond.new()
	pond.land = self
	pond.is_pond = true
	pond.level = POND_LEVEL
	pond.beach = 5.0
	pond.beach_slope = 0.2
	pond.deep_from = 1.5
	pond.deep_to = 8.0
	pond.depth = 3.8
	pond.measure(size_x * 0.5 + 6.0)
	lake = pond
	_settle_shelves(map_seed)
	for way: Array in [DEEP_CUT_WAY, SHELF_WAY, DRY_ROAD]: # Wheels have kept them bare.
		var points := PackedVector2Array(way.slice(1))
		if way == DRY_ROAD:
			points = points.slice(0, 7)
		elif way == SHELF_WAY:
			points = points.slice(0, 3)
		wear_path(_rounded(points), 5.0)
	keep_bare(CARAVANS, 13.0)
	keep_bare(Vector2(-104.0, 44.0), 9.0)


## The Shelves: whoever came after the town was full built on the spoil heap, one ledge of borrowed stone above the other.
## The first to come live beside the yard where the scrap is sorted. The last live highest, farthest from the great boiler.
func _settle_shelves(map_seed: int) -> void:
	var town := Settlement.new(self, SORTING, map_seed + 4)
	town.plinth = 0.7 # The models' own footings go no deeper.
	town.bounds = 60.0
	town.sight = SORTING
	town.keep_open(SORTING, 9.0)
	town.add_lane("Scrap road", Vector2(96.0, -62.0), SORTING, 4.0)
	town.add_lane("Shelf way", SORTING, Vector2(160.0, -34.0), 2.8)
	town.add_lane("Water carriers' way", SORTING, Vector2(128.0, 27.0), 2.6)
	town.add_lane("High shelf", Vector2(160.0, -34.0), Vector2(166.0, 4.0), 2.2)
	town.add_lane("Last lane", Vector2(128.0, 27.0), Vector2(166.0, 4.0), 2.2)
	var homes: Array[Array] = [ # Which model, who, why, and what they wish for.
		["home_2", "Scale house", "Weighs what the sorters bring and says what it is worth: the largest house, right on the yard", {"heart": 1.7, "view": 1.0}],
		["home_6", "Copper house", "Sorts the copper, which is what the city still buys back", {"heart": 1.3, "view": 0.6}],
		["home_4", "Widow Marr", "Her husband went down with the night shift. The town gave her the first plot on the spoil", {"heart": 0.9, "on": "Water carriers' way"}],
		["home_0", "Water carriers", "No pipe reaches the Shelves, so two brothers carry it up and live where the climb begins", {"heart": 0.8, "on": "Water carriers' way", "lane": 1.0}],
		["home_1", "The long family", "Four generations, one storey added for each", {"crowd": 0.8, "on": "Shelf way"}],
		["home_5", "Tinker", "Mends what the sorters pull out whole, before the scale house sees it", {"crowd": 1.0, "lane": 1.0, "on": "Shelf way"}],
		["home_3", "Lamp maker", "Made the lamps on the memorial. Lives where the light is longest", {"high": 0.9}],
		["home_6", "Two sisters", "Dismissed from a kitchen in Oreskos; their window faces away from it", {"view": -0.6, "crowd": 0.4}],
		["home_4", "Old driller", "Heard the water behind the rock and said so. Speaks to nobody now", {"high": 1.1, "crowd": -0.9, "heart": -0.6}],
		["home_5", "Rail walkers", "Pick up what falls off the train before it is light", {"crowd": 0.6}],
		["home_1", "The night cooks", "Feed the sorters before the sun is up; the smoke has blackened the wall", {"heart": 1.2, "crowd": 0.8}],
		["home_4", "Glass picker", "Keeps every whole pane that comes down the chute", {"crowd": 1.0}],
		["home_5", "Three orphans", "Their fathers were on the night shift. The street feeds them", {"crowd": 1.2}],
		["home_0", "Bone setter", "The chute breaks more hands than the quarry did", {"heart": 0.9, "crowd": 0.6}],
		["home_6", "Rag house", "Washes and mends what the city wears out", {"crowd": 1.0}],
		["home_2", "The old foreman", "Signed the order to dig deeper. Pays for the lamps, and nobody asks him why", {"high": 0.8, "view": 0.8}],
		["home_3", "Card house", "Where wages go", {"crowd": 1.0, "lane": 1.0}],
		["home_3", "Newcomers", "Came up the Dry Road a month before it was closed", {"high": 0.7, "heart": -0.8, "on": "Last lane"}]]
	for home in homes:
		town.want(home[1], home[2], Vector2(10.0, 8.4), home[3])
		town.plots[-1].model = home[0]
	town.grow()
	settlement = town


## The same way with its bends rounded off, as wheels leave them.
static func _rounded(points: PackedVector2Array) -> PackedVector2Array:
	for turn in 3:
		var softer := PackedVector2Array([points[0]])
		for index in points.size() - 1:
			softer.append(points[index].lerp(points[index + 1], 0.25))
			softer.append(points[index].lerp(points[index + 1], 0.75))
		softer.append(points[-1])
		points = softer
	return points


func edge_distance(x: float, z: float) -> float:
	return _edges.at(x, z) if _edges != null and _edges.covers(x, z) else _edge_at(x, z)


func _edge_at(x: float, z: float) -> float:
	var nearest := INF
	for hollow in HOLLOWS:
		var away := Vector2((x - hollow.x) / hollow.z, (z - hollow.y) / hollow.w).length()
		nearest = away if nearest == INF else smooth_min(nearest, away, 0.25)
	for way: Array in [DEEP_CUT_WAY, SHELF_WAY, DRY_ROAD]:
		var near := INF
		for index in range(1, way.size() - 1):
			near = minf(near, Vector2(x, z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x, z), way[index], way[index + 1])))
		nearest = smooth_min(nearest, near / float(way[0]), 0.3)
	return nearest + _noise.get_noise_2d(x * 1.4, z * 1.4 + 200.0) * 0.07


## Behind the barricade the Dry Road goes on, but nobody does.
func can_stand(x: float, z: float) -> bool:
	return super(x, z) and z < BARRICADE.y - 3.0


func from_drop(x: float, z: float) -> float:
	return z + DROP + _noise.get_noise_2d(x * 1.3, 700.0) * 7.0


func wall_at(x: float, z: float) -> float:
	return smoothstep(0.92, 1.07, edge_distance(x, z))


## 1 in the lanes of the town, 0 out in the wreck fields.
func in_town(x: float, z: float) -> float:
	return smoothstep(-54.0, -46.0, z) * (1.0 - smoothstep(70.0, 84.0, z)) * (1.0 - smoothstep(62.0, 74.0, absf(x))) + 0.85 * on_shelves(x, z)


## Trodden, sooty ground between the houses on the spoil heap.
func on_shelves(x: float, z: float) -> float:
	return 0.0 if x < 74.0 else 1.0 - smoothstep(34.0, 46.0, Vector2(x - 134.0, (z + 18.0) * 0.95).length())


## The quarry before anybody built on the Shelves is worked out once. What they dug is added sharply on top.
func measure() -> void:
	_heights = LandGrid.new(_quarry_at, size_x * 0.5 + 6.0, 1.0)
	_feet = LandGrid.new(_find_foot, size_x * 0.5 + 6.0, grid)


func height_at(x: float, z: float) -> float:
	var level := _heights.at(x, z) if _heights != null and _heights.covers(x, z) else _quarry_at(x, z)
	level = break_out(level, x, z)
	return level if settlement == null or x < 74.0 else settlement.shape(level, x, z)


func _quarry_at(x: float, z: float) -> float:
	var is_far := Vector2(x, z).length_squared() > 160000.0 # Out here nothing of the quarry is left to work out.
	var level := _noise.get_noise_2d(x * 1.3, z * 1.3) * lerpf(1.7, 0.1, in_town(x, z))
	level *= smoothstep(11.0, 16.0, Vector2(x, z).distance_to(YARD)) # Flagstones lie flat.
	level += 2.2 * smoothstep(50.0, 68.0, z) * (1.0 if x > -78.0 else 0.0) + 3.4 * smoothstep(78.0, 112.0, z) + 3.0 * smoothstep(124.0, 168.0, z) # The way in comes down a slope.
	if x < -64.0 and not is_far:
		level = lerpf(level, POND_LEVEL + 1.7 + _noise.get_noise_2d(x * 1.3, z * 1.3) * 0.6, smoothstep(-70.0, -98.0, x)) # And goes down to the water.
		level = lake.carve(level, x, z)
	elif x > 74.0 and not is_far:
		# Spoil lies as it was tipped: steepest where the wagons stopped, and running out into the yard.
		var spoil := smoothstep(0.0, 1.0, (x - 116.0 + (z + 28.0) * 0.12) / 46.0)
		level += spoil * 15.0
	var wall := 1.0 if is_far else wall_at(x, z)
	if wall > 0.0:
		level += wall * wall_height * (1.0 + 0.35 * _noise.get_noise_2d(x * 0.9, z * 0.9 + 900.0))
	var drop := 1.0 - smoothstep(-10.0, 0.5, from_drop(x, z))
	if drop > 0.0:
		level = lerpf(level, LOWLAND + _noise.get_noise_2d(x * 0.2, z * 0.2) * 5.0, drop)
	return settle(level, x, z)


## Sand has drifted in where nobody sweeps.
func loose_at(x: float, z: float) -> float:
	if Vector2(x, z).length() > 290.0 or bareness(Vector2(x, z)) > 0.4 or lake.from_shore(x, z) < 6.0:
		return 0.0
	var drifted := smoothstep(-0.02, 0.2, _noise.get_noise_2d(x * 0.9 - 400.0, z * 0.9))
	return drifted * (1.0 - in_town(x, z)) * (1.0 - maxf(wall_at(x, z), _at_foot(x, z)))


func clay_at(x: float, z: float) -> float:
	if Vector2(x, z).length() > 290.0 or bareness(Vector2(x, z)) > 0.4:
		return 0.0
	return smoothstep(0.1, 0.26, _noise.get_noise_2d(x * 0.8 + 2000.0, z * 0.8)) * (1.0 - in_town(x, z)) * (1.0 - maxf(wall_at(x, z), _at_foot(x, z))) * (1.0 - loose_at(x, z))


func color_at(x: float, z: float, height: float, upness: float, colors: MapColors) -> Color:
	var tint := smoothstep(-0.3, 0.3, _noise.get_noise_2d(x * 0.8, z * 0.8 + 300.0))
	var color := colors.grass_color.lerp(colors.dry_grass_color, tint)
	var away := Vector2(x, z).length()
	if away < 300.0:
		color = color.lerp(Color("c9a578"), loose_at(x, z) * 0.6)
		color = color.lerp(Color("9a8068"), clay_at(x, z) * 0.7)
		var town := in_town(x, z)
		# Trodden, sooty earth, palest down the middle of the street, with old oil in the yards.
		color = color.lerp(colors.earth_color, town * 0.85)
		var street := (1.0 - smoothstep(2.0, 5.5, absf(x) + _noise.get_noise_2d(x * 4.0, z * 4.0) * 3.0)) * smoothstep(-90.0, -70.0, z)
		color = color.lerp(Color("a48a6c"), street * 0.55)
		color = color.lerp(Color("a48a6c"), bareness(Vector2(x, z)) * 0.6 * (1.0 - town))
		color = color.lerp(colors.shore_color.darkened(0.15), _lake_shore(x, z) * 0.8)
		color = color.lerp(Color("ad9272"), bareness(Vector2(x, z)) * 0.75 * on_shelves(x, z))
		var oil := smoothstep(0.12, 0.3, _noise.get_noise_2d(x * 3.2 + 77.0, z * 3.2)) * town
		color = color.lerp(Color("3a2f29"), oil * 0.6)
	else:
		color = color.lerp(colors.far_mountain_color, smoothstep(300.0, 1800.0, away) * 0.6)
	return color.lerp(colors.cliff_color, maxf(1.0 - smoothstep(0.66, 0.86, upness), _at_foot(x, z)))


func ground_mix(x: float, z: float, upness: float) -> Vector3:
	var pebbles := smoothstep(0.02, 0.25, _noise.get_noise_2d(x * 1.1 + 1200.0, z * 1.1)) * 0.5 if Vector2(x, z).length() < 260.0 else 0.0
	var bare := bareness(Vector2(x, z)) * (1.0 - in_town(x, z))
	return Vector3(bare, maxf(pebbles * (1.0 - bare), _lake_shore(x, z)), maxf(1.0 - smoothstep(0.7, 0.86, upness), _at_foot(x, z)))


## Where the walls begin, the ground is rock too. It asks one grid step ahead on all sides: between two points of the ground a wall may rise
## ten metres, and the sand at its foot would run up all of it in pale tongues between the slabs.
func _at_foot(x: float, z: float) -> float:
	return _feet.at(x, z) if _feet != null and _feet.covers(x, z) else 0.0


func _find_foot(x: float, z: float) -> float:
	if edge_distance(x, z) < 0.72:
		return 0.0
	var wall := wall_at(x, z)
	var ahead := 0.0
	for way: Vector2 in AROUND:
		ahead = maxf(ahead, wall_at(x + way.x * grid, z + way.y * grid))
	return smoothstep(0.02, 0.1, maxf(wall, ahead)) * (1.0 - smoothstep(0.86, 0.97, wall))


## Dry tufts only out where people seldom tread.
func is_bare(spot: Vector2) -> bool:
	return in_town(spot.x, spot.y) > 0.1 or loose_at(spot.x, spot.y) > 0.5 or super(spot)


## Bushes, boulders and grass stay out of the town and off the Shelves.
func is_clear(spot: Vector2, kind: Growth) -> bool:
	return in_town(spot.x, spot.y) < 0.3 and super(spot, kind)


func blocks_view(x: float, z: float) -> bool:
	return absf(x) < 9.0 or z < -50.0 or in_town(x, z) > 0.0 or settlement.in_view(Vector2(x, z))


## Pillars of harder rock that the quarrymen worked around: only where nobody lives.
func blocks_form(x: float, z: float) -> bool:
	return in_town(x, z) > 0.0 or x > 60.0 or (absf(x) < 40.0 and z < 0.0) or Vector2(x, z).distance_to(CARAVANS) < 20.0 or lake.from_shore(x, z) < 7.0
