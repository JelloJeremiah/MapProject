class_name RidingGroundMap
extends GameMap
## Open sand for trying vehicles. Only tests use it.


func _make_land() -> MapLand:
	return RidingGroundLand.new(map_seed)


func _lay_cliffs(_cliffs: MapCliffs) -> void:
	add_fence(terrain.trace(terrain.edge_distance, 0.975, 8.0)[0])


func _build_landmarks() -> void:
	var bike := (load("res://vehicles/motorcycle/motorcycle.tscn") as PackedScene).instantiate() as Node3D
	add_child(bike)
	bike.transform = Transform3D(Basis(Vector3.UP, 0.35), terrain.ground(Vector2(0.0, 77.0)) + Vector3.UP * 0.05)
