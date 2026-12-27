extends SceneTree
## Measures loading time and frames per second at each graphics quality.
## Run it on its own: anything else running at the same time skews the numbers.


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var began := Time.get_ticks_msec()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	print("Loading took %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for level in 3:
		main.get_node("Atmosphere").call("set_quality", level)
		await create_timer(2.5).timeout
		print("Frames per second, quality %d: %d" % [level, Engine.get_frames_per_second()])
	for weather in range(1, 5):
		main.get_node("Atmosphere").call("set_weather", weather, true)
		await create_timer(2.5).timeout
		print("Frames per second, High with weather %d: %d" % [weather, Engine.get_frames_per_second()])
	main.queue_free()
	await process_frame
	quit()