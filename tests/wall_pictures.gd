extends SceneTree
## Walls up close and at a slant, on one sheet, and how fast they draw. Checks the depth in shaders/depth.gdshaderinc.
## Saves test_output/small/walls.jpg, or walls_<map>.jpg.
## Usage: <godot> --path . --quit-after 90000 -s res://tests/wall_pictures.gd
##        add `speed` to print frames per second at each quality instead (run it alone): -- speed
##        or a map's name for only its walls, so that maps can run side by side: -- granvale
##        or for beams, cut ends and frames up close: -- timber
##        or for plaster against timber, at corners and with holes: -- plaster

const TILE := Vector2i(800, 450)
## Each view: map, building, where the camera is, what it looks at (both in the building's own places), and the mood.
const VIEWS: Array[Array] = [
	["Granvale", "Garage", Vector3(3.2, 1.7, 8.6), Vector3(1.0, 1.8, 6.0), 0],
	["Granvale", "Garage", Vector3(7.4, 1.6, 7.2), Vector3(1.0, 1.8, 6.0), 1],
	["Granvale", "Workshop", Vector3(1.4, 1.7, 7.4), Vector3(1.4, 1.8, 5.0), 1],
	["Granvale", "Workshop", Vector3(6.4, 5.0, 8.0), Vector3(3.0, 5.0, 5.0), 1],
	["Undercity", "Stacks", Vector3(3.4, 1.7, 7.2), Vector3(1.6, 1.8, 4.5), 1],
	["Undercity", "Stacks", Vector3(3.4, 5.0, 7.2), Vector3(1.6, 5.0, 4.5), 1],
	["Crossroads", "Tower", Vector3(3.4, 1.7, 6.2), Vector3(2.0, 1.8, 3.75), 1],
	["Crossroads", "Inn", Vector3(5.6, 1.7, 7.6), Vector3(3.6, 1.8, 5.0), 1],
	# Close-ups, for pictures only.
	["Granvale", "Workshop", Vector3(2.0, 1.6, 6.0), Vector3(0.9, 1.6, 5.0), 1],
	["Granvale", "Store", Vector3(5.5, 1.7, 7.0), Vector3(1.5, 1.6, 3.5), 0],
	["Granvale", "Store", Vector3(7.0, 1.6, 1.6), Vector3(4.0, 1.5, 0.0), 1],
	["Granvale", "Bar", Vector3(5.0, 1.7, 7.5), Vector3(3.4, 1.6, 4.5), 1],
	["Undercity", "Stacks", Vector3(3.9, 1.7, 5.7), Vector3(2.6, 0.8, 4.5), 1],
	["Undercity", "Stacks", Vector3(-1.0, 4.8, 6.0), Vector3(-2.4, 4.8, 4.5), 1],
	["Crossroads", "Tower", Vector3(2.8, 1.7, 4.8), Vector3(1.6, 1.5, 3.75), 1],
]

## Timber up close, for `-- timber`: beams, cut ends, window frames and boards.
const TIMBER: Array[Array] = [
	["Granvale", "Workshop", Vector3(-0.5, 1.5, 5.6), Vector3(0.12, 1.4, 5.0), 1],
	["Granvale", "Workshop", Vector3(1.0, 1.7, 5.9), Vector3(0.1, 1.9, 4.9), 1],
	["Undercity", "Stacks", Vector3(-1.0, 4.8, 6.0), Vector3(-2.4, 4.8, 4.5), 1],
	["Undercity", "NoodleBar", Vector3(2.6, 1.7, 5.4), Vector3(0.8, 1.9, 2.6), 1],
	["Crossroads", "Inn", Vector3(3.4, 2.3, 6.4), Vector3(3.2, 2.95, 5.2), 0],
	["Crossroads", "Inn", Vector3(4.2, 1.7, 6.4), Vector3(3.4, 3.0, 5.0), 1],
]

## Plaster near and far, for `-- plaster`.
const PLASTER: Array[Array] = [
	["Crossroads", "Inn", Vector3(9.0, 3.6, 13.0), Vector3(1.5, 4.8, 4.7), 0],
	["Crossroads", "Inn", Vector3(4.6, 4.9, 7.4), Vector3(3.6, 4.9, 4.7), 0],
	["Crossroads", "Inn", Vector3(3.4, 4.2, 5.8), Vector3(2.7, 4.1, 4.7), 1],
	["Crossroads", "Inn", Vector3(-2.0, 1.7, 0.5), Vector3(-5.5, 1.5, 4.2), 0],
	["Undercity", "Stacks", Vector3(1.2, 1.7, 9.5), Vector3(0.4, 1.8, 4.5), 1],
	["Undercity", "Stacks", Vector3(2.6, 1.7, 5.9), Vector3(1.4, 1.9, 4.5), 1],
]


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	var measure := given.has("speed")
	var timber := given.has("timber")
	var plaster := given.has("plaster")
	var views := (PLASTER if plaster else TIMBER if timber else (VIEWS.slice(0, 8) if measure else VIEWS)).filter(func(view: Array) -> bool:
		return given.is_empty() or timber or plaster or measure or given.has((view[0] as String).to_lower()))
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.fov = 65.0
	var sheet := Image.create_empty(TILE.x * 2, TILE.y * ceili(views.size() / 2.0), false, Image.FORMAT_RGB8)
	var town := ""
	for index in views.size():
		var view: Array = views[index]
		if view[0] != town:
			town = view[0]
			await main.call("change_map", town)
		camera.current = true
		atmosphere.call("set_weather", 0, true)
		atmosphere.call("set_mood", view[4], true)
		var frame := (main.get_node("Map/Buildings").get_node(view[1] as String) as Node3D).global_transform
		camera.look_at_from_position(frame * (view[2] as Vector3), frame * (view[3] as Vector3))
		if measure:
			var speeds: Array[int] = []
			for level in 3:
				atmosphere.call("set_quality", level)
				await create_timer(0.8).timeout
				var frames := Engine.get_frames_drawn()
				var began := Time.get_ticks_usec()
				await create_timer(1.2).timeout
				speeds.append(roundi((Engine.get_frames_drawn() - frames) * 1000000.0 / (Time.get_ticks_usec() - began)))
			print("%s %s, view %d: Low %d, Medium %d, High %d frames per second" % [view[0], view[1], index + 1, speeds[0], speeds[1], speeds[2]])
			continue
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), Vector2i(index % 2 * TILE.x, index / 2 * TILE.y))
	if not measure:
		DirAccess.make_dir_recursive_absolute("res://test_output/small")
		var path := "test_output/small/walls%s.jpg" % ("" if given.is_empty() else "_" + given[0])
		sheet.save_jpg("res://" + path, 0.9)
		print("Saved ", path)
	main.queue_free()
	await process_frame
	quit()
