extends SceneTree
## Saves one sheet to test_output/small/undergrowth.jpg: a fallen log, bushes, ferns, flowers,
## and a wider view by day and in snow.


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
	atmosphere.call("set_mood", 1, true)
	var player: CharacterBody3D = main.get_node("Player")
	var growth: Node = main.get_node("Map/Undergrowth")
	var log_place: Vector3 = (growth.get("logs") as Array[Transform3D])[0].origin
	var bush := _nearest(growth, "Bush_Common_Flowers", player.global_position)
	var fern := _nearest(growth, "Fern_1", player.global_position)
	var flower := _nearest(growth, "Flower", player.global_position)
	# What to look at, from how far, and the weather.
	var views: Array[Array] = [
		[log_place, 3.6, 0], [bush, 4.2, 0], [fern, 3.4, 0], [flower, 3.2, 0], [bush, 11.0, 0], [log_place, 6.5, 4]]
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	var land: RefCounted = main.get_node("Map").get("terrain")
	var sheet := Image.create_empty(1800, 760, false, Image.FORMAT_RGB8)
	for index in views.size():
		var target: Vector3 = views[index][0]
		var from := _clear_view(main.get_node("Map/Foliage"), target, views[index][1])
		from.y = maxf(from.y, float(land.call("height_at", from.x, from.z)) + 0.8)
		camera.look_at_from_position(from, target + Vector3.UP * 0.3)
		player.call("place_at", target + (target - from).cross(Vector3.UP).normalized() * 1.4 + Vector3.UP * 0.4)
		atmosphere.call("set_weather", views[index][2], true)
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(608, 380, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(4, 0, 600, 380), Vector2i(index % 3 * 600, index / 3 * 380))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/undergrowth.jpg", 0.9)
	main.queue_free()
	await process_frame
	quit()


## The side of a plant from which no tree or rock is in the way.
func _clear_view(foliage: Node, target: Vector3, distance: float) -> Vector3:
	var best := Vector3.ZERO
	var widest := -1.0
	for turn in 16:
		var from := target + Vector3(cos(turn * TAU / 16.0), 0.5, sin(turn * TAU / 16.0)) * distance
		var room := INF
		for thing: Vector3 in (foliage.get("trees") as Array[Vector3]) + (foliage.get("rocks") as Array[Vector3]):
			var spot := Vector2(thing.x, thing.y)
			var near := Geometry2D.get_closest_point_to_segment(spot, Vector2(from.x, from.z), Vector2(target.x, target.z).lerp(Vector2(from.x, from.z), 0.3))
			room = minf(room, spot.distance_to(near))
		if room > widest:
			widest = room
			best = from
	return best


func _nearest(growth: Node, plant: String, place: Vector3) -> Vector3:
	var best := Vector3.INF
	for patch: Node in growth.get_children():
		if not patch is MultiMeshInstance3D or not patch.name.begins_with(plant):
			continue
		var many := (patch as MultiMeshInstance3D).multimesh
		for index in many.instance_count:
			var spot := (patch as Node3D).position + many.get_instance_transform(index).origin
			if spot.distance_to(place) < best.distance_to(place):
				best = spot
	return best
