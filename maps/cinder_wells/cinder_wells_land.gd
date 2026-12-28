class_name CinderWellsLand
extends MapLand
## Wide dry plains around a small town. Two roads, a dry riverbed, a salt flat, dunes and rock
## mesas. A low rim of sand and boulders closes the plains off without hiding the horizon.

## Where the plains end, in metres from the middle.
const RADIUS: float = 315.0
const TOWN: float = 62.0
## The ground is measured this many metres apart. The plains are too wide for every metre.
const STEP: int = 2
const SALT := Vector2(-158.0, 34.0)
const SALT_SIZE: float = 62.0
const DUNES := Vector2(178.0, 188.0)
const DUNES_SIZE: float = 92.0
## The riverbed runs from west to east, north of the town.
const BED_DEPTH: float = 5.0
const BED_HALF: float = 5.0
const BANKS: float = 17.0
## Rock mesas: x, z, radius and height.
const MESAS: Array[Vector4] = [
	Vector4(-168.0, -168.0, 34.0, 42.0), Vector4(182.0, -186.0, 26.0, 33.0), Vector4(226.0, 74.0, 30.0, 27.0),
	Vector4(-228.0, 142.0, 23.0, 36.0), Vector4(82.0, -248.0, 15.0, 21.0), Vector4(-108.0, 238.0, 17.0, 23.0),
	Vector4(-252.0, -62.0, 14.0, 19.0)]


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 680
	size_z = 680
	set_play_area(Rect2(-285.0, -285.0, 570.0, 570.0))


## Middle of the road that runs from south to north, through the town.
func road_x(z: float) -> float:
	return sin(z * 0.045) * 2.4 + sin(z * 0.013) * 24.0 * smoothstep(64.0, 150.0, absf(z))


## Middle of the road that leaves the town to the east.
func road_z(x: float) -> float:
	return sin(x * 0.017) * 20.0 * smoothstep(60.0, 150.0, x)


## Metres to the middle of the nearest road.
func from_road(x: float, z: float) -> float:
	var near := absf(x - road_x(z))
	if x > 0.0:
		near = minf(near, absf(z - road_z(x)))
	return near


func bed_z(x: float) -> float:
	return -118.0 + sin(x * 0.019) * 21.0 + sin(x * 0.047 + 1.0) * 6.0


func from_bed(x: float, z: float) -> float:
	return absf(z - bed_z(x)) + _noise.get_noise_2d(x * 1.5, z * 1.5 + 90.0) * 3.0


func edge_distance(x: float, z: float) -> float:
	return Vector2(x, z).length() / RADIUS + _noise.get_noise_2d(x * 0.3 + 300.0, z * 0.3) * 0.03


func salt(x: float, z: float) -> float:
	return 1.0 - smoothstep(SALT_SIZE * 0.72, SALT_SIZE * 1.3, Vector2(x, z).distance_to(SALT) + _noise.get_noise_2d(x, z + 70.0) * 16.0)


func dunes(x: float, z: float) -> float:
	return 1.0 - smoothstep(DUNES_SIZE * 0.45, DUNES_SIZE, Vector2(x, z).distance_to(DUNES))


func height_at(x: float, z: float) -> float:
	var away := Vector2(x, z).length()
	if away > 420.0:
		return _rim(x, z) + _broad.get_noise_2d(x * 1.6, z * 1.6) * 70.0 * smoothstep(420.0, 1500.0, away) + mountains(x, z) * _city_gap(x, z)
	var open := smoothstep(TOWN - 8.0, TOWN + 45.0, away)
	var by_road := smoothstep(3.5, 15.0, from_road(x, z))
	var level := _noise.get_noise_2d(x * 0.22 + 800.0, z * 0.22) * 8.0 * open
	level += _noise.get_noise_2d(x, z) * lerpf(0.25, 2.2, open * by_road)
	var drifts := dunes(x, z)
	if drifts > 0.0:
		level = lerpf(level, _dune(x, z), drifts * smoothstep(8.0, 26.0, from_road(x, z)))
	level = lerpf(level, -1.4, salt(x, z))
	var bed := from_bed(x, z)
	if bed < BANKS:
		level -= BED_DEPTH * (1.0 - smoothstep(BED_HALF, BANKS, bed))
	for mesa in MESAS:
		var foot := Vector2(x - mesa.x, z - mesa.y).length() - mesa.z
		if foot < 22.0: # Rubble piled against the rock.
			level += 5.0 * pow(1.0 - clampf((foot + 2.0) / 24.0, 0.0, 1.0), 2.0)
	return level + _rim(x, z)


## The mountains part to the north, where the city stands.
func _city_gap(x: float, z: float) -> float:
	return smoothstep(0.42, 0.75, absf(angle_difference(atan2(z, x), atan2(-1080.0, -150.0))))


## Long crests, steep on the side away from the wind.
func _dune(x: float, z: float) -> float:
	var along := (x * 0.8 + z * 0.6 + _noise.get_noise_2d(x * 0.5, z * 0.5) * 34.0) / 41.0
	var wave := along - floorf(along)
	var crest := smoothstep(0.0, 0.66, wave) * (1.0 - smoothstep(0.66, 1.0, wave))
	return crest * (5.2 + _noise.get_noise_2d(x * 0.4 + 50.0, z * 0.4) * 4.0)


## The low rise that ends the plains, sinking away again beyond them.
func _rim(x: float, z: float) -> float:
	var edge := edge_distance(x, z)
	if edge < 0.84 or edge > 1.6:
		return 0.0
	return smoothstep(0.84, 0.99, edge) * (1.0 - smoothstep(1.02, 1.55, edge)) * (8.0 + _noise.get_noise_2d(x * 0.5, z * 0.5 + 500.0) * 7.0)


func color_at(x: float, z: float, height: float, upness: float, colors: MapColors) -> Color:
	var away := Vector2(x, z).length()
	var tint := smoothstep(-0.25, 0.3, _noise.get_noise_2d(x * 0.5, z * 0.5 + 300.0))
	var color := colors.grass_color.lerp(colors.dry_grass_color, tint)
	if away < 420.0:
		color = color.lerp(Color("e3ab6a"), dunes(x, z) * 0.75)
		color = color.lerp(Color("d9cdb4"), salt(x, z) * 0.9)
		color = color.lerp(colors.shore_color, 1.0 - smoothstep(4.0, 12.0, from_bed(x, z)))
		# Packed, dusty roads with darker wheel ruts.
		var road := from_road(x, z)
		if road < 7.0 or away < TOWN:
			var packed := maxf(1.0 - smoothstep(2.8, 5.4, road + _noise.get_noise_2d(x * 4.0, z * 4.0) * 1.6), (1.0 - smoothstep(TOWN - 26.0, TOWN, away)) * 0.65)
			color = color.lerp(colors.earth_color.lightened(0.18), packed * 0.8)
	else:
		var far := smoothstep(420.0, 1800.0, away)
		color = color.lerp(colors.far_mountain_color, far * 0.65)
	return color.lerp(colors.cliff_color, 1.0 - smoothstep(0.66, 0.86, upness))


func ground_mix(x: float, z: float, upness: float) -> Vector3:
	var away := Vector2(x, z).length()
	var pebbles := 0.0
	if away < 420.0:
		pebbles = (1.0 - smoothstep(3.0, 9.0, from_bed(x, z))) * 0.9
	return Vector3(0.0, pebbles, 1.0 - smoothstep(0.7, 0.86, upness))


## Dry tufts grow in drifts, never on roads, salt, dunes or in the town.
func is_bare(spot: Vector2) -> bool:
	if spot.length() < TOWN + 4.0 or from_road(spot.x, spot.y) < 5.0 or salt(spot.x, spot.y) > 0.25 or dunes(spot.x, spot.y) > 0.3:
		return true
	return _noise.get_noise_2d(spot.x * 0.9 + 60.0, spot.y * 0.9) < 0.02 or super(spot)


## Whether big things may stand here: off the roads, out of the town and clear of the mesas.
func is_open(spot: Vector2, margin: float) -> bool:
	if spot.length() < TOWN + 10.0 + margin or not can_stand(spot.x, spot.y) or from_road(spot.x, spot.y) < 6.0 + margin:
		return false
	for mesa in MESAS:
		if spot.distance_to(Vector2(mesa.x, mesa.y)) < mesa.z * 1.25 + margin:
			return false
	return is_clear(spot, Growth.TREE)
