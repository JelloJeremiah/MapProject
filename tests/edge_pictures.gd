extends SceneTree
## Worn edges of whole modeled houses (art/models/town/edges.py): each view without them on the left and with them on the right.
## Saves test_output/small/edges_<style>.jpg. About 15 seconds; styles can run side by side.
## Usage: <godot> --path . -s res://tests/edge_pictures.gd -- steam_slum

const Places := preload("res://tests/places.gd")
const TILE := Vector2i(800, 450)
## Houses in the order they stand in Hillfold, how far from the front corner the camera stands, how high it looks, and the mood.
const VIEWS: Array[Array] = [[2, 2.6, 1.6, 1], [5, 3.0, 1.6, 1], [7, 3.0, 2.8, 1], [3, 2.2, 1.0, 1], [4, 11.0, 3.5, 0]]


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	var style: String = given[0] if not given.is_empty() else "steam_slum"
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Places.open(main)
	await create_timer(0.3).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	Places.build_like(self, style)
	await main.call("change_map", "Hillfold")
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.fov = 65.0
	camera.current = true
	var houses := main.get_node("Map").find_children("WornEdges", "MeshInstance3D", true, false)
	print("%d houses with worn edges" % houses.size())
	var sheet := Image.create_empty(TILE.x * 2, TILE.y * VIEWS.size(), false, Image.FORMAT_RGB8)
	for index in VIEWS.size():
		var view := VIEWS[index]
		var strips: MeshInstance3D = houses[int(view[0]) % houses.size()]
		var house := strips.get_parent() as ModelHouse
		var out := Vector3(house.size.x * 0.5, 0.0, house.size.y * 0.5)
		var aim := house.global_transform * (out + Vector3(-0.3, view[2], 0.0))
		var eye := house.global_transform * (out + Vector3(0.45, 0.0, 0.9).normalized() * float(view[1]) + Vector3.UP * 1.7)
		eye.y = maxf(eye.y, (main.get_node("Map") as GameMap).terrain.ground(Vector2(eye.x, eye.z)).y + 1.5)
		camera.look_at_from_position(eye, aim)
		atmosphere.call("set_weather", 0, true)
		atmosphere.call("set_mood", view[3], true)
		for side in 2:
			for one: MeshInstance3D in houses:
				one.visible = side == 1
			await create_timer(0.7).timeout
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x * side, TILE.y * index))
	sheet.save_jpg("res://test_output/small/edges_%s.jpg" % style, 0.9)
	quit()
