extends SceneTree
## Worn edges of whole modeled houses (art/models/town/edges.py): each view without them on the left and with them on the right.
## The houses stand on the open land one after another, so every style can be looked at, also those no map uses yet.
## Saves test_output/small/edges_<style>.jpg. About 15 seconds; styles can run side by side.
## Usage: <godot> --path . -s res://tests/edge_pictures.gd -- steam_slum

const Places := preload("res://tests/places.gd")
const TILE := Vector2i(800, 450)
const SPOT := Vector2(8.0, 4.0) ## Where the houses stand.
## What the model's name begins with, how far from its front corner the camera stands, how high it looks, and the mood.
const VIEWS: Array[Array] = [["home_", 2.6, 1.6, 1], ["shop_", 3.0, 1.6, 1], ["large_", 3.0, 2.8, 1], ["small_", 2.2, 1.0, 1], ["home_", 11.0, 3.5, 0]]


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	var style: String = given[0] if not given.is_empty() else "steam_slum"
	var kit := load("res://styles/%s.tres" % style) as BuildStyle
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Places.open(main)
	await create_timer(0.3).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	(main.get_node("Player") as Node3D).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	await main.call("change_map", "Open Land")
	atmosphere.call("set_weather", 0, true)
	var map := main.get_node("Map") as GameMap
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.fov = 65.0
	camera.current = true
	var sheet := Image.create_empty(TILE.x * 2, TILE.y * VIEWS.size(), false, Image.FORMAT_RGB8)
	for index in VIEWS.size():
		var view := VIEWS[index]
		var windows := MapWindows.new() # Models bring their windows, and those of the map are finished.
		windows.build(map)
		map.windows = windows
		var models := TownModels.new()
		models.build(map)
		var fitting := TownModels.notes(kit.town).keys().filter(func(title: String) -> bool:
			return title.begins_with(view[0]) and models.mesh(kit.town, title + "_edges") != null)
		if fitting.is_empty():
			print("FAIL  no worn %s in %s" % [view[0], style])
			quit(1)
			return
		var title: String = fitting[index % fitting.size()]
		var box := TownModels.box_of(kit.town, title)
		var level := -INF
		for corner: Vector2 in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y)]:
			level = maxf(level, map.terrain.ground(SPOT + corner).y)
		var place := Transform3D(Basis(), Vector3(SPOT.x, level, SPOT.y))
		models.raise(kit.town, title, place, kit)
		models.finish()
		map.add_child(models)
		windows.finish()
		map.add_child(windows)
		var out := Vector3(box.end.x, 0.0, box.end.y)
		var eye := place * (out + Vector3(0.45, 0.0, 0.9).normalized() * float(view[1]) + Vector3.UP * 1.7)
		camera.look_at_from_position(eye, place * (out + Vector3(-0.3, view[2], 0.0)))
		atmosphere.call("set_mood", view[3], true)
		var strips := models.get_node("WornEdges") as MeshInstance3D
		for side in 2:
			strips.visible = side == 1
			await create_timer(0.7).timeout
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x * side, TILE.y * index))
		print("%s: %s" % [style, title])
		models.hide() # Not freed: the map keeps a list of its lamps.
		windows.hide()
	sheet.save_jpg("res://test_output/small/edges_%s.jpg" % style, 0.9)
	main.queue_free()
	await process_frame
	quit()
