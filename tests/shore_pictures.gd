extends SceneTree
## Saves one sheet of the water's edge to test_output/small/shore.jpg: close and low at golden hour, the same place
## by day, stones, night, snow, and the moor's pool.
## Usage: <godot> --path . --quit-after 3000 -s res://tests/shore_pictures.gd

const Places := preload("res://tests/places.gd")
const TILE := Vector2i(900, 506)

var _sheet := Image.create_empty(TILE.x * 2, TILE.y * 3, false, Image.FORMAT_RGB8)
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
	var camera := Camera3D.new()
	camera.fov = 55.0
	main.add_child(camera)
	camera.current = true
	_look(main, camera, 6.0, 1.6, 1.3)
	await _shoot(1.0)
	atmosphere.call("set_mood", 1, true)
	await _shoot(2.0)
	_look(main, camera, -14.0, 4.0, 1.4)
	await _shoot(1.0)
	atmosphere.call("set_mood", 2, true)
	await _shoot(1.0)
	atmosphere.call("set_mood", 1, true)
	atmosphere.call("set_weather", 4, true)
	_look(main, camera, 6.0, 1.6, 1.3)
	await _shoot(1.0)
	atmosphere.call("set_weather", 0, true)
	await main.call("change_map", "Open Land")
	camera.current = true
	_look(main, camera, 9.0, 2.0, 1.4)
	await _shoot(1.0)
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	_sheet.save_jpg("res://test_output/small/shore.jpg", 0.9)
	main.queue_free()
	await process_frame
	quit()


## From over the water, looking down at the east bank.
func _look(main: Node, camera: Camera3D, z: float, back: float, up: float) -> void:
	var river: RiverCourse = (main.get_node("Map").get("terrain") as MapLand).river
	var aim := z - back
	camera.look_at_from_position(Vector3(river.center(z) - 0.2, river.level(z) + up, z), Vector3(river.center(aim) + 2.4, river.level(aim), aim))


func _shoot(delay: float) -> void:
	await create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), Vector2i(_shots % 2, _shots / 2) * TILE)
	_shots += 1
