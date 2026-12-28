extends SceneTree
## Close-ups of characters' hair, standing and running, one row each, to compare versions of somebody.
## Usage: -s res://tests/hair_pictures.gd -- Beatrice Jericho. Look at test_output/small/hair.jpg.
const SIZE := 520


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(900, 900)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	main.get_node("Atmosphere").call("set_quality", 2)
	var player: Node3D = main.get_node("Player")
	var start := player.global_position
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 35.0
	camera.make_current()
	var people := OS.get_cmdline_user_args()
	# Direction in the character's own space (front is -Z), distance, and whether they run.
	var shots: Array[Array] = [[Vector3(0.0, 0.05, -1.0), 0.8, false], [Vector3(-0.7, 0.1, -1.0), 0.8, false], [Vector3(0.7, 0.1, -1.0), 0.8, false],
			[Vector3(1.0, 0.1, 0.1), 1.3, false], [Vector3(0.2, 0.2, 1.0), 1.4, false], [Vector3(0.6, 0.25, 1.0), 2.0, true], [Vector3(-1.0, 0.15, 0.1), 2.0, true]]
	var sheet := Image.create(SIZE * shots.size(), SIZE * people.size(), false, Image.FORMAT_RGB8)
	for row in people.size():
		main.call("change_character", people[row])
		player.call("place_at", start)
		await create_timer(1.2).timeout
		var model: Node3D = player.get_node("Model")
		var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for shot in shots.size():
			var runs: bool = shots[shot][2]
			if runs:
				Input.action_press(&"move_forward")
				Input.action_press(&"run")
			var until := Time.get_ticks_msec() + (1600 if runs else 350)
			while Time.get_ticks_msec() < until:
				await process_frame
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin + Vector3(0.0, 0.05 if shot < 3 else -0.05, 0.0)
				camera.global_position = at + model.global_basis.orthonormalized() * (shots[shot][0] as Vector3).normalized() * float(shots[shot][1])
				camera.look_at(at)
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(0, 0, SIZE, SIZE), Vector2i(shot, row) * SIZE)
			Input.action_release(&"move_forward")
			Input.action_release(&"run")
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/hair.jpg", 0.92)
	quit()
