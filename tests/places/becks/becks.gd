class_name BecksMap
extends GameMap
## Streams in every direction, for tests: see becks_land.gd.


func _make_land() -> MapLand:
	return BecksLand.new(map_seed)


func _lay_cliffs(_cliffs: MapCliffs) -> void:
	add_fence(terrain.trace(terrain.edge_distance, 0.95, 6.0)[0])
