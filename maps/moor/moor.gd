class_name MoorMap
extends GameMap
## A small, plain moor on a high rock, made only from the map kit. A good one to copy for outdoor maps.


func _make_land() -> MapLand:
	return MoorLand.new(map_seed)


func _build_landmarks() -> void:
	add_light(MapLights.Kind.CAMPFIRE, Vector2(9.0, 15.0))
	add_light(MapLights.Kind.LANTERN, Vector2(-1.5, 15.0), 140.0)
	add_light(MapLights.Kind.TORCH, Vector2(17.0, 2.0))
	add_light(MapLights.Kind.TORCH, Vector2(19.0, -6.0))
	add_light(MapLights.Kind.CRYSTAL, Vector2(1.0, -24.0))
