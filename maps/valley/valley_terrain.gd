class_name ValleyTerrain
extends MapLand
## The shape of the valley: a meadow between walls, a waterfall at the south end,
## and a cliff over the lowland at the north end.

const LOWLAND: float = -70.0
## The pilgrims' way: from the pool where they washed, through the ring where they waited for the evening, below the arch
## and to the cliff, from where one sees the great tower. Nobody has come since it broke. One keeper stayed.
const PILGRIMS_WAY: Array[Vector2] = [Vector2(-8.5, 47.0), Vector2(0.0, 42.0), Vector2(8.0, 30.0), Vector2(14.0, 20.0), Vector2(12.5, 9.5), Vector2(5.5, 2.0),
	Vector2(5.5, -8.0), Vector2(7.5, -19.0), Vector2(9.0, -30.0), Vector2(16.0, -37.0), Vector2(20.0, -44.0), Vector2(20.5, -51.0)]
const KEEPERS_PATH: Array[Vector2] = [Vector2(5.5, -5.0), Vector2(-4.0, -7.5), Vector2(-14.0, -7.0), Vector2(-27.0, -7.0), Vector2(-29.5, -14.0), Vector2(-29.0, -19.0)]
const KEEPER := Vector2(-33.0, -20.0)

var floor_bumps: float = 1.6


## Winds across the meadow, from the waterfall's pool to the northern cliff.
class Stream extends RiverCourse:
	func center(z: float) -> float:
		return -21.0 + sin(z * 0.055) * 6.0 + sin(z * 0.021 + 1.0) * 4.0


func _init(map_seed: int) -> void:
	super(map_seed)
	lake_level = -73.0
	wall_height = 26.0
	tree_area = Rect2(-52.0, -62.0, 104.0, 120.0)
	plant_area = Rect2(-56.0, -62.0, 112.0, 122.0)
	grass_area = Rect2(-62.0, -70.0, 124.0, 136.0)
	river = Stream.new()
	river.has_source_fall = true
	river.has_end_fall = true
	river.brook_from = 82.0
	river.fall_foot = 30.0
	while edge_distance(river.center(river.fall_foot), river.fall_foot) < 0.965:
		river.fall_foot += 0.25
	river.pool = Vector2(river.center(river.fall_foot - 4.5), river.fall_foot - 4.5)
	river.pool_radius = 4.5
	river.starts = river.fall_foot + 0.6
	river.ends = river.starts
	while from_drop(river.center(river.ends), river.ends) > 0.4:
		river.ends -= 0.1


## Paths come last, because people walk around the rocks that were there before them.
func measure() -> void:
	super()
	wear_path(PackedVector2Array(PILGRIMS_WAY), 2.2)
	wear_path(PackedVector2Array(KEEPERS_PATH), 1.4)
	keep_clear(KEEPER, 8.0, 4.0)


## 0 at the middle of the meadow, about 1 where the valley walls begin.
func edge_distance(x: float, z: float) -> float:
	var width := 44.0 + maxf(-z, 0.0) * 0.16
	var shape := Vector2(x / width, maxf(z, 0.0) / 62.0).length()
	return shape + _noise.get_noise_2d(x + 500.0, z) * 0.12


## The northern cliff: land falls away where z is smaller than this.
func cliff_line(x: float) -> float:
	var far := smoothstep(80.0, 700.0, absf(x))
	return -58.0 + _noise.get_noise_2d(x * 1.5, 777.0) * 9.0 + _broad.get_noise_2d(x, 333.0) * 500.0 * far


func from_drop(x: float, z: float) -> float:
	return z - cliff_line(x)


## 0 on the meadow and 1 on top of the valley walls. Some stretches are steeper than others.
func wall_at(x: float, z: float) -> float:
	var top := 1.09 + _noise.get_noise_2d(x * 0.6 + 200.0, z * 0.6 + 1500.0) * 0.14
	var wall := smoothstep(0.885, top, edge_distance(x, z))
	if z > 0.0 and wall > 0.0:
		# The waterfall has worn a steep notch into the wall.
		wall = lerpf(wall, smoothstep(river.fall_foot, river.fall_foot + 2.6, z), river.bed(river.distance(x, z)))
	return wall


func height_at(x: float, z: float) -> float:
	var level := _noise.get_noise_2d(x, z) * floor_bumps * 2.0
	var bed := 0.0
	if absf(x) < 90.0 and absf(z) < 110.0:
		var away := river.distance(x, z)
		bed = river.bed(away)
		level = river.carve(level, z, away)

	var from_middle := Vector2(x, z).length()
	var broad := _broad.get_noise_2d(x, z)
	level += wall_at(x, z) * wall_height * (1.0 + 0.55 * _noise.get_noise_2d(x, z + 900.0)) * (1.0 - 0.3 * bed)
	level += smoothstep(90.0, 600.0, from_middle) * (35.0 + broad * 90.0)

	var drop := 1.0 - smoothstep(-9.0, 0.5, from_drop(x, z))
	if drop > 0.0:
		var lowland := LOWLAND + broad * 26.0 + _noise.get_noise_2d(x * 0.25, z * 0.25) * 6.0
		level = lerpf(level, lowland, drop)
	return break_out(settle(level, x, z), x, z)


## Where the side walls end at the northern drop, all of the ground is rock, or grass from the top would smear down the face.
func _at_wall_end(x: float, z: float) -> bool:
	var drop := from_drop(x, z)
	return drop < 45.0 and drop > -45.0 and wall_at(x, z) > 0.12


func color_at(x: float, z: float, height: float, upness: float, colors: MapColors) -> Color:
	return super(x, z, height, 0.0 if _at_wall_end(x, z) else upness, colors)


func ground_mix(x: float, z: float, upness: float) -> Vector3:
	return super(x, z, 0.0 if _at_wall_end(x, z) else upness)


## Keeps a wedge clear from the start toward the sun and the great tower.
func blocks_view(x: float, z: float) -> bool:
	for ruin: Vector2 in [Vector2(20.0, 14.0), Vector2(20.0, -44.0)]:
		if Vector2(x, z).distance_to(ruin) < 15.0:
			return true
	var ahead := 40.0 - z
	return ahead > 0.0 and x > -5.0 - ahead * 0.17 and x < 5.0 + ahead * 0.3


## The tower itself stays in sight from the start. On both sides of that line the land may rise.
func blocks_form(x: float, z: float) -> bool:
	var ahead := 40.0 - z
	return ahead > 0.0 and absf(x - ahead * 0.17) < 5.0 + ahead * 0.06


## Forest covers the lowland and the heights around the valley.
func far_tree_spot(random: RandomNumberGenerator) -> Vector2:
	var on_lowland := random.randf() < 0.55
	var x := random.randf_range(-650.0, 650.0) * (1.0 if on_lowland else 0.45)
	var z := random.randf_range(-1000.0, -90.0) if on_lowland else random.randf_range(-70.0, 260.0)
	if not on_lowland and (edge_distance(x, z) < 1.2 or from_drop(x, z) < 4.0):
		return Vector2.INF
	if detail_noise(x * 0.35, z * 0.35 + 60.0) < -0.05:
		return Vector2.INF
	var height := height_at(x, z)
	if on_lowland and (height < lake_level + 1.0 or height > -20.0):
		return Vector2.INF
	return Vector2(x, z)
