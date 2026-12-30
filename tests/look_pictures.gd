extends SceneTree
## One place on a map in all four moods, with every look slider at its original value, and how strong the colors are.
## Use it to tune moods, skies and colors. Saves test_output/small/look_<map>.jpg, about 15 seconds.
## Usage: <godot> --path . -s res://tests/look_pictures.gd -- valley
##        add places to see as x,z,turn or x,z,turn,tilt,up: the camera then stands there, `up` metres above the ground: -- valley 0,40,0 10,-30,90,-20,12
##        add moods=1 for only some moods (0 golden hour, 1 morning, 2 night, 3 dread), or weather=2

const Places := preload("res://tests/places.gd")
const TILE := Vector2i(800, 450)


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	var title: String = given[0]
	var moods: Array[int] = [0, 1, 2, 3]
	var weather := 0
	var spots: Array[PackedFloat64Array] = []
	for word in given.slice(1):
		if word.begins_with("moods="):
			moods.assign(Array(word.trim_prefix("moods=").split_floats(",")).map(func(one: float) -> int: return int(one)))
		elif word.begins_with("weather="):
			weather = int(word.trim_prefix("weather="))
		else:
			spots.append(word.split_floats(","))
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	Places.open(main)
	root.add_child(main)
	await create_timer(0.3).timeout
	await main.call("change_map", title.capitalize())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var map := main.get_node("Map") as GameMap
	var atmosphere: Node = main.get_node("Atmosphere")
	var plain: Node = (atmosphere.get_script() as Script).new()
	for key: StringName in LookPanel.SLIDERS:
		atmosphere.set(key, plain.get(key))
	plain.free()
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", weather, true)
	var spawn: Vector3 = map.get_node("SpawnPoint").global_position
	if spots.is_empty():
		spots.append(PackedFloat64Array([spawn.x, spawn.z, 0.0]))
	var camera := Camera3D.new()
	camera.far = (main.get_node("FollowCamera/Camera") as Camera3D).far
	camera.fov = 62.0
	main.add_child(camera)
	var shots: Array[Image] = []
	for spot in spots:
		main.get_node("Player").call("place_at", map.terrain.ground(Vector2(spot[0], spot[1])) + Vector3.UP * 0.1)
		(main.get_node("FollowCamera") as Node3D).rotation_degrees = Vector3(-7.0, spot[2], 0.0)
		if spot.size() > 3:
			camera.position = map.terrain.ground(Vector2(spot[0], spot[1])) + Vector3.UP * (spot[4] if spot.size() > 4 else 1.7)
			camera.rotation_degrees = Vector3(spot[3], spot[2], 0.0)
			(main.get_node("Player") as Node3D).hide()
			camera.current = true
		for mood in moods:
			atmosphere.call("set_mood", mood, true)
			await create_timer(0.9 if mood == moods[0] else 0.5).timeout
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
			shots.append(shot)
			print("mood %d at %.0f, %.0f: %s" % [mood, spot[0], spot[1], _measure(shot)])
	var wide := 1 if shots.size() == 1 else 2
	var sheet := Image.create_empty(TILE.x * wide, TILE.y * ceili(shots.size() / float(wide)), false, Image.FORMAT_RGB8)
	for index in shots.size():
		sheet.blit_rect(shots[index], Rect2i(Vector2i.ZERO, TILE), Vector2i(index % wide * TILE.x, index / wide * TILE.y))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/look_%s.jpg" % title, 0.88)
	main.queue_free()
	await process_frame
	quit()


func _measure(shot: Image) -> String:
	var lights: Array[float] = []
	var vivid := 0
	for y in range(0, TILE.y, 3):
		for x in range(0, TILE.x, 3):
			var color := shot.get_pixel(x, y)
			lights.append(color.get_luminance())
			vivid += int(color.s > 0.6 and color.v > 0.6)
	lights.sort()
	var count := lights.size()
	return "dark %.2f, middle %.2f, bright %.2f, vivid %d%%" % [lights[count / 20], lights[count / 2], lights[count * 19 / 20], vivid * 100 / count]
