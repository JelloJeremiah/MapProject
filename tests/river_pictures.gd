extends SceneTree
## Saves close-ups of the ranger wading in the river to test_output/. Add `-- r1 r4` for only some.

const PictureSaver := preload("res://tests/picture_saver.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame # The scene tree is not ready before this.
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var camera: Node3D = main.get_node("FollowCamera")
	var player: CharacterBody3D = main.get_node("Player")
	var atmosphere: Node3D = main.get_node("Atmosphere")
	var land: RefCounted = main.get_node("Map").get("terrain")
	main.get_node("Hud").hide()
	atmosphere.call("set_quality", 2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Name: starting z, camera tilt and turn, mood, and the way to run (or none).
	var views: Dictionary[String, Array] = {
		"r1_wading": [6.0, Vector2(-28, 20), 0, &"move_forward"],
		"r2_standing": [-6.0, Vector2(-14, 150), 0, &""],
		"r3_night": [6.0, Vector2(-22, 20), 2, &"move_forward"],
		"r4_side": [6.0, Vector2(-20, 110), 0, &"move_right"],
	}
	var clear := _clear_stretch(land, main.find_child("River", true, false).get("_stones"))
	print("Running from z %.1f" % clear)
	var wanted := OS.get_cmdline_user_args()
	for view: String in views:
		if not wanted.is_empty() and not wanted.has(view.get_slice("_", 0)):
			continue
		var z: float = clear if views[view][3] != &"" else views[view][0]
		var x: float = land.get("river").call("center", z)
		player.call("place_at", Vector3(x, float(land.call("height_at", x, z)) + 0.1, z))
		camera.rotation_degrees = Vector3(views[view][1].x, views[view][1].y, 0.0)
		atmosphere.call("set_mood", views[view][2], true)
		await create_timer(1.5).timeout
		var way: StringName = views[view][3]
		if way != &"":
			Input.action_press(&"run")
			Input.action_press(way)
		await create_timer(1.1).timeout
		await RenderingServer.frame_post_draw
		print(view, " moved %.1f m" % Vector2(player.global_position.x - x, player.global_position.z - z).length())
		PictureSaver.save(root.get_texture().get_image(), view)
		if way != &"":
			Input.action_release(&"run")
			Input.action_release(way)
	main.queue_free()
	await process_frame
	quit()


## Where the ranger can run downstream the furthest without meeting a stone.
func _clear_stretch(land: RefCounted, stones: Array[Vector3]) -> float:
	var best := 0.0
	var longest := 0.0
	for start in range(20, -40, -1):
		var room := 12.0
		for stone in stones:
			var ahead := start - stone.y
			if ahead > -1.5 and absf(stone.x - float(land.get("river").call("center", stone.y))) < 0.9 + stone.z:
				room = minf(room, ahead)
		if room > longest:
			longest = room
			best = start
	return best
