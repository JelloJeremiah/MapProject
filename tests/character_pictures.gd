extends SceneTree
## Close-up pictures of a character moving, saved to test_output/, and one of the Tab menu.
## Add the name of someone other than the ranger, as the menu shows it, to picture them.

const PictureSaver := preload("res://tests/picture_saver.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for word in OS.get_cmdline_user_args():
		main.call("change_character", word)
	(main.get_node("Hud/LookPanel") as Control).show()
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	PictureSaver.save(root.get_texture().get_image(), "c0_menu")
	(main.get_node("Hud") as CanvasLayer).hide()
	main.get_node("Atmosphere").call("set_quality", 2)
	main.get_node("Atmosphere").call("set_mood", 0, true)
	main.set_physics_process(false)
	var player: CharacterBody3D = main.get_node("Player")
	var camera: Node3D = main.get_node("FollowCamera")
	camera.set("distance", 2.6)
	camera.set("look_height", 1.1)
	await _shot(player, camera, "c1_idle_front", Vector3.ZERO, false, 160.0, 1.5)
	camera.set("distance", 1.1)
	camera.set("look_height", 1.62)
	await _shot(player, camera, "c1_face", Vector3.ZERO, false, 150.0, 0.8)
	await _shot(player, camera, "c1_face_other", Vector3.ZERO, false, 220.0, 0.3)
	camera.set("distance", 2.6)
	camera.set("look_height", 1.1)
	await _shot(player, camera, "c2_idle_back", Vector3.ZERO, false, -25.0, 0.6)
	await _shot(player, camera, "c3_walk", Vector3.FORWARD, false, 80.0, 1.4)
	await _shot(player, camera, "c3_walk2", Vector3.FORWARD, false, 80.0, 0.3)
	await _shot(player, camera, "c4_run", Vector3.FORWARD, true, 80.0, 1.2)
	player.call("request_jump")
	await _shot(player, camera, "c5_jump", Vector3.FORWARD, true, 80.0, 0.3)
	main.queue_free()
	await process_frame
	quit()


func _shot(player: Node, camera: Node3D, picture: String, direction: Vector3, run: bool, turn: float, wait: float) -> void:
	player.set("move_direction", direction)
	player.set("wants_run", run)
	camera.rotation_degrees = Vector3(-6.0, turn, 0.0)
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	PictureSaver.save(root.get_texture().get_image(), picture)