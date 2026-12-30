class_name MapTemplateLand
extends MapLand
## A round moor with a drop on all sides, a rocky ridge along the east,
## and a stream that wells up in a pool and falls off the northern edge.

const RADIUS: float = 40.0
const LOWLAND: float = -34.0


class Stream extends RiverCourse:
	func center(z: float) -> float:
		return -9.0 + sin(z * 0.07) * 4.0


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 116
	size_z = 116
	lake_level = -41.0
	wall_height = 15.0
	set_play_area(Rect2(-38.0, -38.0, 76.0, 76.0))
	river = Stream.new()
	river.is_spring = true
	river.has_end_fall = true
	river.pool = Vector2(river.center(20.0), 20.0)
	river.pool_radius = 3.0
	river.starts = 26.0
	river.banks_end = -32.0
	river.ends = 0.0
	while from_drop(river.center(river.ends), river.ends) > 0.4:
		river.ends -= 0.1


## Distance from the middle to the edge, in a direction.
func lip(way: Vector2) -> float:
	return RADIUS + _noise.get_noise_2d(way.x * RADIUS, way.y * RADIUS + 400.0) * 7.0


func from_drop(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	return lip(spot.normalized()) - spot.length()


func edge_distance(x: float, z: float) -> float:
	var ridge := (x + _noise.get_noise_2d(x + 500.0, z) * 4.0) / 29.0
	return maxf(Vector2(x, z).length() / (RADIUS + 5.0), ridge)


func wall_at(x: float, z: float) -> float:
	return smoothstep(0.9, 1.12, (x + _noise.get_noise_2d(x + 500.0, z) * 4.0) / 29.0)


func height_at(x: float, z: float) -> float:
	var level := _noise.get_noise_2d(x, z) * 2.4
	if Vector2(x, z).length() < 70.0:
		level = river.carve(level, z, river.distance(x, z))
	level += wall_at(x, z) * wall_height * (1.0 + 0.5 * _noise.get_noise_2d(x, z + 900.0))
	var drop := 1.0 - smoothstep(-9.0, 0.5, from_drop(x, z))
	if drop > 0.0:
		var lowland := LOWLAND + _broad.get_noise_2d(x, z) * 40.0 + _noise.get_noise_2d(x * 0.25, z * 0.25) * 6.0
		level = lerpf(level, lowland, drop)
	return break_out(settle(level, x, z), x, z)


## Where bluffs, gorges and spires may not come: near everything `_build_landmarks` puts down, because that comes later.
func blocks_form(x: float, z: float) -> bool:
	return Rect2(-6.0, -12.0, 32.0, 36.0).has_point(Vector2(x, z)) or Vector2(x, z).distance_to(Vector2(1.0, -24.0)) < 6.0
