extends SceneTree
## Opens the game briefly and saves pictures to test_output/. Add `-- 2 6 8` for only some.

const PictureSaver := preload("res://tests/picture_saver.gd")

## Picture name: place on the map, camera tilt and turn in degrees, mood number.
const VIEWS: Dictionary[String, Array] = {
	"1_start": [Vector2(0, 40), Vector2(-4, 0), 0],
	"2_ruins": [Vector2(12, 24), Vector2(-6, -30), 0],
	"3_overlook": [Vector2(4, -50), Vector2(-9, -8), 0],
	"4_stream": [Vector2(-12, 8), Vector2(-12, 150), 0],
	"5_morning": [Vector2(4, -30), Vector2(-5, -8), 1],
	"6_night": [Vector2(12, 26), Vector2(-5, -28), 2],
	"7_dread": [Vector2(6, -34), Vector2(-4, -8), 3],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://test_output")
	await process_frame # The scene tree is not ready before this.
	var began := Time.get_ticks_msec()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	print("Loading took %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	var camera: Node3D = main.get_node("FollowCamera")
	var player: Node3D = main.get_node("Player")
	var atmosphere: Node3D = main.get_node("Atmosphere")
	var land: RefCounted = main.get_node("Map").get("terrain")
	main.get_node("Hud").hide()
	atmosphere.call("set_quality", 2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await create_timer(1.0).timeout
	var wanted := OS.get_cmdline_user_args()
	for view: String in VIEWS:
		if not wanted.is_empty() and not wanted.has(view.get_slice("_", 0)):
			continue
		var place: Vector2 = VIEWS[view][0]
		var turn: Vector2 = VIEWS[view][1]
		player.call("place_at", Vector3(place.x, float(land.call("height_at", place.x, place.y)) + 0.1, place.y))
		(player.get_node("Model") as Node3D).rotation.y = deg_to_rad(turn.y)
		camera.rotation_degrees = Vector3(turn.x, turn.y, 0.0)
		atmosphere.call("set_mood", VIEWS[view][2], true)
		await create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		PictureSaver.save(root.get_texture().get_image(), view)
	# The Tab menu, over the golden hour.
	atmosphere.call("set_mood", 0, true)
	(main.get_node("Hud") as CanvasLayer).show()
	(main.get_node("Hud/LookPanel") as Control).show()
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	PictureSaver.save(root.get_texture().get_image(), "8_menu")
	main.queue_free()
	await process_frame
	quit()
