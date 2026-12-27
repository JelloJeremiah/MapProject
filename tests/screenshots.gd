extends SceneTree
## Opens the game briefly and saves pictures to test_output/.


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://test_output")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var camera: Node3D = main.get_node("FollowCamera")
	await create_timer(1.5).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _save("start")
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await create_timer(2.5).timeout
	await _save("running")
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	camera.rotation_degrees = Vector3(-20.0, 150.0, 0.0)
	await create_timer(0.5).timeout
	await _save("looking_back")
	print("Frames per second: ", Engine.get_frames_per_second())
	main.queue_free()
	await process_frame
	quit()


func _save(picture: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://test_output/%s.png" % picture)
