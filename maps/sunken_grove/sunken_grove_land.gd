class_name SunkenGroveLand
extends MapLand
## A round sinkhole with steep walls and a mound in the middle.


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 104
	size_z = 104
	wall_height = 20.0
	set_play_area(Rect2(-32.0, -32.0, 64.0, 64.0))


func edge_distance(x: float, z: float) -> float:
	return Vector2(x, z).length() / 36.0 + _noise.get_noise_2d(x + 300.0, z) * 0.14


func wall_at(x: float, z: float) -> float:
	return smoothstep(0.89, 1.1, edge_distance(x, z))


func height_at(x: float, z: float) -> float:
	var level := _noise.get_noise_2d(x, z) * 2.0
	level += 2.2 * (1.0 - smoothstep(4.0, 14.0, Vector2(x, z + 8.0).length()))
	return level + wall_at(x, z) * wall_height + mountains(x, z)


## Keeps the way open from the start to the crystal.
func blocks_view(x: float, z: float) -> bool:
	return absf(x) < 6.0 and z > -8.0 and z < 26.0
