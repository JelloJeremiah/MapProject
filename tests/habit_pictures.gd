extends SceneTree
## Every small habit of a character from the front, at two moments each, then three jumps, on one sheet. For hands that miss or sink in.
## Usage: <godot> --path . -s res://tests/habit_pictures.gd -- "Zeke Test"      Look at test_output/small/habits_<name>.jpg (about 50 seconds).

const SIZE := 330
const ACROSS := 8


func _initialize() -> void:
	_run()


func _run() -> void:
	var who := OS.get_cmdline_user_args()[0]
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(700, 700)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	main.call("change_character", who)
	(main.get_node("Hud") as CanvasLayer).hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.get_node("Atmosphere").call("set_quality", 1)
	main.set_physics_process(false)
	var player := main.get_node("Player") as Player
	var model := player.find_children("*", "CharacterModel", true, false)[0] as CharacterModel
	var habits := model.find_children("*", "Habits", true, false)[0] as Habits
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 32.0
	camera.make_current()
	await create_timer(1.0).timeout
	var shots: Array[Image] = []
	for habit in habits.moves.get_animation_list():
		var length := habits.moves.get_animation(habit).length
		habits.stop()
		habits.play(habit)
		for share: float in [0.35, 0.3]: # The second counts on from the first.
			await create_timer(length * share).timeout
			shots.append(await _shot(camera, model, Vector3(0.7, 1.25, 3.3), 1.05))
	habits.stop()
	for jump in 3:
		await create_timer(1.2).timeout
		player.request_jump()
		for moment in 2:
			await create_timer(0.22).timeout
			shots.append(await _shot(camera, model, Vector3(3.4, 1.4, 0.9), 1.1))
	var sheet := Image.create(SIZE * ACROSS, SIZE * ceili(shots.size() / float(ACROSS)), false, Image.FORMAT_RGB8)
	for index in shots.size():
		sheet.blit_rect(shots[index], Rect2i(0, 0, SIZE, SIZE), Vector2i(index % ACROSS, index / ACROSS) * SIZE)
	sheet.save_jpg("res://test_output/small/habits_%s.jpg" % who.to_snake_case(), 0.9)
	quit()


func _shot(camera: Camera3D, model: Node3D, from: Vector3, height: float) -> Image:
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	camera.global_position = skeleton.global_transform * from
	camera.look_at(skeleton.global_transform * Vector3(0.0, height, 0.0))
	for frame in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return picture
