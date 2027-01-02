extends SceneTree
## Plays the game automatically and checks that moving, running, jumping and the
## valley walls work. Exit code 0 means everything passed.
## Add `-- moving`, `-- characters`, `-- weather`, `-- maps`, `-- walls_a` or `-- walls_b` to run one part, so parts can run side by side.

const Places := preload("res://tests/places.gd")
const ErrorWatch := preload("res://tests/error_watch.gd")

var _failures: int = 0
var _errors := ErrorWatch.new()


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Places.open(main)
	var player: CharacterBody3D = main.get_node("Player")
	await _frames(60)
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or parts.has("moving"):
		await _test_moving(player)
		await _test_grass(main, player)
		await _test_undergrowth(main, player)
		await _test_water(main, player)
	if parts.is_empty() or parts.has("characters"):
		await _test_characters(main, player)
	if parts.is_empty() or parts.has("weather"):
		await _test_weather(main.get_node("Atmosphere"))
	if parts.is_empty() or parts.has("maps"):
		await _test_maps(main, player)
	var directions: Array[int] = []
	if parts.is_empty() or parts.has("walls_a"):
		directions.append_array([0, 1, 2, 3])
	if parts.is_empty() or parts.has("walls_b"):
		directions.append_array([4, 5, 6, 7, 8])
	await _test_walls(main, player, directions)
	var found := _errors.take()
	_check("no errors along the way" + ("" if found.is_empty() else ": " + "; ".join(found.slice(0, 5))), found.is_empty())

	print("RESULT: ", "all passed" if _failures == 0 else "%d failed" % _failures)
	main.queue_free()
	await process_frame
	OS.remove_logger(_errors)
	quit(mini(_failures, 1))


## Every weather rolls in, soaks or whitens the ground, and clears away again.
func _test_weather(atmosphere: Node3D) -> void:
	atmosphere.call("set_weather", 0, true)
	for weather in 5:
		atmosphere.call("set_weather", weather)
		await _frames(60 * 40)
		var goal: Resource = atmosphere.get("WEATHERS")[weather]
		var arrived := is_equal_approx(atmosphere.get("soaked"), goal.get("wetness")) and is_equal_approx(atmosphere.get("snowed"), goal.get("snow_cover"))
		_check("weather arrives: %s" % goal.get("title"), arrived)
	atmosphere.call("strike")
	await _frames(2)
	_check("lightning lights the sky", float(atmosphere.get("_effects").get("flash")) > 0.5)
	await _frames(200)
	_check("the flash fades", float(atmosphere.get("_effects").get("flash")) < 0.05)
	atmosphere.call("set_weather", 0, true)


## Everyone in characters/ can be chosen, keeps the player's place, and moves properly.
func _test_characters(main: Node, player: CharacterBody3D) -> void:
	var everyone: Array = (main.call("find_characters") as Dictionary).keys()
	_check("the game starts as the ranger", main.get("_character") == "Ranger" and everyone[0] == "Ranger")
	for title: String in everyone + ["Ranger"]:
		if title != main.get("_character"):
			var before := player.global_position
			main.call("change_character", title)
			_check("%s takes the player's place" % title, main.get("_character") == title and player.global_position == before and player.get_child_count() == 2)
		await _frames(30)
		await _test_moving(player)
		await _test_habits(player)
		await _test_running_head(player)


func _test_moving(player: CharacterBody3D) -> void:
	_check("stands on the ground", player.is_on_floor())

	var model: Node3D = player.get_node("Model")
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var hand := _bone_place(skeleton, "hand_l").y - player.global_position.y
	_check("arms hang down when standing (hand at %.2f m)" % hand, hand > 0.5 and hand < 1.1)
	for run: bool in [false, true]:
		var slide := await _foot_slide(player, skeleton, run)
		_check("feet grip the ground when %s (slide %.0f%% of speed)" % ["running" if run else "walking", slide * 100.0], slide < 0.4)
	# Back to the start, so the slope there is the same every time.
	player.call("place_at", player.get("spawn_position"))
	await _frames(40)

	var walked := await _travel(player, 60)
	var pace: float = model.call("walk_speed", player.get("walk_speed"))
	_check("walks forward (%.1f m in 1 s)" % walked, walked > pace * 0.75 and walked < pace * 1.05)
	var fast: float = model.call("run_speed", player.get("run_speed"))
	Input.action_press(&"run")
	if float(model.get("sprint_build")) > 0.0: # Some need a moment for their full speed.
		await _travel(player, ceili(float(model.get("sprint_build")) * 60.0) + 6)
	var ran := await _travel(player, 60)
	_check("runs faster (%.1f m in 1 s)" % ran, ran > fast * 0.78 and ran < fast * 1.05)
	Input.action_release(&"run")
	await _frames(30)

	var height: float = model.call("jump_height", player.get("jump_height"))
	var ground := player.global_position.y
	var top := ground
	Input.action_press(&"jump")
	var was_in_air := false
	for frame in 60:
		await physics_frame
		was_in_air = was_in_air or model.call("current_state") in [&"air", &"jump"]
		top = maxf(top, player.global_position.y)
	Input.action_release(&"jump")
	_check("jumps (%.2f m)" % (top - ground), top - ground > height * 0.77 and top - ground < height * 1.24)
	_check("lands again", player.is_on_floor())
	_check("shows the jump animation", was_in_air)
	await _frames(60)
	_check("returns to standing", model.call("current_state") == &"ground")


## Grass bends under feet, and springs back instead of following a jump.
func _test_grass(main: Node, player: CharacterBody3D) -> void:
	var atmosphere: Node = main.get_node("Atmosphere")
	await _frames(30)
	var standing: Vector4 = atmosphere.get("grass_press")
	_check("grass bends under feet", standing.w > 0.95)
	Input.action_press(&"move_forward")
	await _frames(20)
	player.call("request_jump")
	await _frames(12)
	var early: Vector4 = atmosphere.get("grass_press")
	await _frames(12)
	var later: Vector4 = atmosphere.get("grass_press")
	Input.action_release(&"move_forward")
	_check("the player is still in the air", not player.is_on_floor())
	_check("grass stays behind during a jump", Vector2(early.x, early.z).is_equal_approx(Vector2(later.x, later.z)))
	_check("grass springs back during a jump (%.2f)" % later.w, absf(later.w) < 0.3)
	await _frames(60)
	_check("grass bends again after landing", float(atmosphere.get("grass_press").w) > 0.95)


## Fallen logs are solid, and nothing grows in the way of the start or the ruins.
func _test_undergrowth(main: Node, player: CharacterBody3D) -> void:
	var growth: Node = main.get_node("Map/Undergrowth")
	var logs: Array[Transform3D] = growth.get("logs")
	_check("all fallen logs found a place (%d)" % logs.size(), logs.size() == int(main.get_node("Map").get("log_count")))
	var before := player.global_position
	var resting := 0
	for place in logs:
		player.call("place_at", place.origin + Vector3.UP * 1.0)
		await _frames(40)
		if player.global_position.y > place.origin.y - 0.1:
			resting += 1
		var beside := Vector2(player.global_position.x - place.origin.x, player.global_position.z - place.origin.z)
		if beside.length() > 1.0:
			print("  slid off the log at ", place.origin)
	_check("characters can stand on logs (%d)" % resting, resting == logs.size())
	var crowding := 0
	var places: Dictionary = growth.get("_places")
	for plant: StringName in places:
		for place: Array in places[plant]:
			var spot: Vector3 = (place[0] as Transform3D).origin
			if Vector2(spot.x, spot.z).distance_to(ValleyRuins.CIRCLE) < 8.0:
				crowding += 1
	_check("the stone circle stays clear", crowding == 0)
	player.call("place_at", before)
	await _frames(30)


## The river answers to someone wading, and stays quiet when they are on dry land.
func _test_water(main: Node, player: CharacterBody3D) -> void:
	var land: RefCounted = main.get_node("Map").get("terrain")
	var ripples: Node = main.find_child("Ripples", true, false)
	await _frames(10)
	var before: int = ripples.get("rings_made")
	await _frames(120)
	_check("no ripples on dry land", ripples.get("rings_made") == before)
	var spawn: Vector3 = player.get("spawn_position")
	var x: float = land.get("river").call("center", 0.0)
	player.call("place_at", Vector3(x, float(land.call("height_at", x, 0.0)) + 0.1, 0.0))
	await _frames(150)
	var still := int(ripples.get("rings_made")) - before
	_check("gentle rings when standing in the river (%d)" % still, still >= 2 and still <= 5)
	Input.action_press(&"move_forward")
	await _frames(60)
	var wake: int = ripples.call("wake_points")
	_check("a wake when wading (%d points)" % wake, wake >= 5)
	_check("no rings trail behind", int(ripples.get("rings_made")) - before - still <= 1)
	Input.action_release(&"move_forward")
	await _frames(180)
	_check("the wake dies away after stopping", int(ripples.call("wake_points")) == 0)
	await _test_mirror(main, ripples.get_parent().get_node("Mirror"))
	player.call("place_at", spawn)
	await _frames(30)


## Reflections run only when they are wanted and water is in view.
func _test_mirror(main: Node, mirror: SubViewport) -> void:
	var atmosphere: Node = main.get_node("Atmosphere")
	var camera: Node3D = main.get_node("FollowCamera")
	var chosen: int = atmosphere.get("quality")
	var strength: float = atmosphere.get("reflections")
	var tilt := camera.rotation_degrees
	atmosphere.set("reflections", 1.0)
	camera.rotation_degrees = Vector3(-15.0, 0.0, 0.0)
	atmosphere.call("set_quality", 2)
	await _frames(20)
	_check("the river reflects on High", mirror.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	var eye := root.get_camera_3d().global_transform
	var twice: Transform3D = mirror.call("mirrored", mirror.call("mirrored", eye))
	_check("mirroring twice returns the same view", twice.is_equal_approx(eye))
	atmosphere.call("set_quality", 0)
	await _frames(3)
	_check("no reflections on Low", mirror.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	atmosphere.call("set_quality", chosen)
	atmosphere.set("reflections", strength)
	atmosphere.call("apply")
	camera.rotation_degrees = tilt


## The Tab menu can swap maps, and each place lets in its own share of sun and weather.
## Whether each map holds together is checked by map_check.gd.
func _test_maps(main: Node, player: CharacterBody3D) -> void:
	var atmosphere: Node = main.get_node("Atmosphere")
	var weather: int = atmosphere.get("weather_index")
	var quality: int = atmosphere.get("quality")
	atmosphere.call("set_weather", 2, true)
	_check("rain soaks the open valley", float(atmosphere.get("soaked")) > 0.5)
	var sun: Light3D = atmosphere.get_node("Sun")
	_check("the sun shines in the valley", sun.light_energy > 0.1)
	await main.call("change_map", "Underground")
	await _frames(60)
	var map: Node = main.get_node("Map")
	_check("the map changes", map.scene_file_path.ends_with("underground.tscn"))
	_check("the player stands on the new map", player.is_on_floor())
	_check("no rain, puddles or sun underground", float(atmosphere.get("soaked")) == 0.0 and not atmosphere.get("_effects").get("_rain").visible and sun.light_energy == 0.0)
	for level: int in [2, 1, 0]:
		atmosphere.call("set_quality", level)
		await _frames(150)
		var shading := 0
		for light: Light3D in map.get_node("Lights").find_children("*", "Light3D", true, false):
			shading += 1 if light.shadow_enabled else 0
		_check("few lights cast shadows, quality %d (%d)" % [level, shading], shading == [0, 2, 4][level])
	atmosphere.call("set_quality", quality)
	await main.call("change_map", "Valley")
	await _frames(60)
	_check("the valley comes back", main.get_node("Map").scene_file_path.ends_with("valley.tscn") and player.is_on_floor())
	_check("the rain is back too", float(atmosphere.get("soaked")) > 0.5 and sun.light_energy > 0.05)
	atmosphere.call("set_weather", weather, true)


## Run and jump at the walls in eight directions,
## then at the waterfall (8): nobody should get out.
func _test_walls(main: Node, player: CharacterBody3D, directions: Array[int]) -> void:
	if directions.is_empty():
		return
	var map: Node = main.get_node("Map")
	var spawn: Vector3 = player.get("spawn_position")
	main.set_physics_process(false)
	player.set("wants_run", true)
	for direction in directions:
		player.call("place_at", spawn)
		player.set("move_direction", Vector3.FORWARD.rotated(Vector3.UP, direction * TAU / 8.0))
		if direction == 8:
			var pool: Vector2 = map.get("terrain").get("river").get("pool")
			var beside := Vector3(pool.x + 1.0, 1.0, pool.y - 9.0)
			player.call("place_at", beside)
			player.set("move_direction", Vector3(0.0, 0.0, 1.0))
		for frame in 1200:
			if frame % 40 == 0:
				player.call("request_jump")
			await physics_frame
		var spot := player.global_position
		var land: RefCounted = map.get("terrain")
		var edge: float = land.call("edge_distance", spot.x, spot.z)
		var inside: bool = edge < 1.1 and float(land.call("from_drop", spot.x, spot.z)) > 1.0
		_check("walls hold, direction %d (edge %.2f, height %.1f)" % [direction, edge, spot.y], inside)
		# The decorative rock has no effect on people, so it must not cover the character's chest.
		var chest := spot + Vector3.UP * 1.2
		var back: Vector3 = player.get("move_direction") * -3.0
		var look := PhysicsRayQueryParameters3D.create(chest + back, chest, 2)
		_check("rock does not swallow the character, direction %d" % direction, player.get_world_3d().direct_space_state.intersect_ray(look).is_empty())


## Small habits come now and then, never the same one twice in a row, and give way when the character sets off.
func _test_habits(player: CharacterBody3D) -> void:
	var habits: Habits = player.get_node("Model").get("_habits")
	if habits == null:
		return
	for doing: StringName in [&"stand", &"walk", &"run"]:
		habits.stop()
		var played: Array[StringName] = []
		var was_busy := false
		for step in 30 * 60 * 20:
			habits.live(doing, 1.0 / 30.0)
			if habits.busy() and not was_busy:
				played.append(habits._lately[-1])
			was_busy = habits.busy()
		var repeats := 0
		for index in range(1, played.size()):
			repeats += int(played[index] == played[index - 1])
		_check("habits vary while in a %s (%d in 20 minutes, %d repeats)" % [doing, played.size(), repeats], played.size() > 8 and played.size() < 90 and repeats == 0)
	habits.stop()
	await _frames(60)
	habits.play(&"other_leg" if habits.moves.has_animation(&"other_leg") else habits.moves.get_animation_list()[0])
	await _frames(90)
	Input.action_press(&"move_forward")
	await _frames(60)
	_check("a standing habit ends when setting off", not habits.busy())
	Input.action_release(&"move_forward")
	await _frames(40)


## Someone running looks where they are going, and characters with a face show the effort.
func _test_running_head(player: CharacterBody3D) -> void:
	var model := player.get_node("Model") as CharacterModel
	if model.own_run == null:
		return
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head := skeleton.find_bone("Head")
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _frames(90)
	var tilt := 0.0
	var turn := 0.0
	var brow := 0.0
	var face := model.get("_face") as MeshInstance3D
	for frame in 90:
		await _frames(1)
		var way := skeleton.get_bone_global_pose(head).basis * skeleton.get_bone_global_rest(head).basis.inverse()
		tilt += rad_to_deg(asin(clampf(way.orthonormalized().x.y, -1.0, 1.0))) / 90.0
		turn += rad_to_deg(atan2(way.z.x, way.z.z)) / 90.0
		if face != null and face.get("blend_shapes/focus") != null:
			brow = maxf(brow, face.get("blend_shapes/focus"))
	_check("the head is held straight when running (tilted %.0f, turned %.0f degrees)" % [tilt, turn], absf(tilt) < 5.0 and absf(turn) < 6.0)
	_check("running shows on the face (%.2f)" % brow, face == null or face.get("blend_shapes/focus") == null or brow > 0.3)
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	await _frames(40)


## Typical sideways speed of whichever foot is lowest, as a share of the walking speed.
func _foot_slide(player: CharacterBody3D, skeleton: Skeleton3D, run: bool) -> float:
	Input.action_press(&"move_forward")
	if run:
		Input.action_press(&"run")
	await _frames(60)
	var slides: Array[float] = []
	for frame in 90:
		var before := [_bone_place(skeleton, "ball_l"), _bone_place(skeleton, "ball_r")]
		await physics_frame
		await process_frame
		var after := [_bone_place(skeleton, "ball_l"), _bone_place(skeleton, "ball_r")]
		var foot := 0 if after[0].y < after[1].y else 1
		var step: Vector3 = after[foot] - before[foot]
		if after[foot].y - player.global_position.y < 0.05:
			slides.append(Vector2(step.x, step.z).length() * 60.0)
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	slides.sort()
	if slides.is_empty():
		return 1.0
	var speed := float(player.get_node("Model").call("run_speed", player.get("run_speed"))) if run else float(player.get_node("Model").call("walk_speed", player.get("walk_speed")))
	return slides[slides.size() / 2] / speed


func _bone_place(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _travel(player: CharacterBody3D, frames: int) -> float:
	var start := player.global_position
	Input.action_press(&"move_forward")
	await _frames(frames)
	Input.action_release(&"move_forward")
	return start.distance_to(player.global_position)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(what: String, passed: bool) -> void:
	print("PASS  " if passed else "FAIL  ", what)
	if not passed:
		_failures += 1
