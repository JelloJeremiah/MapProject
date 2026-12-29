extends SceneTree
## Buildings on one sheet: outside, each kind of room, a stairwell, a terrace, and rain at a window.
## Saves test_output/small/buildings.jpg.
## Usage: <godot> --path . --quit-after 6000 -s res://tests/building_pictures.gd
##        add a map's name for its own views (see TOWNS): -- undercity
##        and numbers for only some of them: -- undercity 1 4

const TILE := Vector2i(640, 360)
const STORM: int = 3
const SNOW: int = 4 # Places in Atmosphere.WEATHERS.
## Each view: building ("" for the map itself), where the camera is, what it looks at, and the weather.
## Inside a building, places are its own: x to the right, height, and z toward the front.
const VIEWS: Array[Array] = [
	["", Vector3(2.0, 3.0, 17.0), Vector3(0.0, 4.5, -8.0), 0],
	["", Vector3(6.0, 4.0, 2.0), Vector3(20.0, 4.5, -14.0), 0],
	["", Vector3(-10.0, 2.6, 8.0), Vector3(-19.0, 1.8, 2.0), 0],
	["", Vector3(8.0, 3.0, 3.0), Vector3(18.0, 2.0, 7.0), 0],
	["Inn", Vector3(5.2, 1.9, 3.9), Vector3(-4.5, 1.0, -3.0), 0],
	["Inn", Vector3(-6.0, 5.0, -1.6), Vector3(2.0, 4.6, -3.4), 0],
	["Inn", Vector3(-2.6, 4.9, 3.8), Vector3(-6.0, 3.7, 0.0), 0],
	["Inn", Vector3(-5.6, 11.0, 1.2), Vector3(4.0, 10.2, -0.6), 0],
	["Tower", Vector3(-3.0, 1.8, 3.0), Vector3(2.0, 2.0, -3.0), 0],
	["Tower", Vector3(-2.8, 11.5, 2.4), Vector3(4.0, 9.6, -3.0), 0],
	["Inn", Vector3(-1.0, 1.7, 0.6), Vector3(-3.9, 1.5, 6.0), STORM],
	["Inn", Vector3(2.0, 1.8, 2.0), Vector3(-6.0, 1.0, -3.0), SNOW],
]

## The same for other maps.
const TOWNS: Dictionary[String, Array] = {
	"Undercity": [
		["", Vector3(0.5, 2.2, 38.0), Vector3(8.5, 3.4, 31.5), 0],
		["", Vector3(1.5, 2.2, -21.0), Vector3(-10.0, 5.0, -31.5), 0],
		["", Vector3(4.5, 2.2, 5.0), Vector3(-7.0, 3.6, 9.4), 0],
		["NoodleBar", Vector3(-4.2, 1.9, 6.4), Vector3(-2.0, 1.2, -2.0), 0],
		["NoodleBar", Vector3(4.4, 1.9, 3.2), Vector3(-3.5, 1.1, -1.5), 0],
		["NoodleBar", Vector3(0.2, 5.1, 3.2), Vector3(-3.2, 4.2, -3.0), 0],
		["NoodleBar", Vector3(4.4, 8.4, -3.4), Vector3(-2.0, 7.0, 3.0), 0],
		["Stacks", Vector3(4.6, 1.9, 3.8), Vector3(-3.0, 1.2, -2.0), 0],
		["Stacks", Vector3(-1.2, 5.0, -1.0), Vector3(-4.6, 4.0, 3.0), 0],
		["Stacks", Vector3(3.2, 8.2, 3.8), Vector3(-4.5, 7.0, -1.5), 0],
		["Stacks", Vector3(4.9, 11.4, -3.8), Vector3(-3.5, 10.2, 1.5), 0],
		["Pawnshop", Vector3(2.9, 1.9, 3.7), Vector3(-2.2, 1.2, -2.0), 0],
		["Pawnshop", Vector3(2.6, 5.1, 3.8), Vector3(-2.8, 4.0, -1.8), 0],
		["Pawnshop", Vector3(-0.4, 8.0, -3.6), Vector3(0.4, 7.2, 4.0), 0],
	],
	"Granvale": [ # A fifth number changes the mood from there on.
		["", Vector3(0.6, 1.9, 58.0), Vector3(0.0, 4.6, 6.0), 0],
		["", Vector3(3.0, 2.0, 30.0), Vector3(-1.0, 3.4, 6.0), 0],
		["", Vector3(5.0, 2.2, 13.0), Vector3(-20.0, 2.6, 12.0), 0],
		["", Vector3(3.0, 2.2, 12.0), Vector3(-17.0, 3.4, -12.0), 0],
		["", Vector3(-3.0, 2.2, 14.0), Vector3(19.0, 3.4, 5.0), 0],
		["Garage", Vector3(6.8, 1.9, 4.8), Vector3(-3.5, 1.3, -2.0), 0],
		["Workshop", Vector3(-1.4, 1.9, 4.4), Vector3(4.0, 1.0, 0.6), 0],
		["Workshop", Vector3(5.6, 5.7, 3.8), Vector3(-3.6, 4.4, -0.5), 0],
		["Bar", Vector3(-4.9, 2.0, 3.4), Vector3(3.6, 1.2, -1.6), 0],
		["Bar", Vector3(4.9, 5.4, -3.6), Vector3(-1.5, 4.2, 3.0), 0],
		["Store", Vector3(-2.6, 1.9, 2.4), Vector3(1.6, 1.1, -1.8), 0],
		["Arms", Vector3(3.2, 1.9, 1.9), Vector3(-1.6, 1.3, -1.6), 0],
		["", Vector3(1.0, 2.2, -20.0), Vector3(0.0, 8.0, -46.0), 0],
		["", Vector3(1.5, 4.6, -92.0), Vector3(0.0, 60.0, -830.0), 0],
		["", Vector3(1.5, 4.6, -92.0), Vector3(0.0, 60.0, -830.0), 0, 2],
		["", Vector3(3.0, 2.0, 30.0), Vector3(-1.0, 3.4, 6.0), 0, 2],
	],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	var town := given[0].capitalize() if given.size() > 0 else "Crossroads"
	var views := TOWNS.get(town, VIEWS) as Array
	if given.size() > 1:
		views = Array(given.slice(1)).map(func(number: String) -> Array: return views[int(number) - 1])
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	await main.call("change_map", town)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_mood", 1, true)
	var buildings: Node3D = main.get_node("Map/Buildings")
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.fov = 75.0
	camera.current = true
	var sheet := Image.create_empty(TILE.x * 2, TILE.y * ceili(views.size() / 2.0), false, Image.FORMAT_RGB8)
	for index in views.size():
		if views[index].size() > 4:
			atmosphere.call("set_mood", views[index][4], true)
		var view: Array = views[index]
		atmosphere.call("set_weather", view[3], true)
		var frame := Transform3D() if view[0] == "" else (buildings.get_node(view[0] as String) as Node3D).global_transform
		camera.look_at_from_position(frame * (view[1] as Vector3), frame * (view[2] as Vector3))
		main.get_node("Player").call("place_at", Vector3(0.0, 1.0, 24.0) if town == "Crossroads" else Vector3(0.0, 1.0, 20.0))
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), Vector2i(index % 2 * TILE.x, index / 2 * TILE.y))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/buildings.jpg", 0.85)
	print("Saved test_output/small/buildings.jpg")
	main.queue_free()
	await process_frame
	quit()

