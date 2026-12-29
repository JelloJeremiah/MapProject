extends SceneTree
## Somebody changing into their second form and back, as the player sees it, on one sheet: test_output/small/change.jpg.
## Usage: <godot> --path . -s res://tests/change_pictures.gd -- Yuna
## Add moments in seconds of the clip (3.1 4.4) to see only those, larger.

const ON: Array[float] = [0.2, 0.8, 1.04, 1.2, 1.36, 1.55, 1.8, 2.05, 2.4, 2.65, 2.85, 3.02, 3.3, 3.55, 3.75, 3.92, 4.08, 4.35, 4.5, 4.65, 4.95, 5.27, 5.4, 5.55, 5.75, 6.4, 7.2]
const OFF: Array[float] = [6.0, 5.4, 4.5, 4.0, 3.0, 2.0, 1.4, 1.1, 0.5]


func _initialize() -> void:
	_run()


func _run() -> void:
	var asked := OS.get_cmdline_user_args()
	var moments: Array[float] = []
	for word in asked.slice(1):
		moments.append(float(word))
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 800)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	(main.get_node("Hud") as CanvasLayer).hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.get_node("Atmosphere").call("set_quality", 2)
	main.call("change_character", asked[0])
	var player := main.get_node("Player") as Player
	await create_timer(2.5).timeout
	var shots: Array[Image] = []
	for way: Array[float] in ([moments] if not moments.is_empty() else [ON, OFF]):
		var clock := Time.get_ticks_usec()
		player.change_form()
		print("Starting took %.0f ms" % ((Time.get_ticks_usec() - clock) / 1000.0))
		var suit := player.suit()
		suit.set_process(false)
		for moment in way:
			while absf(suit.time() - moment) > 0.001: # Step by step, so that what lags behind keeps up.
				var step := signf(suit._way) * (moment - suit.time()) / absf(suit._way)
				if step <= 0.0:
					break
				suit._process(minf(step, 1.0 / 60.0))
				await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			if moments.is_empty():
				shot.resize(400, 250, Image.INTERPOLATE_LANCZOS)
			shots.append(shot)
		suit.set_process(true)
		while player.suit() != null:
			await process_frame
		await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var last := root.get_texture().get_image()
	last.resize(shots[0].get_width(), shots[0].get_height(), Image.INTERPOLATE_LANCZOS)
	shots.append(last)
	var across := 5 if moments.is_empty() else 2
	var size := shots[0].get_size()
	var sheet := Image.create(size.x * across, size.y * ceili(float(shots.size()) / across), false, shots[0].get_format())
	for index in shots.size():
		sheet.blit_rect(shots[index], Rect2i(Vector2i.ZERO, size), Vector2i(index % across, index / across) * size)
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/change.jpg", 0.88)
	print("Saved test_output/small/change.jpg")
	quit()
