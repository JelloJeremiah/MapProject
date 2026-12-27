class_name CaveLand
extends MapLand
## Two chambers and the passage between them, under a rock ceiling.

const SOUTH := Vector2(4.0, 22.0)
const NORTH := Vector2(-6.0, -18.0)


## Wells up in the northern chamber and leaves under the rock.
class Stream extends RiverCourse:
	func center(z: float) -> float:
		return -14.0 + sin(z * 0.09) * 2.5


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 100
	size_z = 116
	far_radius = 0.0
	wall_height = 14.0
	set_play_area(Rect2(-26.0, -40.0, 48.0, 78.0))
	river = Stream.new()
	river.is_spring = true
	river.pool = Vector2(river.center(-9.0), -9.0)
	river.pool_radius = 2.0
	river.starts = -4.0
	river.ends = -46.0
	river.banks_end = -34.0


func edge_distance(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	var passage := spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, SOUTH, NORTH)) / 7.5
	var chambers := smooth_min(spot.distance_to(SOUTH) / 17.0, spot.distance_to(NORTH) / 21.0, 0.3)
	return smooth_min(chambers, passage, 0.3) + _noise.get_noise_2d(x * 1.6, z * 1.6 + 500.0) * 0.16


func wall_at(x: float, z: float) -> float:
	return smoothstep(0.9, 1.16, edge_distance(x, z))


func height_at(x: float, z: float) -> float:
	var level := river.carve(_noise.get_noise_2d(x * 1.4, z * 1.4) * 1.6, z, river.distance(x, z))
	return level + wall_at(x, z) * wall_height


## High over the chambers, low in the passage, and dipping behind the top of the walls.
func ceiling_at(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	var open := maxf(1.0 - spot.distance_to(SOUTH) / 20.0, 1.0 - spot.distance_to(NORTH) / 24.0)
	var height := 6.0 + smoothstep(0.0, 0.7, open) * 5.0 + _noise.get_noise_2d(x * 2.5 + 90.0, z * 2.5) * 2.0
	return lerpf(height, 5.0, smoothstep(0.85, 1.2, edge_distance(x, z)))
