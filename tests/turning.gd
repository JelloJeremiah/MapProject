extends SceneTree
## Turns the camera on the spot and measures how bright the ground at the character's feet is.
## Turning must not change the light, so a jump means shadows come and go.
## Exit code 0 = steady. The two oddest turns at each end are ignored, since sunbeams and glows can cross the spot.
## Usage: <godot> --path . -s res://tests/turning.gd -- sunken_grove valley (add 0, 1 or 2 for a quality)

const TURNS: int = 24
## The biggest change that still counts as steady.
const STEADY: float = 1.45


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	var worst := 0.0
	var titles: Array[String] = []
	var quality := 2
	for word in OS.get_cmdline_user_args():
		if word.is_valid_int():
			quality = int(word)
		else:
			titles.append(word)
	for title in titles:
		await main.call("change_map", title.capitalize())
		atmosphere.call("set_quality", quality)
		atmosphere.call("set_weather", 0, true)
		var land: RefCounted = main.get_node("Map").get("terrain")
		var spawn: Vector3 = main.get_node("Map/SpawnPoint").global_position
		for child in main.get_node("Map").get_children():
			if child is MapFoliage or child is MapUndergrowth:
				child.queue_free() # Plants and rocks near the camera would spoil the measurement.
		# The measured patch is only half a metre wide, so clumps and hollows in the ground's pattern would count as light.
		for mesh: MeshInstance3D in main.get_node("Map").find_children("*", "MeshInstance3D", true, false):
			if mesh.material_override is ShaderMaterial and (mesh.material_override as ShaderMaterial).get_shader_parameter(&"blends_ground") == true:
				(mesh.material_override as ShaderMaterial).set_shader_parameter(&"surface_kind", -1)
		(main.get_node("Player") as Node3D).hide()
		for mood in 4:
			atmosphere.call("set_mood", mood, true)
			RenderingServer.global_shader_parameter_set(&"cloud_shadow_strength", 0.0) # Clouds drift, which would blur the result.
			for ahead: float in [0.0, 10.0]:
				var z := spawn.z - ahead
				main.get_node("Player").call("place_at", Vector3(spawn.x, float(land.call("height_at", spawn.x, z)) + 0.1, z))
				await create_timer(0.5).timeout
				var row: Array[int] = []
				for turn in TURNS:
					(main.get_node("FollowCamera") as Node3D).rotation_degrees = Vector3(-7.0, turn * 360.0 / TURNS, 0.0)
					for frame in 4:
						await process_frame
					await RenderingServer.frame_post_draw
					row.append(_feet(root.get_texture().get_image(), main.get_node("Player")))
				var ordered := row.duplicate()
				ordered.sort()
				var low: int = ordered[2]
				var high: int = ordered[-3]
				worst = maxf(worst, (high + 10.0) / (low + 10.0)) # The 10 keeps tiny changes in the dark from counting.
				print("%s, mood %d, %d m ahead: %d to %d  %s" % [title, mood, ahead, low, high, row])
	var steady := worst < STEADY
	print("%s  biggest change while turning: %.2f times" % ["PASS" if steady else "FAIL", worst])
	main.queue_free()
	await process_frame
	quit(0 if steady else 1)


## Brightness, 0 to 255, of a patch of ground around the feet.
func _feet(picture: Image, player: Node3D) -> int:
	var middle := root.get_camera_3d().unproject_position(player.global_position) * (picture.get_width() / root.get_visible_rect().size.x)
	var size := picture.get_height() / 10
	var patch := picture.get_region(Rect2i(Vector2i(middle) - Vector2i(size, size) / 2, Vector2i(size, size)))
	patch.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	return roundi(patch.get_pixel(0, 0).get_luminance() * 255.0)
