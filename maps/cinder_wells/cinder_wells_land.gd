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

## The giant skeleton, and which way it lies. Sand has piled up against its skull and flank.
const TITAN := Vector3(-62.0, 0.5, -212.0)
## Hard-packed sand drifts that make good jumps: x, z, the way they face in radians (0 is north), and height.
const RAMPS: Array[Vector4] = [
	Vector4(62.0, -88.0, 0.0, 3.6), Vector4(-96.0, -106.0, 0.0, 3.6), Vector4(-150.0, 104.0, 0.9, 3.0),
	Vector4(-214.0, 40.0, 3.4, 3.4), Vector4(66.0, 168.0, 0.5, 3.2), Vector4(196.0, 6.0, 1.4, 3.6),
	Vector4(132.0, -212.0, -1.2, 3.4), Vector4(-66.0, 192.0, -0.5, 3.0), Vector4(24.0, 246.0, 1.2, 3.2),
	Vector4(-116.0, -44.0, 1.3, 2.8)]


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 680
	size_z = 680
	grid = STEP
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


## Sand drifts shaped by the wind: a long climb that steepens, and a sudden drop behind.
func _ramps(x: float, z: float) -> float:
	var total := 0.0
	for ramp in RAMPS:
		var way := Vector2(x - ramp.x, z - ramp.y)
		if way.length_squared() > 1000.0:
			continue
		var ahead := Vector2(-sin(ramp.z), -cos(ramp.z))
		var across := absf(way.dot(Vector2(-ahead.y, ahead.x)))
		var along := way.dot(ahead) - across * across * 0.022
		var climb := pow(clampf((along + 23.0) / 23.0, 0.0, 1.0), 1.7)
		total += ramp.w * climb * (1.0 - smoothstep(0.2, 6.0, along)) * (1.0 - smoothstep(4.5, 13.0, across))
	return total


## Metres from the path that riders take over the nearest ramp.
func from_ramp(spot: Vector2) -> float:
	var nearest := INF
	for ramp in RAMPS:
		var ahead := Vector2(-sin(ramp.z), -cos(ramp.z))
		var middle := Vector2(ramp.x, ramp.y)
		nearest = minf(nearest, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, middle - ahead * 52.0, middle + ahead * 40.0)))
	return nearest


## Stony plains, where the wind has blown the sand away.
func gravel(x: float, z: float) -> float:
	var stony := smoothstep(0.08, 0.24, _noise.get_noise_2d(x * 0.55 + 1200.0, z * 0.55))
	for mesa in MESAS: # Rubble around the rocks.
		stony = maxf(stony, 1.0 - smoothstep(4.0, 20.0, Vector2(x - mesa.x, z - mesa.y).length() - mesa.z * 1.2))
	return stony * (1.0 - smoothstep(0.05, 0.6, _ramps(x, z))) * (1.0 - dunes(x, z)) * (1.0 - salt(x, z)) * smoothstep(4.0, 10.0, from_road(x, z))


func loose_at(x: float, z: float) -> float:
	var away := Vector2(x, z).length()
	if away > 420.0:
		return 0.0
	var drifted := smoothstep(-0.1, 0.12, _noise.get_noise_2d(x * 0.5 - 400.0, z * 0.5 + 200.0))
	drifted = maxf(drifted, maxf(dunes(x, z), smoothstep(0.1, 0.8, _ramps(x, z)))) * (1.0 - gravel(x, z)) * (1.0 - clay_at(x, z)) * (1.0 - salt(x, z))
	return drifted * smoothstep(3.0, 6.5, from_road(x, z)) * smoothstep(TOWN - 6.0, TOWN + 14.0, away)


func clay_at(x: float, z: float) -> float:
	var away := Vector2(x, z).length()
	if away > 420.0:
		return 0.0
	var pans := smoothstep(0.17, 0.27, _noise.get_noise_2d(x * 0.6 + 2000.0, z * 0.6 - 700.0)) * smoothstep(TOWN, TOWN + 25.0, away) * (1.0 - smoothstep(0.05, 0.6, _ramps(x, z)))
	var bed := (1.0 - smoothstep(3.0, 7.0, from_bed(x, z))) * 0.9
	return maxf(maxf(pans * (1.0 - dunes(x, z)), bed), salt(x, z)) * smoothstep(3.0, 6.0, from_road(x, z))


func height_at(x: float, z: float) -> float:
	var away := Vector2(x, z).length()
	if away > 420.0:
		return _rim(x, z) + _broad.get_noise_2d(x * 1.6, z * 1.6) * 70.0 * smoothstep(420.0, 1500.0, away) + mountains(x, z) * _city_gap(x, z)
	var open := smoothstep(TOWN - 8.0, TOWN + 45.0, away)
	var by_road := smoothstep(3.5, 15.0, from_road(x, z))
	var level := _noise.get_noise_2d(x * 0.22 + 800.0, z * 0.22) * 8.0 * open
	level += _noise.get_noise_2d(x, z) * lerpf(0.25, 2.2, open * by_road)
	level += _ramps(x, z)
	var bones := Vector2(x - TITAN.x, z - TITAN.z).rotated(TITAN.y)
	if bones.length_squared() < 2500.0:
		level *= smoothstep(16.0, 34.0, Vector2(bones.x, maxf(absf(bones.y) - 22.0, 0.0)).length()) # Level ground to lie on.
		level += 1.5 * exp(-(Vector2(bones.x - 5.5, bones.y + 24.0) / Vector2(3.6, 7.0)).length_squared())
		level += 1.1 * exp(-(Vector2(bones.x + 4.5, bones.y - 6.0) / Vector2(3.0, 13.0)).length_squared())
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
	return crest * (6.6 + _noise.get_noise_2d(x * 0.4 + 50.0, z * 0.4) * 4.0)


## The low rise that ends the plains, sinking away again beyond them.
func _rim(x: float, z: float) -> float:
	var edge := edge_distance(x, z)
	if edge < 0.84 or edge > 1.6:
		return 0.0
	return smoothstep(0.84, 0.99, edge) * (1.0 - smoothstep(1.02, 1.55, edge)) * (8.0 + _noise.get_noise_2d(x * 0.5, z * 0.5 + 500.0) * 7.0)


func color_at(x: float, z: float, height: float, upness: float, colors: MapColors) -> Color:
	var away := Vector2(x, z).length()
	# Broad fields of cream, ochre and iron-red earth, as if washed on with a wide brush.
	var tint := smoothstep(-0.25, 0.3, _noise.get_noise_2d(x * 0.5, z * 0.5 + 300.0))
	var color := colors.grass_color.lerp(colors.dry_grass_color, tint)
	color = color.lerp(Color("a4553b"), smoothstep(0.02, 0.3, _noise.get_noise_2d(x * 0.2 - 900.0, z * 0.2)) * 0.75)
	if away < 420.0:
		color = color.lerp(Color("cfae84"), loose_at(x, z) * 0.6)
		color = color.lerp(Color("d6ac76"), dunes(x, z) * 0.75)
		color = color.lerp(Color("7d6562"), gravel(x, z) * 0.7)
		color = color.lerp(Color("a98c72"), clay_at(x, z) * 0.75)
		color = color.lerp(Color("c9c0b2"), salt(x, z) * 0.9)
		color = color.lerp(colors.shore_color, (1.0 - smoothstep(6.0, 14.0, from_bed(x, z))) * smoothstep(3.0, 7.0, from_bed(x, z)) * 0.7)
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
		pebbles = maxf((1.0 - smoothstep(8.0, 15.0, from_bed(x, z))) * smoothstep(4.0, 7.5, from_bed(x, z)) * 0.8, gravel(x, z) * 0.52)
	return Vector3(0.0, pebbles, 1.0 - smoothstep(0.7, 0.86, upness))


## Dry tufts grow in drifts, never on roads, salt, dunes or in the town.
func is_bare(spot: Vector2) -> bool:
	if spot.length() < TOWN + 4.0 or from_road(spot.x, spot.y) < 5.0 or salt(spot.x, spot.y) > 0.25 or clay_at(spot.x, spot.y) > 0.4 or gravel(spot.x, spot.y) > 0.75 or from_ramp(spot) < 5.0 or dunes(spot.x, spot.y) > 0.3:
		return true
	return _noise.get_noise_2d(spot.x * 0.9 + 60.0, spot.y * 0.9) < 0.02 or super(spot)


## Whether big things may stand here: off the roads, out of the town and clear of the mesas.
func is_open(spot: Vector2, margin: float) -> bool:
	if spot.length() < TOWN + 10.0 + margin or not can_stand(spot.x, spot.y) or from_road(spot.x, spot.y) < 6.0 + margin:
		return false
	if from_ramp(spot) < 7.0 + margin or spot.distance_to(Vector2(TITAN.x, TITAN.z)) < 34.0:
		return false
	for mesa in MESAS:
		if spot.distance_to(Vector2(mesa.x, mesa.y)) < mesa.z * 1.25 + margin:
			return false
	return is_clear(spot, Growth.TREE)
