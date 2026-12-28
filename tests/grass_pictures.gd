extends SceneTree
## Saves one sheet to test_output/small/grass.jpg: beside a flower, standing on it, and jumping from it.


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
	var flower := _flower_near(main.get_node("Map/Foliage"), player.global_position)
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	camera.look_at_from_position(flower + Vector3(1.6, 2.3, 2.0), flower + Vector3.UP * 0.35)
	var sheet := Image.create_empty(1500, 500, false, Image.FORMAT_RGB8)
	for index in 3:
		player.call("place_at", flower + Vector3(2.5 if index == 0 else 0.03, 0.15, 0.0))
		await create_timer(1.0).timeout
		if index == 2:
			player.call("request_jump")
			await create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(800, 500, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(150, 0, 500, 500), Vector2i(index * 500, 0))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/grass.jpg", 0.9)
	main.queue_free()
	await process_frame
	quit()


## Flower patches are the ones whose mesh has only petals, 45 points.
func _flower_near(foliage: Node, place: Vector3) -> Vector3:
	var best := Vector3.INF
	for patch: MultiMeshInstance3D in foliage.get_node("Grass").get_children():
		if (patch.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() != 45:
			continue
		for index in patch.multimesh.instance_count:
			var spot := patch.multimesh.get_instance_transform(index).origin
			if spot.distance_to(place) < best.distance_to(place):
				best = spot
	return best
