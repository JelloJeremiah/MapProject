extends SceneTree
## Measures loading time and frames per second at each graphics quality.
## Add `-- river` to measure only the river, or `-- map granvale valley` for the start of other maps.
## `hillfold:steam_slum` measures it built in another style from styles/.
## Run it on its own: anything else running at the same time skews the numbers.

const Places := preload("res://tests/places.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var began := Time.get_ticks_msec()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	Places.open(main)
	root.add_child(main)
	print("Loading took %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var given := OS.get_cmdline_user_args()
	if given.size() > 1 and given[0] == "map":
		for title in given.slice(1):
			Places.build_like(self, title.get_slice(":", 1) if title.contains(":") else "")
			await _measure_map(main, title.get_slice(":", 0))
		main.queue_free()
		await process_frame
		quit()
		return
	var only_river := given.has("river")
	for level in (0 if only_river else 3):
		main.get_node("Atmosphere").call("set_quality", level)
		await create_timer(2.5).timeout
		print("Frames per second, quality %d: %d" % [level, Engine.get_frames_per_second()])
	for weather in range(1, 1 if only_river else 5):
		main.get_node("Atmosphere").call("set_weather", weather, true)
		await create_timer(2.5).timeout
		print("Frames per second, High with weather %d: %d" % [weather, Engine.get_frames_per_second()])
	# Wading, with the river filling the view.
	main.get_node("Atmosphere").call("set_weather", 0, true)
	var land: RefCounted = main.get_node("Map").get("terrain")
	var x: float = land.get("river").call("center", 6.0)
	main.get_node("Player").call("place_at", Vector3(x, float(land.call("height_at", x, 6.0)) + 0.1, 6.0))
	(main.get_node("FollowCamera") as Node3D).rotation_degrees = Vector3(-28.0, 20.0, 0.0)
	for level in 3:
		main.get_node("Atmosphere").call("set_quality", level)
		# Run back and forth, so the wake is measured too.
		Input.action_press(&"run")
		for way: StringName in [&"move_forward", &"move_back", &"move_forward", &"move_back"]:
			Input.action_press(way)
			await create_timer(0.65).timeout
			Input.action_release(way)
		print("Frames per second in the river, quality %d: %d" % [level, Engine.get_frames_per_second()])
	main.queue_free()
	await process_frame
	quit()

## The view from a map's start, looking four ways. The slowest view counts.
func _measure_map(main: Node, title: String) -> void:
	await main.call("change_map", title.capitalize())
	for level in 3:
		main.get_node("Atmosphere").call("set_quality", level)
		var slowest := INF
		for turn in 4:
			(main.get_node("FollowCamera") as Node3D).rotation_degrees = Vector3(-7.0, turn * 90.0, 0.0)
			await create_timer(0.5).timeout
			var frames := Engine.get_frames_drawn()
			var began := Time.get_ticks_usec()
			await create_timer(0.8).timeout
			slowest = minf(slowest, (Engine.get_frames_drawn() - frames) * 1000000.0 / (Time.get_ticks_usec() - began))
		print("%s, quality %d: %d frames per second at worst" % [title, level, slowest])
