extends SceneTree
## Saves close-ups of the ranger wading in the river to test_output/.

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
	# Name: starting z, camera tilt and turn, mood, wading or standing.
	var views: Dictionary[String, Array] = {
		"r1_wading": [6.0, Vector2(-28, 20), 0, true],
		"r2_standing": [-6.0, Vector2(-14, 150), 0, false],
		"r3_night": [6.0, Vector2(-22, 20), 2, true],
	}
	for view: String in views:
		var z: float = views[view][0]
		var x: float = land.call("stream_center", z)
		player.call("place_at", Vector3(x, float(land.call("height_at", x, z)) + 0.1, z))
		camera.rotation_degrees = Vector3(views[view][1].x, views[view][1].y, 0.0)
		atmosphere.call("set_mood", views[view][2], true)
		await create_timer(1.5).timeout
		if views[view][3]:
			Input.action_press(&"move_forward")
		await create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		PictureSaver.save(root.get_texture().get_image(), view)
		Input.action_release(&"move_forward")
	main.queue_free()
	await process_frame
	quit()
