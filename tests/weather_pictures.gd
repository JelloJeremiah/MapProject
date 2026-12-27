extends SceneTree
## Saves pictures of the weather and living air to test_output/.
## Add `-- w3 w5` to take only the pictures whose names start that way.

const PictureSaver := preload("res://tests/picture_saver.gd")

## Place, camera tilt and turn, mood, weather, strike lightning.
const VIEWS: Dictionary[String, Array] = {
	"w1_god_rays": [Vector2(20, -31), Vector2(3, 4), 0, 0, false],
	"w2_fog": [Vector2(0, 40), Vector2(-4, 0), 1, 1, false],
	"w3_rain": [Vector2(12, 24), Vector2(-8, -30), 0, 2, false],
	"w4_storm": [Vector2(4, -50), Vector2(-1, -8), 3, 3, true],
	"w5_snow": [Vector2(12, 24), Vector2(-6, -30), 1, 4, false],
	"w6_fireflies": [Vector2(10, 27), Vector2(-7, -28), 2, 0, false],
	"w7_birds": [Vector2(4, -50), Vector2(2, -8), 1, 0, false],
	"w8_snow_night": [Vector2(4, -50), Vector2(-6, -8), 2, 4, false],
	"w9_wet_stream": [Vector2(-12, 8), Vector2(-20, 60), 1, 2, false],
	"wa_trees": [Vector2(-14, 24), Vector2(2, -12), 0, 0, false],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://test_output")
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var camera: Node3D = main.get_node("FollowCamera")
	var player: Node3D = main.get_node("Player")
	var atmosphere: Node3D = main.get_node("Atmosphere")
	var land: RefCounted = main.get_node("Map").get("terrain")
	main.get_node("Hud").hide()
	atmosphere.call("set_quality", 2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var wanted := OS.get_cmdline_user_args()
	for view: String in VIEWS:
		if not wanted.is_empty() and not Array(wanted).any(func(start: String) -> bool: return view.begins_with(start)):
			continue
		var place: Vector2 = VIEWS[view][0]
		var turn: Vector2 = VIEWS[view][1]
		player.call("place_at", Vector3(place.x, float(land.call("height_at", place.x, place.y)) + 0.1, place.y))
		(player.get_node("Model") as Node3D).rotation.y = deg_to_rad(turn.y)
		camera.rotation_degrees = Vector3(turn.x, turn.y, 0.0)
		atmosphere.call("set_mood", VIEWS[view][2], true)
		atmosphere.call("set_weather", VIEWS[view][3], true)
		await create_timer(1.6).timeout
		if VIEWS[view][4]:
			atmosphere.call("strike")
			for frame in 2:
				await process_frame
		await RenderingServer.frame_post_draw
		PictureSaver.save(root.get_texture().get_image(), view)
	main.queue_free()
	await process_frame
	quit()
