extends SceneTree
## Saves one sheet to test_output/small/glow.jpg: the runes at night from near, middle and far, and the moon.


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame # The scene tree is not ready before this.
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.get_node("Hud").hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", 0, true)
	atmosphere.call("set_mood", 2, true)
	var land: RefCounted = main.get_node("Map").get("terrain")
	var circle: Vector2 = ValleyRuins.CIRCLE
	var camera := Camera3D.new()
	camera.far = 7000.0
	main.add_child(camera)
	camera.current = true
	main.get_node("Player").call("place_at", Vector3(circle.x, float(land.call("height_at", circle.x, circle.y + 2.5)) + 0.1, circle.y + 2.5))
	# Metres east and south of the stone circle, height, then camera tilt, turn and angle of view.
	var views: Array[Array] = [
		[0.0, 6.5, 3.2, -18.0, 0.0, 62.0], [-15.0, 5.0, 3.0, -6.0, -72.0, 62.0],
		[-38.0, 10.0, 4.5, -4.0, -75.0, 62.0], [-10.0, 10.0, 14.0, 22.0, 14.0, 62.0]]
	var sheet := Image.create_empty(1280, 800, false, Image.FORMAT_RGB8)
	for index in views.size():
		var view := views[index]
		var x: float = circle.x + view[0]
		var z: float = circle.y + view[1]
		camera.position = Vector3(x, float(land.call("height_at", x, z)) + view[2], z)
		camera.rotation_degrees = Vector3(view[3], view[4], 0.0)
		camera.fov = view[5]
		await create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(640, 400, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(0, 0, 640, 400), Vector2i((index % 2) * 640, floori(index / 2.0) * 400))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/glow.jpg", 0.9)
	main.queue_free()
	await process_frame
	quit()
