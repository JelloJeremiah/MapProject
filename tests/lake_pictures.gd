extends SceneTree
## Pictures of a map from chosen places, on one sheet (test_output/small/lake.jpg), about 20 seconds.
## Usage: <godot> --path . -s res://tests/lake_pictures.gd -- tarnholm 1 0,3,60,0,2,0 -20,4,-60,0,1,30
##        a mood from 0 to 3, then views as the eye's x, y, z and the place it looks at.
##        `sail`, `row` or `swim` among them puts the player on or in the water and looks at that instead.

const Places := preload("res://tests/places.gd")
const TILE := Vector2i(800, 450)

var _main: Node
var _shots: Array[Image] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	await process_frame
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var first := _main.get_node("Map")
	var place := first.get_index()
	_main.remove_child(first) # The game would build the valley first, which takes a while.
	first.free()
	var map := (load(Places.ROOMS.get(given[0].capitalize(), "res://maps/%s/%s.tscn" % [given[0], given[0]])) as PackedScene).instantiate()
	map.name = "Map"
	_main.add_child(map)
	_main.move_child(map, place)
	root.add_child(_main)
	await create_timer(0.3).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = _main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", 0, true)
	atmosphere.call("set_mood", int(given[1]), true)
	var camera := Camera3D.new()
	_main.add_child(camera)
	camera.fov = 62.0
	camera.far = 12000.0
	for view in given.slice(2):
		if view in ["sail", "row", "swim"]:
			await _on_water(view, camera)
			continue
		var at := view.split_floats(",")
		camera.look_at_from_position(Vector3(at[0], at[1], at[2]), Vector3(at[3], at[4], at[5]))
		camera.make_current()
		await _shoot()
	var sheet := Image.create_empty(TILE.x * 2, TILE.y * ceili(_shots.size() / 2.0), false, Image.FORMAT_RGB8)
	for index in _shots.size():
		sheet.blit_rect(_shots[index], Rect2i(Vector2i.ZERO, TILE), Vector2i(index % 2 * TILE.x, index / 2 * TILE.y))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/lake.jpg", 0.88)
	print("Saved test_output/small/lake.jpg")
	_main.queue_free()
	await process_frame
	quit()


func _shoot(wait: float = 0.7) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_shots.append(shot)


func _on_water(how: String, camera: Camera3D) -> void:
	var player := _main.get_node("Player") as Player
	_main.set_physics_process(false)
	if how == "swim":
		var spot := player.land.lake.level
		player.place_at(Vector3(-20.0, spot - 1.4, -45.0))
		player.move_direction = Vector3(0.3, 0.0, -1.0).normalized()
	else:
		for one in _main.get_tree().get_nodes_in_group(&"interactable"):
			if one is Boat and (one as Boat).rig == (Boat.Rig.SAIL if how == "sail" else Boat.Rig.OARS):
				player.place_at((one as Boat).global_position + Vector3.UP)
				(one as Boat).interact(player)
				break
		player.drive_input = Vector2(0.0, 1.0)
	await create_timer(5.0).timeout
	for side: Vector3 in [Vector3(3.6, 1.7, -3.2), Vector3(-1.5, 2.4, 6.0)]:
		var middle := player.global_position + Vector3.UP * (1.3 if how == "swim" else 0.7)
		var turn := player.model().global_basis if how == "swim" else player.vehicle.global_basis
		camera.look_at_from_position(middle + turn.orthonormalized() * side * (0.8 if how != "sail" else 1.7), middle + Vector3.UP * (0.0 if how != "sail" else 1.0))
		camera.make_current()
		await _shoot(0.05)
	if player.vehicle != null:
		player.vehicle.release_rider()
	player.drive_input = Vector2.ZERO
	player.move_direction = Vector3.ZERO
	_main.set_physics_process(true)
