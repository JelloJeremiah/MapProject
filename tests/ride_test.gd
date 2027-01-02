extends SceneTree
## Rides the motorcycle around Granvale and checks that getting on, driving, turning, braking, jumping and
## getting off all work. Exit code 0 means everything passed.
## Add `-- pictures` (without --headless) for a sheet of it: test_output/small/ride.jpg. Add a character's name to change the rider.

const Places := preload("res://tests/places.gd")
const ErrorWatch := preload("res://tests/error_watch.gd")
const TILE := Vector2i(480, 360)
const ROAD := Vector2(6.0, 138.0) ## The Dry Road: from here 86 free metres lie ahead, due north and downhill.
const SAND := Vector2(84.0, -84.0) ## The longest open stretch in the wreck fields, toward the west.
const LIP: float = 45.0 ## How far up the road the ramp ends.

var _failures: int = 0
var _errors := ErrorWatch.new()
var _tiles: Array[Image] = []
var _pictures: bool = false
var _camera: Camera3D
var _bike: Motorcycle
var _player: Player


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	await process_frame
	var words := OS.get_cmdline_user_args()
	_pictures = words.has("pictures")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _frames(5)
	Places.open(main)
	await main.call("change_map", "Granvale")
	for word in words:
		if word != "pictures":
			main.call("change_character", word)
	_player = main.get_node("Player")
	_bike = get_nodes_in_group(&"interactable")[0]
	if _pictures:
		main.get_node("Hud").hide()
		main.get_node("Atmosphere").call("set_mood", 1, true)
		_camera = Camera3D.new()
		_camera.fov = 45.0
		_camera.far = 7000.0
		main.add_child(_camera)
		_camera.current = true
	await _frames(60)
	_check("the bike rests on the ground", absf(_bike.global_position.y - _ground()) < 0.06)
	var land: MapLand = (main.get("_map") as GameMap).terrain
	_bike.global_transform = Transform3D(Basis(), land.ground(ROAD) + Vector3.UP * 0.05) # Out of the town, to have room.
	await _frames(60)
	var parked := _bike.global_position

	_player.place_at(_bike.global_transform * Vector3(-1.5, 0.2, 0.4))
	await _frames(40)
	_check("standing beside it offers a ride", _player.prompt() != "")
	await _shoot(Vector3(-2.6, 1.2, -1.6))
	await _tap(&"interact")
	await _frames(42)
	for moment in 4:
		await _shoot(Vector3(-2.4, 1.5, 2.3))
		await _frames(15)
	await _frames(60)
	_check("the rider is on the bike", _bike.state == Motorcycle.State.RIDING and _player.vehicle == _bike)
	_check("the bike stayed where it was", _bike.global_position.distance_to(parked) < 0.1)
	await _shoot(Vector3(-2.7, 1.1, -0.4))
	await _shoot(Vector3(0.7, 1.4, -2.7))
	await _shoot(Vector3(-0.95, 1.45, -0.75), Vector3(-0.3, 1.08, -0.2))
	await _shoot(Vector3(0.0, 1.75, -0.9), Vector3(0.0, 1.05, -0.1))
	_check("hands reach the grips and feet the ground or pegs", await _far_from_goals() < 0.12)

	Input.action_press(&"move_forward")
	await _frames(150)
	print("      speed after 2.5 s: %.1f m/s" % _bike.forward_speed)
	_check("it pulls away", _bike.forward_speed > 7.0)
	_check("hands and feet hold on at speed", await _far_from_goals() < 0.12)
	await _shoot(Vector3(-2.8, 1.0, -0.2))
	await _shoot(Vector3(0.6, 1.5, 3.2))
	await _shoot(Vector3(-1.3, 0.6, 0.0), Vector3(-0.2, 0.45, 0.25))
	var heading := _bike.global_rotation.y
	Input.action_press(&"move_left")
	await _frames(45)
	var leaning := _bike.frame.rotation.z
	await _shoot(Vector3(-1.4, 1.1, -3.2))
	print("      lean in a turn: %.0f degrees" % rad_to_deg(leaning))
	_check("it turns left", angle_difference(heading, _bike.global_rotation.y) > 0.2)
	_check("it leans into the turn", leaning > 0.15)
	Input.action_press(&"jump")
	await _frames(20)
	await _shoot(Vector3(2.6, 1.4, 1.8))
	Input.action_release(&"jump")
	Input.action_release(&"move_left")
	await _frames(20)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	var waited := 0
	while _bike.forward_speed > 0.4 and waited < 400:
		waited += 1
		await physics_frame
	_check("the brakes stop it (%.1f s)" % (waited / 60.0), waited < 180)
	await _frames(90)
	_check("it can be walked backward", _bike.forward_speed < -1.0)
	Input.action_release(&"move_back")

	# Off a height: it must fly, land and keep going.
	_bike.global_transform = Transform3D(Basis(), land.ground(ROAD) + Vector3.UP * 2.0)
	_bike.velocity = -_bike.global_basis.z * 10.0
	_bike.is_grounded = false
	await _frames(12)
	_check("it flies", not _bike.is_grounded)
	await _shoot(Vector3(-3.0, 0.9, -0.6))
	await _frames(100)
	_check("it lands", _bike.is_grounded and absf(_bike.global_position.y - _ground()) < 0.08)

	# Up a ramp, which the road does not have, and off its lip at speed.
	var lip := ROAD.y - LIP
	var ramp := _lay_ramp(land, lip)
	main.get("_map").add_child(ramp)
	_bike.global_transform = Transform3D(Basis(), land.ground(ROAD) + Vector3.UP * 0.05)
	_bike.velocity = Vector3(0.0, 0.0, -15.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var flown := 0
	var highest := 0.0
	var at_lip := 0.0
	for frame in 200:
		await physics_frame
		if _bike.global_position.z > lip + 1.0:
			at_lip = _bike.forward_speed
		if not _bike.is_grounded:
			flown += 1
			highest = maxf(highest, _bike.global_position.y - land.height_at(_bike.global_position.x, _bike.global_position.z))
			if flown == 30:
				await _shoot(Vector3(-6.5, 0.9, -5.0), Vector3(0.0, 0.6, 0.5))
	print("      jump: %.0f m/s at the lip, %.1f s in the air, %.1f m high" % [at_lip, flown / 60.0, highest])
	_check("a ramp gives real air time", flown > 50 and highest > 2.0)
	_check("it keeps its speed climbing", at_lip > 17.0)
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	ramp.queue_free()

	# A long slide over loose sand.
	_bike.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.42), land.ground(SAND) + Vector3.UP * 0.05)
	_bike.velocity = -_bike.global_basis.z * 17.0
	Input.action_press(&"move_forward")
	await _frames(40)
	Input.action_press(&"move_left")
	await _frames(12)
	Input.action_press(&"jump")
	await _frames(38)
	print("      drift: %.1f m/s sideways" % absf(_bike._slip))
	_check("it slides when skidding", absf(_bike._slip) > 3.0)
	await _shoot(Vector3(4.0, 1.6, 7.0))
	await _frames(25)
	await _shoot(Vector3(-3.5, 1.2, -4.5))
	for action: StringName in [&"move_forward", &"move_left", &"jump"]:
		Input.action_release(action)
	await _frames(150)
	await _shoot(Vector3(0.6, 2.2, 1.6), Vector3(0.1, 0.0, 6.0))
	await _shoot(Vector3(0.5, 0.9, 2.2), Vector3(0.0, 0.0, 3.4))
	_check("tires leave tracks", _bike._rear_track._pieces.size() > 0)

	# A long, blind ride wherever there is room, into walls and wrecks too: always on or above the land, never stuck underneath.
	var lowest := INF
	var fastest := 0.0
	var airborne := 0
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for leg in 14:
		if leg % 2 == 0:
			_bike.global_position = land.ground(_free_spot(land, random)) + Vector3.UP * 0.1
			_bike.rotation = Vector3(0.0, random.randf() * TAU, 0.0)
			_bike.velocity = Vector3.ZERO
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		if random.randf() < 0.6:
			Input.action_press([&"move_left", &"move_right"][leg % 2], 0.4)
		for frame in 170:
			await physics_frame
			lowest = minf(lowest, _bike.global_position.y - land.height_at(_bike.global_position.x, _bike.global_position.z))
			fastest = maxf(fastest, _bike.forward_speed)
			airborne += 0 if _bike.is_grounded else 1
		if _pictures and leg in [3, 7]:
			await _shoot(Vector3(0.5, 1.9, 5.5))
	for action: StringName in [&"move_forward", &"run", &"move_left", &"move_right"]:
		Input.action_release(action)
	print("      lowest %.2f m, fastest %.1f m/s, in the air %.0f%% of the time" % [lowest, fastest, airborne / 23.8])
	_check("it never sinks into the land", lowest > -0.45)
	_check("it reaches a good speed", fastest > 24.0)
	_check("it stays inside the map", land.edge_distance(_bike.global_position.x, _bike.global_position.z) < 1.02)

	_bike.global_transform = Transform3D(Basis(), land.ground(ROAD) + Vector3.UP * 0.1)
	_bike.velocity = Vector3.ZERO
	await _frames(60)
	await _tap(&"interact")
	await _frames(100)
	_check("the rider gets off", _player.vehicle == null and _bike.state == Motorcycle.State.PARKED)
	_check("and stands beside it", _player.global_position.distance_to(_bike.global_position) < 1.3 and _player.is_grounded())
	await _shoot(Vector3(-2.6, 1.5, -2.4))
	await _tap(&"interact")
	await _frames(130)
	main.call("change_character", "Jericho" if (main.get("_characters") as Dictionary).has("Jericho") else "Ranger")
	await _frames(20)
	_check("changing who rides keeps them on the bike", _player.vehicle == _bike and await _far_from_goals() < 0.12)
	await _shoot(Vector3(-2.7, 1.2, -1.0))
	await main.call("change_map", "Open Land")
	await _frames(30)
	_check("changing the map takes them off it", _player.vehicle == null and _player.is_grounded())

	var found := _errors.take()
	_check("no errors along the way" + ("" if found.is_empty() else ": " + "; ".join(found.slice(0, 5))), found.is_empty())
	if _pictures:
		_save_sheet()
	print("RESULT: ", "all passed" if _failures == 0 else "%d failed" % _failures)
	main.queue_free()
	await process_frame
	OS.remove_logger(_errors)
	quit(mini(_failures, 1))


## A wedge of earth across the road, 12 m long and 3 m high at its end.
func _lay_ramp(land: MapLand, lip: float) -> StaticBody3D:
	var foot := land.ground(Vector2(ROAD.x, lip + 12.0)).y - 0.05
	var top := land.ground(Vector2(ROAD.x, lip)).y + 3.0
	var corners := PackedVector3Array()
	for side: float in [-3.0, 3.0]:
		for corner: Vector2 in [Vector2(foot, lip + 12.0), Vector2(top, lip), Vector2(foot - 6.0, lip), Vector2(foot - 6.0, lip + 12.0)]:
			corners.append(Vector3(ROAD.x + side, corner.x, corner.y))
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = corners
	var ramp := StaticBody3D.new()
	PaintKit.add_shape(ramp, wedge, Transform3D())
	PaintKit.add_mesh(ramp, wedge.get_debug_mesh(), PaintKit.paint(Color("8a6a48"), PaintKit.Surface.EARTH), Transform3D())
	return ramp


## Somewhere on the map with nothing solid within 1.3 m, off the water and away from its edge.
func _free_spot(land: MapLand, random: RandomNumberGenerator) -> Vector2:
	var ask := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.3
	ask.shape = ball
	ask.exclude = [_bike.get_rid(), _player.get_rid()]
	for attempt in 1000:
		var spot := Vector2(random.randf_range(-180.0, 180.0), random.randf_range(-90.0, 160.0))
		ask.transform.origin = land.ground(spot) + Vector3.UP * 1.9
		if land.edge_distance(spot.x, spot.y) < 0.86 and land.can_stand(spot.x, spot.y) and land.from_water(spot.x, spot.y) > 5.0 \
				and _bike.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			return spot
	return ROAD


## The largest distance between a hand or foot and where it should be, in metres.
func _far_from_goals() -> float:
	var skeleton := _player.model().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var pose := skeleton.get_node_or_null("RiderPose") as RiderPose
	if pose == null:
		return INF
	await pose.modification_processed # Before and after this moment the skeleton shows the plain animation.
	var worst := 0.0
	for side in 2:
		for part: Array in [["hand_", pose.hands[side]], ["foot_", pose.feet[side]]]:
			var bone := skeleton.find_bone(str(part[0]) + RiderPose.SIDES[side])
			var place := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			var gap := place.distance_to(pose.frame.global_transform * (part[1] as Vector3))
			worst = maxf(worst, gap - (0.09 if part[0] == "hand_" else 0.0))
	return worst


func _ground() -> float:
	var ask := PhysicsRayQueryParameters3D.create(_bike.global_position + Vector3.UP * 2.0, _bike.global_position - Vector3.UP * 9.0, 1)
	ask.exclude = [_bike.get_rid(), _player.get_rid()]
	var hit := _bike.get_world_3d().direct_space_state.intersect_ray(ask)
	return hit.position.y if not hit.is_empty() else INF


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(1)


## A picture from a place beside the bike, measured from the way it faces.
func _shoot(from: Vector3, at := Vector3(0.0, 0.8, 0.0)) -> void:
	if not _pictures:
		return
	var flat := Transform3D(Basis(Vector3.UP, _bike.global_rotation.y), _bike.global_position)
	_camera.global_position = flat * from
	_camera.look_at(flat * at)
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	var wide := int(picture.get_height() * TILE.x / float(TILE.y))
	picture = picture.get_region(Rect2i((picture.get_width() - wide) / 2, 0, wide, picture.get_height()))
	picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_tiles.append(picture)


func _save_sheet() -> void:
	var sheet := Image.create_empty(TILE.x * 4, TILE.y * ceili(_tiles.size() / 4.0), false, Image.FORMAT_RGB8)
	for index in _tiles.size():
		sheet.blit_rect(_tiles[index], Rect2i(Vector2i.ZERO, TILE), Vector2i(index % 4, index / 4) * TILE)
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/ride.jpg", 0.88)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(what: String, passed: bool) -> void:
	print("PASS  " if passed else "FAIL  ", what)
	_failures += 0 if passed else 1
