extends SceneTree
## Heads as the camera walks around them, in the game's own look: test_output/small/turn.jpg, one row each.
## Usage: -s res://tests/face_turn.gd -- Yuna Jericho. Add below to look up at them, close for only the face, or numbers for other angles (0 is the front, 90 the
## side the character's left eye is on). Every picture is also kept in test_output/turn/<name>_<angle>.png, for "make.py overlay".

const SIZE: int = 400
const ANGLES: Array[float] = [0.0, 20.0, 40.0, 55.0, 70.0, 80.0, 90.0, -45.0]
## How far the sun stands to the character's left. It stays there, so only the view changes.
const SUN: float = 30.0


func _initialize() -> void:
	_run()


func _run() -> void:
	var people: Array[String] = []
	var angles: Array[float] = []
	var close := false
	var below := false # Looks up at the head, where hair that floats shows its gap.
	for word in OS.get_cmdline_user_args():
		if word == "close":
			close = true
		elif word == "below":
			below = true
		elif word.is_valid_float():
			angles.append(word.to_float())
		else:
			people.append(word)
	if angles.is_empty():
		angles = ANGLES.duplicate()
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
	air.call("set_mood", 1, true)
	var player: Node3D = main.get_node("Player")
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 7.0 if close else 10.0 # From far away, because drawings have no perspective.
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	DirAccess.make_dir_recursive_absolute("res://test_output/turn")
	var sheet := Image.create(SIZE * angles.size(), SIZE * people.size(), false, Image.FORMAT_RGB8)
	await create_timer(1.0).timeout
	player.set_physics_process(false)
	for row in people.size():
		main.call("change_character", people[row])
		await create_timer(0.6).timeout
		var model := player.get_node_or_null("Model") as InkCharacter
		if model == null:
			print("No built face to picture on ", people[row])
			quit(1)
			return
		model._next_blink = 1000.0
		model._next_smirk = 1000.0
		var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var sun: Vector3 = (air.get("_sun") as Node3D).global_basis.z
		model.global_rotation.y = atan2(-sun.x, -sun.z) - deg_to_rad(SUN)
		camera.make_current()
		for column in angles.size():
			var head := Transform3D()
			for frame in 6: # The camera goes along with the head, which never quite stands still.
				var now := skeleton.global_transform * skeleton.get_bone_global_pose(model._head_bone) * model._head_bind
				head = Transform3D(now.basis.orthonormalized(), (skeleton.global_transform * skeleton.get_bone_global_pose(model._head_bone)).origin)
				var middle := head.origin + head.basis.y * 0.08
				camera.global_position = middle + head.basis * (Basis(Vector3.UP, deg_to_rad(angles[column])) * (Vector3(0.0, -1.15, 2.1) if below else Vector3(0.0, 0.0, 2.4)))
				camera.look_at(middle, head.basis.y)
				await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.save_png("res://test_output/turn/%s_%d.png" % [people[row].to_lower().replace(" ", "_"), int(angles[column])])
			picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(0, 0, SIZE, SIZE), Vector2i(column, row) * SIZE)
	sheet.save_jpg("res://test_output/small/turn.jpg", 0.9)
	quit()
