extends SceneTree
## One sheet of close-ups of a character in the game: hands, back, front, walking and running.
## Usage: -s res://tests/character_sheet.gd -- Name. Look at test_output/small/character_name.jpg.
func _initialize() -> void: _run()
func _run() -> void:
	var words := Array(OS.get_cmdline_user_args()); var stride := "stride" in words; words.erase("stride") # "stride": nine moments of a run from the front, to see whether clothes cut through each other. Saves stride_<name>.jpg.
	var who := " ".join(words)
	await process_frame
	root.mode = Window.MODE_WINDOWED; root.size = Vector2i(1000,1000)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; (main.get_node("Hud") as CanvasLayer).hide()
	main.get_node("Atmosphere").call("set_quality",2); main.get_node("Atmosphere").call("set_weather",0,true); main.get_node("Atmosphere").call("set_mood",1,true)
	main.set("_characters", main.call("find_characters", true)) # Also the bases, which the menu leaves out.
	main.call("change_character",who)
	var player: Node3D = main.get_node("Player"); var cam := Camera3D.new(); root.add_child(cam); cam.fov = 35.0
	if main.get("_character") != who:
		print("No character called '%s'. The menu has: %s" % [who, ", ".join((main.call("find_characters", true) as Dictionary).keys())])
		quit(1)
		return
	var sheet := Image.create(1950, 1950, false, Image.FORMAT_RGB8)
	var shot := 0
	await create_timer(2.0).timeout
	var model: Node3D = player.get_node("Model"); var sk: Skeleton3D = model.find_children("*","Skeleton3D",true,false)[0]
	cam.make_current()
	# name, bone to look at, direction in the character's own space (front is -Z), distance, moving
	# Bone to look at, direction in the character's own space (front is -Z), distance, and 0 standing, 1 walking or 2 running.
	var shots: Array = [
			["Head", Vector3(0.0, 0.1, -1.0), 0.95, 0], ["Head", Vector3(0.8, 0.1, -1.0), 0.95, 0], ["Head", Vector3(-1.0, 0.1, -0.2), 0.95, 0],
			["hand_l", Vector3(-0.6, 0.1, -1.0), 0.6, 0], ["spine_02", Vector3(0.0, 0.1, -1.0), 3.4, 0], ["spine_02", Vector3(0.3, 0.1, 1.0), 3.4, 0],
			["spine_02", Vector3(0.9, 0.2, 1.0), 3.0, 1], ["spine_02", Vector3(-0.5, 0.2, 1.0), 3.0, 2], ["spine_02", Vector3(1.0, 0.1, -0.6), 3.4, 2]]
	if stride: shots = range(9).map(func(i: int) -> Array: return ["spine_01", Vector3([-0.6, 0.0, 0.6][i % 3], 0.1, -1.0), 2.0, 2])
	for s: Array in shots:
		if s[3] > 0: Input.action_press(&"move_forward")
		if s[3] > 1: Input.action_press(&"run")
		var until := Time.get_ticks_msec() + (1300 if s[3] else 500) + (shot * 83 if stride else 0)
		while Time.get_ticks_msec() < until:
			await process_frame
			var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(s[0])).origin
			cam.global_position = at + model.global_basis.orthonormalized() * (s[1] as Vector3).normalized() * s[2]; cam.look_at(at)
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(650, 650, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(0, 0, 650, 650), Vector2i(shot % 3, shot / 3) * 650)
		shot += 1
		Input.action_release(&"move_forward"); Input.action_release(&"run")
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/%s_%s.jpg" % ["stride" if stride else "character", who.to_snake_case()], 0.9)
	quit()
