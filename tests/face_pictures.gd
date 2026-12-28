extends SceneTree
## Faces up close with the sun in different places, on one sheet: test_output/small/faces.jpg.
## Usage: -s res://tests/face_pictures.gd -- Yuna Beatrice. Each gets one row by day; add flat for a row without painted features.

const SIZE: int = 480
## How far the sun stands to the character's left (degrees), how far the camera does, and the mood.
const VIEWS: Array[Vector3] = [Vector3(20, 0, 1), Vector3(50, 12, 1), Vector3(-65, 35, 0), Vector3(105, -30, 1), Vector3(45, 25, 2)]


func _initialize() -> void:
	_run()


func _run() -> void:
	var people := OS.get_cmdline_user_args()
	var flat := people.has("flat")
	if flat:
		people.remove_at(people.find("flat"))
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(960, 960)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var air: Node = main.get_node("Atmosphere")
	air.call("set_quality", 2)
	air.call("set_weather", 0, true)
	var player: Node3D = main.get_node("Player")
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 20.0
	var rows := people.size() * (2 if flat else 1)
	var sheet := Image.create(SIZE * VIEWS.size(), SIZE * rows, false, Image.FORMAT_RGB8)
	await create_timer(1.0).timeout
	player.set_physics_process(false)
	for row in rows:
		main.call("change_character", people[row / 2 if flat else row])
		await create_timer(0.6).timeout
		var model := player.get_node_or_null("Model") as InkCharacter
		if model == null:
			print("No built face to picture on ", people[row / 2 if flat else row])
			quit(1)
			return
		var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		camera.make_current()
		for view in VIEWS.size():
			var set_up := VIEWS[view]
			model._face_skin.set_shader_parameter(&"face_depth", 0.0 if flat and row % 2 == 0 else 1.0)
			air.call("set_mood", int(set_up.z), true)
			await process_frame
			var sun: Vector3 = (air.get("_sun") as Node3D).global_basis.z
			# The character looks along -Z, and their left is -X.
			model.global_rotation.y = atan2(-sun.x, -sun.z) - deg_to_rad(set_up.x)
			for frame in 12:
				await process_frame
			var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin + Vector3(0, 0.07, 0)
			camera.global_position = head + Basis(Vector3.UP, model.global_rotation.y + deg_to_rad(set_up.y)) * Vector3(0, 0.03, -1.0)
			camera.look_at(head)
			for frame in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(0, 0, SIZE, SIZE), Vector2i(view, row) * SIZE)
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/faces.jpg", 0.9)
	quit()
