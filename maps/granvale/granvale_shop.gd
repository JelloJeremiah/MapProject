class_name GranvaleShop
extends MapBuilding
## A shop modeled in Blender. The model brings its own walls and floors, so this only hangs the doors, keeps
## the rain out, and tells the building kit about both.

var tall: float = 6.0


func set_up(map: GameMap, spot: Vector2, turn: float, plan: Vector2, kind: Style) -> void:
	_map = map
	_random.seed = map.map_seed + roundi(spot.x * 31.0 + spot.y * 57.0)
	size = plan
	style = kind
	rotation.y = turn
	position = map.terrain.ground(spot)


func hang_door(place: Transform3D, opening: Vector2, starts_open: bool) -> void:
	var door := MapDoor.new()
	door.transform = place
	add_child(door)
	door.build(opening, Timber.kind(Color("6f5540"), Timber.number_at(place.origin.round() * 0.13)), starts_open, _random)
	doors.append(door)


func finish() -> void:
	pass


func dry_space() -> Transform3D:
	return transform * Transform3D(Basis.from_scale(Vector3(size.x, tall, size.y)), Vector3.UP * tall * 0.5)
