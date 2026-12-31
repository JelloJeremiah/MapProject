class_name CaveMap
extends GameMap
## A small, plain cave: two chambers joined by a passage, with a spring and an underground stream.
## Made only from the map kit. A good one to copy for underground maps.


func _make_land() -> MapLand:
	return CaveLand.new(map_seed)


func _build_landmarks() -> void:
	# The first chamber: a camp.
	add_light(MapLights.Kind.CAMPFIRE, Vector2(8.0, 20.0))
	add_light(MapLights.Kind.LANTERN, Vector2(-3.0, 27.0), 20.0)
	# Torches lead through the passage.
	add_light(MapLights.Kind.TORCH, Vector2(-3.5, 9.0))
	add_light(MapLights.Kind.TORCH, Vector2(4.0, -0.5))
	# The second chamber: daylight from above, and crystals by the water.
	add_light(MapLights.Kind.SHAFT, Vector2(0.0, -20.0))
	add_light(MapLights.Kind.CRYSTAL, Vector2(-9.0, -10.0))
	add_light(MapLights.Kind.CRYSTAL, Vector2(-8.5, -31.0))
	add_light(MapLights.Kind.CRYSTAL, Vector2(7.0, -29.0), 0.0, Color("a070ff"))
