class_name TarnholmLand
extends MapLand
## The south shore of a long mountain lake: a village in a sheltered bay, woods and hills behind it, a headland with a
## lighthouse to the east, a marsh to the west and islands to row to. North is out over the water.
##
## The story. The road over the pass comes down to the lake at one place where a cart can stand beside a boat, and that is
## why there is a village. The Elder's family built the pier and dug the well, and still weighs every catch. Eight years ago,
## one night in autumn, the lighthouse stayed dark and four boats struck the skerries. One man came back. The keeper was sent
## away; the new one has not missed a night. Nobody says whose turn it was to bring him the oil.
##
## The water. The Elder beck springs under the pass, takes the Widow's rill on its way and comes out west of the village, which
## is why the marsh lies there and the village does not. Everybody who goes to the lookout crosses it. The Cold beck, in the
## east, belongs to nobody: it runs to the lake past the last house, and people say it ran red that autumn, from the leaves.

const HALF: float = 258.0 # From the middle to where the map ends.
const LEVEL: float = -1.0
const LIGHTHOUSE := Vector2(130.0, -66.0)
const SHRINE := Vector2(-92.0, -124.0)
const SQUARE := Vector2(0.0, 42.0)
const UP_END := Vector2(5.0, 113.0) ## Where the pass road leaves the village.
const WEST_END := Vector2(-56.0, 82.0)
const HERMIT := Vector2(56.0, -190.0)
const LOOKOUT := Vector2(-128.0, 132.0)
## Bare rocks in the lake: x, z and radius.
const SKERRIES: Array[Vector3] = [Vector3(18.0, -104.0, 6.0), Vector3(30.0, -112.0, 3.5), Vector3(-26.0, -186.0, 8.0),
	Vector3(186.0, -140.0, 9.0), Vector3(172.0, -150.0, 4.5), Vector3(-186.0, -176.0, 11.0), Vector3(96.0, -122.0, 4.0)]
const NONE: Array[Vector3] = []
## Buildings that stand where they must, over the water or far out: middle, where it faces (0 is south) and plan.
## The village itself is grown in `_grow_village`.
const HOUSES: Dictionary[String, Array] = {
	"Net loft": [Vector2(-31.0, 26.0), 0.0, Vector2(8.0, 9.0)],
	"Boat shed": [Vector2(31.0, 25.5), 0.0, Vector2(9.0, 10.0)],
	"Smokehouse": [Vector2(-53.0, 31.5), 0.0, Vector2(5.4, 5.6)],
	"Hermit": [HERMIT + Vector2(2.0, 1.0), 200.0, Vector2(5.6, 5.4)],
	"Lighthouse": [LIGHTHOUSE, 0.0, Vector2(6.4, 6.4)],
	"Keeper": [LIGHTHOUSE + Vector2(-2.0, 17.0), 90.0, Vector2(7.0, 6.4)]}
const PATHS: Array[Array] = [ # Width, then the way.
	[1.8, Vector2(62.0, 37.0), Vector2(78.0, 34.0), Vector2(98.0, 26.0), Vector2(112.0, 10.0), Vector2(120.0, -10.0), Vector2(123.0, -32.0), Vector2(125.0, -46.0), Vector2(129.0, -58.0)],
	[1.8, Vector2(-66.0, 40.0), Vector2(-86.0, 38.0), Vector2(-108.0, 34.0), Vector2(-124.0, 28.0)],
	[1.7, WEST_END, Vector2(-74.0, 88.0), Vector2(-88.0, 98.0), Vector2(-104.0, 104.0), Vector2(-116.0, 118.0), LOOKOUT],
	[2.0, UP_END, Vector2(14.0, 140.0), Vector2(34.0, 166.0), Vector2(40.0, 196.0), Vector2(26.0, 226.0), Vector2(30.0, 252.0)],
	[1.5, SHRINE + Vector2(4.0, 30.0), SHRINE + Vector2(8.0, 18.0), SHRINE + Vector2(2.0, 8.0)],
	[1.4, HERMIT + Vector2(-3.0, 15.0), HERMIT + Vector2(1.0, 6.0)]]


var _heights: LandGrid


class Tarn extends LakeShape:
	var land: TarnholmLand

	func shore_at(x: float, z: float) -> float:
		var rough := land.detail_noise(x * 0.8, z * 0.8) * 9.0 + land.detail_noise(x * 2.6 + 90.0, z * 2.6) * 2.4
		# The bay: the shore steps back at the village and comes forward on both sides of it.
		var calm := smoothstep(80.0, 46.0, absf(x))
		var line := lerpf(9.0 + sin(x * 0.021 + 0.6) * 9.0, 28.0, calm)
		var away := (z - line) + rough * (1.0 - calm * 0.85)
		# The headland, narrower toward the lighthouse at its tip.
		away = _join(away, 25.0 - _to_line(Vector2(x, z), Vector2(106.0, 34.0), Vector2(129.0, -62.0)) + rough * 0.6, 14.0)
		away = _join(away, 30.0 - Vector2(x - SHRINE.x, (z - SHRINE.y) * 1.12).length() + rough * 0.8, 4.0)
		away = _join(away, 18.0 - Vector2((x - HERMIT.x) * 0.9, z - HERMIT.y).length() + rough * 0.5, 4.0)
		for rock in SKERRIES:
			away = maxf(away, rock.z - Vector2(x - rock.x, z - rock.y).length() + rough * 0.35)
		return away

	static func _join(a: float, b: float, melt: float) -> float:
		return -MapLand.smooth_min(-a, -b, melt)

	static func _to_line(spot: Vector2, from: Vector2, to: Vector2) -> float:
		return spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, from, to))


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 544
	size_z = 544
	grid = 2
	lake_level = LEVEL
	blend_from = 270.0
	blend_to = 520.0
	set_play_area(Rect2(-248.0, -215.0, 496.0, 463.0))
	var tarn := Tarn.new()
	tarn.land = self
	tarn.level = LEVEL
	tarn.measure(size_x * 0.5 + 8.0)
	lake = tarn
	_run_becks()
	_heights = LandGrid.new(_shape_at, size_x * 0.5 + 4.0, 1.0) # Before the village, which asks for heights all the time.
	for house: Array in HOUSES.values():
		var turn := deg_to_rad(house[1])
		var plan: Vector2 = house[2]
		for x in range(-2, 3):
			for z in range(-2, 4):
				keep_bare(house[0] + (Vector2(x, z) * 0.24 * plan).rotated(-turn), 1.5)
	for path: Array in PATHS:
		wear_path(PackedVector2Array(path.slice(1)), path[0])
	_grow_village(map_seed)
	keep_bare(LOOKOUT, 2.6)
	keep_clear(LOOKOUT, 9.0, 3.0)
	keep_clear(SHRINE, 13.0, 5.0)
	keep_clear(LIGHTHOUSE, 15.0, 4.0)


## Two becks and a rill, which find their own way down between the hills. None of them comes near the village.
func _run_becks() -> void:
	var village := PackedVector3Array([Vector3(0.0, 66.0, 74.0), Vector3(LOOKOUT.x, LOOKOUT.y, 14.0)])
	add_stream(_shape_at, Vector2(-46.0, 214.0), Vector2(-100.0, -14.0), 5.6, village)
	add_stream(_shape_at, Vector2(-122.0, 198.0), Vector2(-50.0, 172.0), 3.2, village)
	add_stream(_shape_at, Vector2(120.0, 196.0), Vector2(196.0, -14.0), 4.8, village)


## The story in households. Those who came first chose first.
func _grow_village(map_seed: int) -> void:
	var town := Settlement.new(self, SQUARE, map_seed + 8)
	town.bounds = 74.0
	town.sight = Vector2(0.0, -20.0) # Everybody likes to see who comes in.
	town.keep_open(SQUARE, 7.0)
	town.keep_view(SQUARE + Vector2(0.0, 4.0), LIGHTHOUSE, 4.0)
	town.add_lane("Shore lane west", SQUARE, Vector2(-66.0, 40.0), 2.8)
	town.add_lane("Shore lane east", SQUARE, Vector2(62.0, 37.0), 2.8)
	town.add_lane("Pass road", SQUARE, UP_END, 3.0)
	town.add_lane("Upper lane", Vector2(3.0, 78.0), WEST_END, 2.2)
	town.add_lane("Hill lane", Vector2(3.0, 78.0), Vector2(47.0, 74.0), 2.2)
	town.add_lane("Net steps", Vector2(-36.0, 41.0), Vector2(-34.0, 79.0), 1.8)
	town.want("Elder", "Her family owns the pier and the well and weighs every catch: the largest house, straight above the square", Vector2(14.0, 8.0), {"purpose": "hall", "heart": 1.5, "view": 1.2, "crowd": -0.3})
	town.want("The Silver Pike", "Carters wait here for boats, and boats for carters. The balcony looks down the pier", Vector2(14.0, 9.6), {"purpose": "inn", "heart": 1.6, "view": 1.0})
	town.want("Fishmonger", "Buys at the Elder's weight and sells up the pass", Vector2(8.2, 7.4), {"purpose": "shop", "heart": 1.4})
	town.want("Chandler", "Rope, tar and lamp oil. He says the oil was delivered that night", Vector2(10.6, 7.2), {"purpose": "shop", "heart": 0.7, "on": "Shore lane east"})
	town.want("Red house", "Builds the boats, and can see the shed from the kitchen", Vector2(9.2, 8.0), {"on": "Shore lane east", "view": 0.6})
	town.want("White cottage", "Mends nets for everyone who still goes out", Vector2(9.4, 6.8), {"on": "Shore lane west", "view": 0.6})
	town.want("Blue cottage", "Two sons went out that night. Their mother still lays the table for four", Vector2(7.2, 7.8), {"on": "Shore lane west", "view": 1.0, "crowd": -0.3})
	town.want("Weaver", "Learned the loom when her husband did not come back. Her door looks at the skerries", Vector2(8.4, 7.0), {"view": 1.2, "on": "Upper lane"})
	town.want("Green cottage", "Takes fish over the pass and brings back flour, so the cart stands by the road", Vector2(9.8, 6.8), {"on": "Pass road", "high": 0.4})
	town.want("Ochre cottage", "Six people, one room, and the newest roof in the village", Vector2(7.4, 7.6), {"crowd": 1.2, "heart": 0.5, "on": "Hill lane"})
	town.want("Old captain", "The man who came back. He built again as far from the water as the village goes", Vector2(9.0, 8.2), {"high": 1.5, "heart": -0.8, "crowd": -0.8, "view": -0.8})
	town.grow()
	settlement = town


## 1 on the sides of a square with round corners.
func edge_distance(x: float, z: float) -> float:
	var across := x * x / (HALF * HALF)
	var along := z * z / (HALF * HALF)
	return pow(across * across + along * along, 0.25)


func height_at(x: float, z: float) -> float:
	var level := _heights.at(x, z) if _heights != null and _heights.covers(x, z) else _shape_at(x, z)
	level = break_out(level, x, z)
	return level if settlement == null else settlement.shape(level, x, z)


func _shape_at(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	var hills := _noise.get_noise_2d(x * 0.33 + 40.0, z * 0.33) * 15.0 + _noise.get_noise_2d(x, z) * 2.2
	# The village climbs from the shore, and the woods go on behind it.
	var inland := smoothstep(92.0, 250.0, z + 0.1 * absf(x))
	var tame := 1.0 - smoothstep(64.0, 112.0, maxf(absf(x), z * 0.98))
	var level := 0.95 + 9.0 * smoothstep(0.0, 1.0, (z - 40.0) / 96.0) + _noise.get_noise_2d(x * 0.7, z * 0.7) * 0.5
	level += (1.0 - tame) * (maxf(hills * 0.55 + 2.0, -0.4) * smoothstep(-10.0, 60.0, z)) + inland * (24.0 + hills * 0.7)
	level += 23.0 * _bump(spot, LOOKOUT, 74.0)
	# The headland climbs toward the lighthouse, and the islands have hills of their own.
	if z < 26.0:
		level += 8.5 * (1.0 - smoothstep(6.0, 30.0, Tarn._to_line(spot, Vector2(118.0, -8.0), LIGHTHOUSE))) * smoothstep(26.0, -44.0, z)
		level += 5.5 * _bump(spot, SHRINE, 30.0) + 2.6 * _bump(spot, HERMIT, 22.0)
	for rock in (SKERRIES if z < -90.0 else NONE):
		level += rock.z * 0.32 * _bump(spot, Vector2(rock.x, rock.y), rock.z * 1.3)
	return settle(cut_streams(lake.carve(level, x, z), x, z), x, z)


static func _bump(spot: Vector2, middle: Vector2, wide: float) -> float:
	var share := maxf(1.0 - spot.distance_squared_to(middle) / (wide * wide), 0.0)
	return share * share * (3.0 - 2.0 * share)


## Trees stand in woods, thicker toward the hills, and leave meadows, the village and the views open.
func blocks_view(x: float, z: float) -> bool:
	if settlement != null and settlement.in_view(Vector2(x, z)):
		return true
	if Vector2(x, z - 52.0).length() < 72.0:
		return absf(x) < 54.0 or z < 45.0 or detail_noise(x * 3.0, z * 3.0) < 0.1
	if z < -20.0: # Islands and headland: a few trees, never at their seaward end.
		return detail_noise(x * 4.0, z * 4.0 + 70.0) < 0.0
	return detail_noise(x * 0.5 + 300.0, z * 0.5) + smoothstep(100.0, 230.0, z) * 0.34 < 0.06


## Rock breaks out in the hills: not in the village, on the headland or on the islands.
func blocks_form(x: float, z: float) -> bool:
	return z < 30.0 or Vector2(x, z - 58.0).length() < 88.0


## Skerries are bare stone.
func ground_mix(x: float, z: float, upness: float) -> Vector3:
	var mix := super(x, z, upness)
	if mix.x > 0.0 and z > 20.0 and absf(x) < 70.0 and z < 106.0: # The village's streets are strewn with gravel.
		var gravel := mix.x * smoothstep(-0.25, 0.15, detail_noise(x * 4.0, z * 4.0 + 20.0)) * 0.3
		mix = Vector3(mix.x - gravel, maxf(mix.y, gravel), mix.z)
	for rock in (SKERRIES if z < -90.0 else NONE):
		mix.z = maxf(mix.z, 1.0 - smoothstep(rock.z - 1.0, rock.z + 3.0, Vector2(x - rock.x, z - rock.y).length()))
	return mix


func is_bare(spot: Vector2) -> bool:
	for rock in (SKERRIES if spot.y < -90.0 else NONE):
		if Vector2(rock.x, rock.y).distance_squared_to(spot) < rock.z * rock.z:
			return true
	return super(spot)


## Spruces fill the slopes beyond the edge of the map.
func far_tree_spot(random: RandomNumberGenerator) -> Vector2:
	var spot := Vector2(random.randf_range(-272.0, 272.0), random.randf_range(20.0, 272.0))
	if edge_distance(spot.x, spot.y) < 0.985 or lake.from_shore(spot.x, spot.y) < 5.0:
		return Vector2.INF
	return spot


## Called by the map once the far land is known, because the hills run on into it.
func measure() -> void:
	_heights.renew(_shape_at, blend_from - 2.0)
