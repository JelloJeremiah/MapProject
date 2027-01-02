extends SceneTree
## Saves one sheet to test_output/small/windows.jpg: eight windows in different states, by day, at night,
## in rain and in snow, then a true window of Tarnholm's inn from outside and inside, and two homes in Granvale.
## Usage: <godot> --path . --quit-after 6000 -s res://tests/window_pictures.gd

# Room, dust, broken, boarded, frost, moss.
const Places := preload("res://tests/places.gd")
const STATES: Array[Array] = [
	[0, 0.0, 0.0, 0.0, 0.0, 0.0], [1, 0.3, 0.0, 0.0, 0.0, 0.0], [2, 0.9, 0.0, 0.0, 0.0, 0.0], [0, 0.4, 1.0, 0.0, 0.0, 0.0],
	[3, 0.8, 1.0, 1.0, 0.0, 0.4], [0, 0.1, 0.0, 0.0, 0.8, 0.0], [3, 0.5, 0.0, 0.0, 0.0, 1.0], [1, 0.1, 0.0, 0.0, 0.0, 0.0]]
const TILE := Vector2i(900, 506)

var _sheet := Image.create_empty(TILE.x * 2, TILE.y * 4, false, Image.FORMAT_RGB8)
var _shots: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Places.open(main)
	await create_timer(0.3).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	await main.call("change_map", "Open Land")
	var map: Node3D = main.get_node("Map")
	var middle: Vector3 = map.get_node("SpawnPoint").global_position + Vector3.UP * 3.0
	PaintKit.add_mesh(map, BoxMesh.new(), PaintKit.paint(Color("a09890"), PaintKit.Surface.STONE),
			Transform3D(Basis().scaled(Vector3(8.4, 4.4, 0.4)), middle - Vector3.BACK * 0.24))
	var rack: Node3D = (load("res://scripts/map_kit/map_windows.gd") as GDScript).new()
	rack.call("build", map)
	map.set("lit_windows", 1.0)
	for index in STATES.size():
		var state := STATES[index]
		for setting in 5:
			map.set(["window_dust", "broken_windows", "boarded_windows", "window_frost", "window_moss"][setting], state[setting + 1])
		var at := middle + Vector3(index % 4 * 2.0 - 3.0, 1.05 - index / 4 * 2.05, 0.0)
		rack.call("add_window", Transform3D(Basis(), at), Vector2(1.3, 1.4), state[0])
	rack.call("finish")
	map.add_child(rack)
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	camera.look_at_from_position(middle + Vector3(1.6, 0.3, 5.6), middle)
	for look: Vector2i in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 2), Vector2i(1, 4)]: # Mood, weather.
		atmosphere.call("set_weather", look.y, true)
		atmosphere.call("set_mood", look.x, true)
		await _shoot()
	atmosphere.call("set_weather", 0, true)
	await main.call("change_map", "Tarnholm")
	camera.current = true
	var inn := (main.get_node("Map/Buildings/The Silver Pike") as Node3D).global_transform
	camera.look_at_from_position(inn * Vector3(-5.8, 1.9, 7.6), inn * Vector3(-4.4, 1.6, 3.2))
	await _shoot()
	camera.look_at_from_position(inn * Vector3(-3.2, 1.9, 0.6), inn * Vector3(-4.5, 1.7, 5.0))
	await _shoot()
	await main.call("change_map", "Granvale")
	camera.current = true
	var rooms: Array = main.get_node("Map/Windows").get("_rooms")
	for index: int in [0, 6]:
		var place: Transform3D = rooms[index][0]
		camera.look_at_from_position(place.origin + place.basis.z * 2.2 + place.basis.x.normalized() * 0.9, place.origin)
		await _shoot()
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	_sheet.save_jpg("res://test_output/small/windows.jpg", 0.9)
	main.queue_free()
	await process_frame
	quit()


func _shoot() -> void:
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), Vector2i(_shots % 2, _shots / 2) * TILE)
	_shots += 1
