extends SceneTree
## Plays the game automatically and checks that moving, running, jumping and the
## valley walls work. Exit code 0 means everything passed.

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	await _frames(60)
	_check("stands on the ground", player.is_on_floor())

	var walked := await _travel(player, 60)
	_check("walks forward (%.1f m in 1 s)" % walked, walked > 1.8 and walked < 2.6)
	Input.action_press(&"run")
	var ran := await _travel(player, 60)
	_check("runs faster (%.1f m in 1 s)" % ran, ran > 3.8 and ran < 5.0)
	Input.action_release(&"run")
	await _frames(30)

	var ground := player.global_position.y
	var top := ground
	Input.action_press(&"jump")
	for frame in 60:
		await physics_frame
		top = maxf(top, player.global_position.y)
	Input.action_release(&"jump")
	_check("jumps (%.2f m)" % (top - ground), top - ground > 1.0 and top - ground < 1.6)
	_check("lands again", player.is_on_floor())

	# Run and jump at the walls in eight directions: nobody should get out.
	var map: Node = main.get_node("Map")
	var spawn: Vector3 = player.get("spawn_position")
	main.set_physics_process(false)
	player.set("wants_run", true)
	for direction in 8:
		player.call("place_at", spawn)
		player.set("move_direction", Vector3.FORWARD.rotated(Vector3.UP, direction * TAU / 8.0))
		for frame in 1200:
			if frame % 40 == 0:
				player.call("request_jump")
			await physics_frame
		var spot := player.global_position
		var land: RefCounted = map.get("terrain")
		var edge: float = land.call("edge_distance", spot.x, spot.z)
		var inside: bool = edge < 1.1 and spot.z > float(land.call("cliff_line", spot.x)) + 1.0
		_check("walls hold, direction %d (edge %.2f, height %.1f)" % [direction, edge, spot.y], inside)

	print("RESULT: ", "all passed" if _failures == 0 else "%d failed" % _failures)
	main.queue_free()
	await process_frame
	quit(mini(_failures, 1))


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
