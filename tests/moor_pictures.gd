extends SceneTree
## Switches to the plain test map the way the Tab menu does, and saves pictures of it.
## Usage: <godot> --path . --quit-after 6000 -s res://tests/moor_pictures.gd

const PictureSaver := preload("res://tests/picture_saver.gd")

## Picture name: place on the map, camera tilt and turn in degrees.
const VIEWS: Dictionary[String, Array] = {
	"m1_start": [Vector2(6, 22), Vector2(-8, 0)],
	"m2_spring": [Vector2(-3, 14), Vector2(-18, 145)],
	"m3_ridge": [Vector2(8, 4), Vector2(-3, -80)],
	"m4_edge": [Vector2(-14, -28), Vector2(-14, 60)],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var began := Time.get_ticks_msec()
	await main.call("change_map", "Test moor")
	print("Changing map took %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", 0, true)
	atmosphere.call("set_mood", 1, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var land: RefCounted = main.get_node("Map").get("terrain")
	var player: Node3D = main.get_node("Player")
	for view: String in VIEWS:
		var place: Vector2 = VIEWS[view][0]
		var turn: Vector2 = VIEWS[view][1]
		(main.get_node("Hud") as CanvasLayer).visible = view == "m1_start"
		(main.get_node("Hud/LookPanel") as Control).visible = view == "m1_start"
		player.call("place_at", Vector3(place.x, float(land.call("height_at", place.x, place.y)) + 0.1, place.y))
		(main.get_node("FollowCamera") as Node3D).rotation_degrees = Vector3(turn.x, turn.y, 0.0)
		await create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		PictureSaver.save(root.get_texture().get_image(), view)
	main.queue_free()
	await process_frame
	quit()
