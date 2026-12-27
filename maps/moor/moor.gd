class_name MoorMap
extends GameMap
## A small, plain moor on a high rock, made only from the map kit.
## It proves the kit works away from the valley, and is the example to copy for new maps.


func _make_land() -> MapLand:
	return MoorLand.new(map_seed)


func _lay_cliffs(cliffs: MapCliffs) -> void:
	var land := terrain as MoorLand
	# The ridge along the east side.
	var path := PackedVector2Array()
	var outward := PackedVector2Array()
	for step in 170:
		path.append(Vector2(27.0, -42.0 + step * 0.5))
		outward.append(Vector2.RIGHT)
	cliffs.add_wall(path, outward)

	# The drop all the way around. It closes behind the ridge, where the seam is out of sight.
	var lip := PackedVector2Array()
	var inward := PackedVector2Array()
	var fence := PackedVector2Array()
	for step in 281:
		var way := Vector2.from_angle(step * TAU / 280.0)
		lip.append(way * land.lip(way))
		inward.append(-way)
		if step % 5 == 0:
			fence.append(way * (land.lip(way) - 1.6))
	cliffs.add_drop(lip, inward)
	add_fence(fence)
