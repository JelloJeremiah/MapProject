extends SceneTree
## Somebody at work on a map, on one sheet: every station and habit asked for, then their expressions up close.
## Usage: <godot> --path . -s res://tests/helper_pictures.gd -- undercity Beatrice engine:engine_pull:3 bench:bench_turn:3
##        (station, habit, seconds into it). Look at test_output/small/helper_<name>.jpg.

const SIZE := 560


func _initialize() -> void:
	_run()


func _run() -> void:
	var asked := OS.get_cmdline_user_args()
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(900, 900)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	await main.call("change_map", asked[0].capitalize())
	(main.get_node("Hud") as CanvasLayer).hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.get_node("Atmosphere").call("set_quality", 2)
	var helper := main.get_node("Map").find_child(asked[1], true, false) as Helper
	var model := helper._model as InkCharacter
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := main.get_node("Player") as Node3D
	player.hide()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 40.0
	camera.make_current()
	var shots: Array[Image] = []
	for wish in asked.slice(2):
		var parts := wish.split(":")
		var station := helper._names.find(StringName(parts[0]))
		if station >= 0:
			helper._path.clear()
			helper._at = station
			helper.global_transform = helper._places[station]
			helper._settle()
		player.global_position = helper.global_position + helper.global_basis * Vector3(-1.6, 0.1, 1.2)
		await create_timer(0.5).timeout
		model.habits_now().play(StringName(parts[1]))
		await create_timer(float(parts[2])).timeout
		for side: Vector3 in [Vector3(-1.5, 1.5, 0.5), Vector3(1.7, 1.75, -0.5)]:
			camera.global_position = helper.global_position + helper.global_basis * side
			camera.look_at(helper.global_position + helper.global_basis * Vector3(0.0, 1.1, -0.25))
			shots.append(await _shot())
	model.habits_now().stop()
	helper.set_physics_process(false)
	await create_timer(0.6).timeout
	for look: String in ["", "smile", "joy", "wink", "talk", "surprise", "focus", "grit"]:
		if look != "":
			model._show_look(look, 1.0, 0.1, 0.5, 0.1)
		await create_timer(0.35).timeout
		var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin + Vector3.UP * 0.07
		var ahead := (skeleton.global_basis * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).basis * skeleton.get_bone_global_rest(skeleton.find_bone("Head")).basis.inverse()) * Vector3.BACK
		camera.global_position = head + ahead * 0.62 + Vector3.UP * 0.03
		camera.look_at(head)
		shots.append(await _shot())
		await create_timer(0.5).timeout
	var across := 4
	var sheet := Image.create(SIZE * across, SIZE * ceili(shots.size() / float(across)), false, Image.FORMAT_RGB8)
	for index in shots.size():
		sheet.blit_rect(shots[index], Rect2i(0, 0, SIZE, SIZE), Vector2i(index % across, index / across) * SIZE)
	sheet.save_jpg("res://test_output/small/helper_%s.jpg" % asked[1].to_snake_case(), 0.9)
	quit()


func _shot() -> Image:
	for frame in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return picture
