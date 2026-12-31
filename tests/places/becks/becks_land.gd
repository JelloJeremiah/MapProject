class_name BecksLand
extends MapLand
## Hills with three streams and no lake: one runs east and off the map, one comes down from the north and one from the south to join it.


func _init(map_seed: int) -> void:
	super(map_seed)
	set_play_area(Rect2(-60.0, -60.0, 120.0, 120.0))
	add_stream(_shape_at, Vector2(-54.0, 6.0), Vector2(76.0, -12.0), 5.0)
	add_stream(_shape_at, Vector2(-14.0, -56.0), Vector2(14.0, 4.0), 3.0)
	add_stream(_shape_at, Vector2(30.0, 58.0), Vector2(10.0, 2.0), 3.4)
	wear_path(PackedVector2Array([Vector2(-6.0, 44.0), Vector2(-4.0, 10.0), Vector2(-10.0, -20.0), Vector2(-30.0, -44.0)]), 2.0)


func edge_distance(x: float, z: float) -> float:
	return Vector2(x, z).length() / 74.0


func height_at(x: float, z: float) -> float:
	return _shape_at(x, z)


func _shape_at(x: float, z: float) -> float:
	var level := absf(z) * 0.13 - x * 0.035 + _noise.get_noise_2d(x * 0.8, z * 0.8) * 3.0
	return settle(cut_streams(level, x, z), x, z)
