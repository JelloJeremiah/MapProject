class_name CrossroadsLand
extends MapLand
## A gentle, grassy hilltop with a drop on all sides, level enough to build on.

const RADIUS: float = 42.0
const LOWLAND: float = -34.0


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 120
	size_z = 120
	lake_level = -41.0
	set_play_area(Rect2(-40.0, -40.0, 80.0, 80.0))
	for step in 25: # The roads: one to the inn's door, one across in front of it.
		keep_bare(Vector2(-_bend(0.0, step), step - 2.0), 1.1)
	for step in range(-30, 31):
		keep_bare(Vector2(step, 5.0 - _bend(step, 5.0)), 1.1)


## Distance from the middle to the edge, in a direction.
func lip(way: Vector2) -> float:
	return RADIUS + _noise.get_noise_2d(way.x * RADIUS, way.y * RADIUS + 400.0) * 7.0


func from_drop(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	return lip(spot.normalized()) - spot.length()


func edge_distance(x: float, z: float) -> float:
	return Vector2(x, z).length() / (RADIUS + 5.0)


func _bend(x: float, z: float) -> float:
	return _noise.get_noise_2d(x * 2.0, z * 2.0) * 2.0


## Keeps the view of the inn open from the start.
func blocks_view(x: float, z: float) -> bool:
	return absf(x) < 9.0 and z > -4.0


func height_at(x: float, z: float) -> float:
	var level := _noise.get_noise_2d(x, z) * 1.5
	var drop := 1.0 - smoothstep(-9.0, 0.5, from_drop(x, z))
	if drop > 0.0:
		var lowland := LOWLAND + _broad.get_noise_2d(x, z) * 40.0 + _noise.get_noise_2d(x * 0.25, z * 0.25) * 6.0
		level = lerpf(level, lowland, drop)
	return level + mountains(x, z)
