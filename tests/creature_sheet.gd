extends SceneTree
## One sheet of close-ups of a people-shaped monster in the game: beside characters, from all sides, walking, running, arriving and attacking.
## Usage: -s res://tests/creature_sheet.gd -- sandveil. Look at test_output/small/creature_<name>.jpg. Needs a window, about 25 seconds.
## Add numbers for only some of the pictures, counted from 0: sandveil 1 2 is the face, in 8 seconds.

const SIZE := 560
const BESIDE: Array[String] = ["yuna", "beatrice", "jericho"]

var _model: Node3D
var _pace: float = 0.0
var _heading: Vector3 = Vector3.FORWARD


func _initialize() -> void:
	_run()


func _run() -> void:
	var who := OS.get_cmdline_user_args()[0]
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(900, 900)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	(main.get_node("Hud") as CanvasLayer).hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var air := main.get_node("Atmosphere")
	air.call("set_quality", 2)
	air.call("set_weather", 0, true)
	air.call("set_mood", 1, true)
	var player := main.get_node("Player") as Node3D
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 35.0
	cam.make_current()
	await create_timer(1.5).timeout
	var start := player.global_position
	(player.get_node("Model") as Node3D).hide()
	_model = (load("res://creatures/%s/%s.tscn" % [who, who]) as PackedScene).instantiate() as Node3D
	root.add_child(_model)
	_model.global_position = _on_ground(start, player)
	var others: Array[Node3D] = []
	for i in BESIDE.size():
		var other := (load("res://characters/%s/%s.tscn" % [BESIDE[i], BESIDE[i]]) as PackedScene).instantiate() as Node3D
		root.add_child(other)
		other.global_position = _on_ground(start + Vector3([-1.0, 1.0, 2.0][i], 0.0, 0.1), player)
		others.append(other)
	var skeleton := _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var sheet := Image.create(SIZE * 4, SIZE * 4, false, Image.FORMAT_RGB8)
	# Bone to look at, from where (front is -Z), how far, speed, a move to show, and seconds until the picture.
	var shots: Array[Array] = [
		["spine_03", Vector3(0.1, 0.05, -1), 5.2, 0.0, &"", 1.2], ["Head", Vector3(0, 0.05, -1), 1.0, 0.0, &"", 0.4], ["Head", Vector3(-0.9, 0.1, -0.7), 1.3, 0.0, &"", 0.3], ["spine_02", Vector3(0, 0.05, -1), 3.4, 0.0, &"", 0.3],
		["spine_02", Vector3(0.1, 0.1, 1), 3.4, 0.0, &"", 0.3], ["spine_02", Vector3(0.05, -0.15, -1), 3.4, 1.05, &"", 2.3], ["spine_02", Vector3(1, 0.1, -0.1), 3.4, 1.05, &"", 0.35], ["spine_02", Vector3(-0.5, 0.1, 1), 3.4, 1.05, &"", 0.5],
		["spine_02", Vector3(0.6, 0.1, -1), 3.4, 3.9, &"", 1.5], ["spine_02", Vector3(1, 0.1, 0.1), 3.4, 3.9, &"", 0.3], ["spine_02", Vector3(-0.4, 0.2, 1), 3.4, 3.9, &"", 0.3], ["spine_02", Vector3(0.6, 0.1, -1), 3.6, 0.0, &"entrance", 0.75],
		["spine_02", Vector3(0.6, 0.1, -1), 3.6, 0.0, &"", 0.7], ["spine_02", Vector3(0.6, 0.1, -1), 3.6, 0.0, &"", 0.6], ["spine_02", Vector3(0.7, 0.1, -1), 3.6, 0.0, &"attack", 1.0], ["spine_02", Vector3(0.7, 0.1, -1), 3.6, 0.0, &"", 0.12]]
	var wanted := OS.get_cmdline_user_args().slice(1)
	for shot in shots.size():
		var now := shots[shot]
		if not wanted.is_empty() and not str(shot) in wanted:
			continue
		if shot == 5:
			for other in others:
				other.hide()
		_pace = now[3]
		if now[4] == &"entrance":
			await create_timer(0.8).timeout
			_model.call("enter")
		elif now[4] == &"attack":
			await create_timer(1.6).timeout
			_model.call("strike")
		var until := Time.get_ticks_msec() + int(now[5] * 1000.0)
		while Time.get_ticks_msec() < until:
			await physics_frame
			var delta := 1.0 / Engine.physics_ticks_per_second
			_model.global_position = _on_ground(_model.global_position + _heading * _pace * delta, player)
			_model.call("animate", _pace, true, delta)
			for other in others:
				other.call("animate", 0.0, true, delta)
			await process_frame
			var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(now[0])).origin
			if shot == 0:
				at += Vector3(0.5, -0.4, 0)
			cam.global_position = at + (now[1] as Vector3).normalized() * float(now[2])
			cam.look_at(at)
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(0, 0, SIZE, SIZE), Vector2i(shot % 4, shot / 4) * SIZE)
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/creature_%s.jpg" % who, 0.9)
	quit()


func _on_ground(place: Vector3, player: Node3D) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 1.5, place + Vector3.DOWN * 4.0, 1)
	ray.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := root.world_3d.direct_space_state.intersect_ray(ray)
	return hit["position"] if not hit.is_empty() else place
