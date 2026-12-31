class_name RidingGroundLand
extends MapLand
## Rolling sand, 600 metres across, with drifts that make good jumps.

const RADIUS: float = 315.0
## x, z, the way they face in radians (0 is north), and height.
const RAMPS: Array[Vector4] = [Vector4(62.0, -88.0, 0.0, 3.6), Vector4(-150.0, 104.0, 0.9, 3.0), Vector4(66.0, 168.0, 0.5, 3.2)]


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 680
	size_z = 680
	grid = 2
	set_play_area(Rect2(-285.0, -285.0, 570.0, 570.0))


func edge_distance(x: float, z: float) -> float:
	return Vector2(x, z).length() / RADIUS


func height_at(x: float, z: float) -> float:
	var level := _noise.get_noise_2d(x * 0.4, z * 0.4) * 5.0 * smoothstep(20.0, 60.0, Vector2(x, z).length()) + _ramps(x, z)
	return settle(level + smoothstep(0.94, 1.1, edge_distance(x, z)) * 14.0, x, z)


func loose_at(_x: float, _z: float) -> float:
	return 1.0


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
