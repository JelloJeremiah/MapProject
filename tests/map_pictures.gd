extends SceneTree
## Pictures of any map on one sheet, to see at a glance whether it looks right:
## from above, from the start in four directions, and beside up to three of its lights.
## Saves test_output/small/map_<name>.jpg.
## Usage: <godot> --path . --quit-after 9000 -s res://tests/map_pictures.gd -- valley
##        add a mood number 0 to 3 (golden hour, morning, night, dread): -- valley 2
##        add places to look from as x,z,turn: -- valley 1 at 12,-4,90 -20,3,180

const Places := preload("res://tests/places.gd")
const TILE := Vector2i(640, 360)


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	var title: String = given[0]
	var mood := int(given[1]) if given.size() > 1 else 1
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	Places.open(main)
	root.add_child(main)
	await create_timer(0.3).timeout
	await main.call("change_map", title.capitalize())
	var map: Node3D = main.get_node("Map")
	if not map.scene_file_path.ends_with("/%s.tscn" % title):
		print("There is no map called ", title)
		quit(1)
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", 0, true)
	atmosphere.call("set_mood", mood, true)
	var land: RefCounted = map.get("terrain")
	var spawn: Vector3 = map.get_node("SpawnPoint").global_position
	var shots: Array[Image] = [await _from_above(main, map, land)]
	if given.size() > 3 and given[2] == "at":
		for place in given.slice(3):
			var parts := place.split_floats(",")
			shots.append(await _look(main, land, Vector2(parts[0], parts[1]), parts[2]))
	else:
		for turn in 4:
			shots.append(await _look(main, land, Vector2(spawn.x, spawn.z), turn * 90.0))
		var lit: Array = map.get_node("Lights").get_children()
		for index in mini(lit.size(), 3):
			var one: Node3D = lit[index * (lit.size() - 1) / maxi(mini(lit.size(), 3) - 1, 1)]
			var beside := Vector2(one.position.x, one.position.z).move_toward(Vector2.ZERO, 3.0)
			var way := Vector2(one.position.x, one.position.z) - beside
			shots.append(await _look(main, land, beside, rad_to_deg(atan2(-way.x, -way.y)) + 24.0))
	var rows := ceili(shots.size() / 2.0)
	var sheet := Image.create_empty(TILE.x * 2, TILE.y * rows, false, Image.FORMAT_RGB8)
	for index in shots.size():
		shots[index].convert(Image.FORMAT_RGB8)
		shots[index].resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shots[index], Rect2i(Vector2i.ZERO, TILE), Vector2i(index % 2 * TILE.x, index / 2 * TILE.y))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/map_%s.jpg" % title, 0.85)
	print("Saved test_output/small/map_%s.jpg" % title)
	main.queue_free()
	await process_frame
	quit()


## North is up. A cave's ceiling is lifted off for this one.
func _from_above(main: Node, map: Node3D, land: RefCounted) -> Image:
	var ceiling: Node3D = map.get_node_or_null("Ceiling")
	if ceiling != null:
		ceiling.hide()
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = float(land.get("size_z")) * 1.05
	camera.far = 400.0
	camera.position = Vector3(0.0, 150.0, 0.0)
	camera.rotation_degrees.x = -90.0
	camera.current = true
	# Mist and night would hide the plan, so light it plainly.
	main.get_node("Atmosphere").call("set_quality", 0)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	lamp.light_energy = 1.6
	lamp.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	main.add_child(lamp)
	var picture := await _shoot()
	lamp.queue_free()
	main.get_node("Atmosphere").call("set_quality", 2)
	camera.queue_free()
	(main.get_node("FollowCamera/Camera") as Camera3D).current = true
	if ceiling != null:
		ceiling.show()
	return picture


func _look(main: Node, land: RefCounted, place: Vector2, turn: float) -> Image:
	main.get_node("Player").call("place_at", Vector3(place.x, float(land.call("height_at", place.x, place.y)) + 0.1, place.y))
	(main.get_node("Player/Model") as Node3D).rotation.y = deg_to_rad(turn)
	(main.get_node("FollowCamera") as Node3D).rotation_degrees = Vector3(-7.0, turn, 0.0)
	return await _shoot()


func _shoot() -> Image:
	await create_timer(1.1).timeout
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
