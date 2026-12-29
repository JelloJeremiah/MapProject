class_name GranvaleLand
extends MapLand
## A worked-out quarry in red rock, where Granvale hides: the town in the south, the wreck fields in the
## north, and then a drop to the plain where Oreskos stands.

const LOWLAND: float = -26.0
const DROP: float = 98.0 ## Metres north of the middle where the ground falls away.
## Where the city stands, seen from the middle of the town.
const CITY := Vector3(0.0, -18.0, -690.0)
const CITY_SIZE: float = 1.25
## Hollows that melt together into the quarry: x, z, and their reach along each.
const HOLLOWS: Array[Vector4] = [Vector4(0.0, 12.0, 55.0, 64.0), Vector4(0.0, -76.0, 74.0, 46.0)]
const TOWN := Rect2(-42.0, -50.0, 84.0, 100.0)
const YARD := Vector2(0.0, 6.0) ## The middle of the open yard where the lanes meet, around the great boiler.


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 272
	size_z = 272
	grid = CinderWellsLand.STEP
	wall_height = 21.0
	set_play_area(Rect2(-62.0, -94.0, 124.0, 42.0)) # Bushes and boulders stay out of town.


func edge_distance(x: float, z: float) -> float:
	var nearest := INF
	for hollow in HOLLOWS:
		var away := Vector2((x - hollow.x) / hollow.z, (z - hollow.y) / hollow.w).length()
		nearest = away if nearest == INF else smooth_min(nearest, away, 0.25)
	return nearest + _noise.get_noise_2d(x * 1.4, z * 1.4 + 200.0) * 0.07


func from_drop(x: float, z: float) -> float:
	return z + DROP + _noise.get_noise_2d(x * 1.3, 700.0) * 7.0


func wall_at(x: float, z: float) -> float:
	return smoothstep(0.92, 1.07, edge_distance(x, z))


## 1 in the lanes of the town, 0 out in the wreck fields.
func in_town(x: float, z: float) -> float:
	return smoothstep(-54.0, -46.0, z) * (1.0 - smoothstep(70.0, 84.0, z))


func height_at(x: float, z: float) -> float:
	var is_far := Vector2(x, z).length_squared() > 32400.0 # Out here nothing of the quarry is left to work out.
	var level := _noise.get_noise_2d(x * 1.3, z * 1.3) * lerpf(1.7, 0.1, in_town(x, z))
	level *= smoothstep(11.0, 16.0, Vector2(x, z).distance_to(YARD)) # Flagstones lie flat.
	level += 2.2 * smoothstep(50.0, 68.0, z) # The way in comes down a slope.
	var wall := 1.0 if is_far else wall_at(x, z)
	if wall > 0.0:
		level += wall * wall_height * (1.0 + 0.35 * _noise.get_noise_2d(x * 0.9, z * 0.9 + 900.0))
	var drop := 1.0 - smoothstep(-10.0, 0.5, from_drop(x, z))
	if drop > 0.0:
		level = lerpf(level, LOWLAND + _noise.get_noise_2d(x * 0.2, z * 0.2) * 5.0, drop)
	if not is_far:
		return level
	return level + mountains(x, z) * _city_gap(x, z)


## The mountains part to the north, behind the city.
func _city_gap(x: float, z: float) -> float:
	return smoothstep(0.35, 0.8, absf(angle_difference(atan2(z, x), -PI * 0.5)))


## Sand has drifted in where nobody sweeps.
func loose_at(x: float, z: float) -> float:
	if Vector2(x, z).length() > 180.0:
		return 0.0
	var drifted := smoothstep(-0.02, 0.2, _noise.get_noise_2d(x * 0.9 - 400.0, z * 0.9))
	return drifted * (1.0 - in_town(x, z)) * (1.0 - wall_at(x, z))


func clay_at(x: float, z: float) -> float:
	if Vector2(x, z).length() > 180.0:
		return 0.0
	return smoothstep(0.1, 0.26, _noise.get_noise_2d(x * 0.8 + 2000.0, z * 0.8)) * (1.0 - in_town(x, z)) * (1.0 - wall_at(x, z)) * (1.0 - loose_at(x, z))


func color_at(x: float, z: float, height: float, upness: float, colors: MapColors) -> Color:
	var tint := smoothstep(-0.3, 0.3, _noise.get_noise_2d(x * 0.8, z * 0.8 + 300.0))
	var color := colors.grass_color.lerp(colors.dry_grass_color, tint)
	var away := Vector2(x, z).length()
	if away < 260.0:
		color = color.lerp(Color("c9a578"), loose_at(x, z) * 0.6)
		color = color.lerp(Color("9a8068"), clay_at(x, z) * 0.7)
		var town := in_town(x, z)
		# Trodden, sooty earth, palest down the middle of the street, with old oil in the yards.
		color = color.lerp(colors.earth_color, town * 0.85)
		var street := (1.0 - smoothstep(2.0, 5.5, absf(x) + _noise.get_noise_2d(x * 4.0, z * 4.0) * 3.0)) * smoothstep(-90.0, -70.0, z)
		color = color.lerp(Color("a48a6c"), street * 0.55)
		var oil := smoothstep(0.12, 0.3, _noise.get_noise_2d(x * 3.2 + 77.0, z * 3.2)) * town
		color = color.lerp(Color("3a2f29"), oil * 0.6)
	else:
		color = color.lerp(colors.far_mountain_color, smoothstep(300.0, 1800.0, away) * 0.6)
	return color.lerp(colors.cliff_color, 1.0 - smoothstep(0.66, 0.86, upness))


func ground_mix(x: float, z: float, upness: float) -> Vector3:
	var pebbles := smoothstep(0.02, 0.25, _noise.get_noise_2d(x * 1.1 + 1200.0, z * 1.1)) * 0.5 if Vector2(x, z).length() < 260.0 else 0.0
	return Vector3(0.0, pebbles, 1.0 - smoothstep(0.7, 0.86, upness))


## Dry tufts only out where people seldom tread.
func is_bare(spot: Vector2) -> bool:
	return in_town(spot.x, spot.y) > 0.1 or loose_at(spot.x, spot.y) > 0.5 or super(spot)


func blocks_view(x: float, z: float) -> bool:
	return absf(x) < 9.0 or z < -50.0
