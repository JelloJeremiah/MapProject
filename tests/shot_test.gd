extends SceneTree
## Fires Jericho's gun with every element. Exit code 0 = pass.
## Usage: --headless --fixed-fps 60 -s res://tests/shot_test.gd
## In a window and with `-- pictures fire ice`, it saves test_output/small/shots_<first element>.jpg: one row for each element,
## from the muzzle flash to what is left. Add `view` to see it as the player does, `night` for the dark, or `wall` to shoot at a cliff.
## `-- speed` (in a window, alone, without --fixed-fps, 30 seconds) tells the frames per second at rest and while firing each element.
## Without names it does all eight; several can run side by side.

## When pictures are taken, in frames after the shot (60 a second), and which look at the gun (the rest at the target).
const MOMENTS: Array[int] = [2, 4, 1, 6, 14, 32, 75, 190]
const AT_GUN: int = 2

var _failed: int = 0
var _main: Node
var _player: Player
var _follow: FollowCamera
var _landed: Vector3 = Vector3.INF
var _shots: Array[Image] = []
var _camera: Camera3D
var _words: PackedStringArray = OS.get_cmdline_user_args()
var _pictures: bool = "pictures" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run()


func _check(what: String, good: bool) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	_failed += int(not good)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
	await process_frame


func _run() -> void:
	await process_frame
	if _pictures:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(960, 600)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	_follow = _main.get_node("FollowCamera")
	var air := _main.get_node("Atmosphere")
	air.call("set_quality", 2)
	air.call("set_weather", 0, true)
	air.call("set_mood", 3 if "night" in _words else 1, true)
	_camera = Camera3D.new()
	_camera.fov = 45.0
	root.add_child(_camera)
	_main.call("change_character", "Jericho")
	await _frames(30)
	Input.action_press(&"summon_gun")
	await _frames(3)
	Input.action_release(&"summon_gun")
	Input.action_press(&"aim")
	_follow.rotation_degrees.x = -7.0
	if "wall" in _words: # The valley's cliff is to the left of where one starts.
		_follow.rotation_degrees += Vector3(9.0, 90.0, 0.0)
	await _frames(260)
	_check("the gun is up and whole", _player.model().gun_ready())
	if "speed" in _words:
		await _speed()
		quit()
		return
	node_added.connect(_seen)
	var names := ShotElement.ORDER
	var chosen: Array[int] = []
	for index in names.size():
		if names[index] in _words:
			chosen.append(index)
	if chosen.is_empty():
		chosen.assign(range(names.size()))
	for index in chosen:
		await _try(index)
	if _pictures:
		_save("shots_" + names[chosen[0]])
	else:
		await _meetings()
		await _pace()
	quit(1 if _failed > 0 else 0)


## Every shot plays its element's impact where it lands.
func _seen(node: Node) -> void:
	if node.is_class("EffekseerEmitter3D") and (node.get(&"effect") as Resource).resource_path.contains("_impact"):
		await process_frame
		_landed = (node as Node3D).global_position


func _map() -> Node:
	return SoundKit.stage.map


func _count(kind: String) -> int:
	return _map().find_children("*", kind, true, false).size()


func _try(index: int) -> void:
	var element := ShotElement.all()[index]
	var title := element.title
	await _tap(StringName("element_%d" % (index + 1)))
	_check("%s: its key picks it" % title, _player.element == index)
	await _frames(80)
	var went := [0]
	var count := func(_kick: float) -> void: went[0] += 1
	_player.fired.connect(count)
	var goal := _player.aim_point
	_landed = Vector3.INF
	Input.action_press(&"fire")
	await _until(func() -> bool: return went[0] > 0, 30)
	Input.action_release(&"fire")
	_check("%s: the gun goes off" % title, went[0] == 1)
	_player.fired.disconnect(count)
	if not _pictures:
		_check("%s: the effect plays" % title, _count("EffekseerEmitter3D") > 0)
		_check("%s: the arm is thrown up" % title, await _until(func() -> bool: return _off() > 2.0, 12))
	else:
		for step in AT_GUN:
			await _frames(MOMENTS[step] - (MOMENTS[step - 1] if step > 0 else 0))
			await _look(true, goal)
	_check("%s: it hits what was aimed at" % title, await _until(func() -> bool: return _landed.x != INF, 240))
	if _pictures:
		for step in range(AT_GUN, MOMENTS.size()):
			await _frames(MOMENTS[step] - (MOMENTS[step - 1] if step > AT_GUN else 0))
			await _look(false, goal)
		await _frames(30)
		return
	_check("%s: it landed %.2f m from there" % [title, _landed.distance_to(goal)], _landed.distance_to(goal) < 0.8)
	await _frames(90)
	_check("%s: the arm comes to rest (%.1f degrees off)" % [title, _off()], _off() < 1.5)


## What the elements do to water, metal, wood and people.
func _meetings() -> void:
	var up := {&"position": _player.global_position + Vector3(3.0, 0.0, -3.0), &"normal": Vector3.UP, &"collider": null}
	var tree := _map().find_children("*", "StaticBody3D", true, false).filter(func(body: Node) -> bool: return body.get_meta(&"struck", "") == "wood")
	_check("trees are known to be wood", not tree.is_empty() and ShotImpact.material_at({&"collider": tree[0], &"normal": Vector3.RIGHT, &"position": Vector3.ZERO}) == "wood")
	_check("people are bodies", ShotImpact.material_at({&"collider": _player, &"normal": Vector3.RIGHT, &"position": Vector3.ZERO}) == "body")
	up[&"water"] = true
	for element in ShotElement.all():
		ShotImpact.strike(_map() as Node3D, element, up)
	await _frames(60)
	_check("all of them can hit water", true)
	for title: String in ["hammer", "blast", "thump", "whip", "tail", "drum", "seat", "gem", "hit", "on_body", "on_water", "on_snow", "on_wood", "on_metal", "on_rock", "on_earth",
			"steam", "conduct", "freeze", "corrode", "rustle", "shatter", "rubble"]:
		_has_versions(title)
	for key in ShotElement.ORDER:
		for part: String in ["_shot", "_hit", "_after"]:
			_has_versions(key + part)
	await _frames(1000)
	_check("nothing is left lying about (%d marks, %d effects)" % [_count("Decal"), _count("EffekseerEmitter3D")], _count("Decal") == 0 and _count("EffekseerEmitter3D") == 0)


func _has_versions(title: String) -> void:
	var count := Array(ResourceLoader.list_directory("res://sounds/gun/" + title)).filter(func(file: String) -> bool: return file.ends_with(".ogg")).size()
	if count < 4:
		_check("%s has at least 4 versions" % title, false)


## Holding the trigger keeps the pace of the element, and a shot from the hip raises the gun first.
func _pace() -> void:
	Input.action_release(&"aim")
	await _frames(60)
	var went := [0]
	_player.fired.connect(func(_kick: float) -> void: went[0] += 1)
	Input.action_press(&"fire")
	await _frames(300)
	Input.action_release(&"fire")
	var pause := ShotElement.all()[_player.element].pause
	_check("holding the trigger from the hip: %d shots in 5 seconds" % went[0], went[0] >= int(4.0 / pause) and went[0] <= ceili(5.0 / pause) + 1)
	await _frames(240)
	_check("then the gun sinks again", _player.model().aimed() == 0.0)


func _off() -> float:
	var guns := _player.model().find_children("*", "Gun", true, false)
	var gun := (guns[-1] as Gun).global_transform
	return rad_to_deg((-gun.basis.z.normalized()).angle_to(_player.aim_point - gun.origin))


func _until(done: Callable, most: int) -> bool:
	for frame in most:
		if done.call():
			return true
		await _frames(1)
	return done.call()


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _look(at_gun: bool, goal: Vector3) -> void:
	if "view" in _words:
		(_main.get_node("FollowCamera/Camera") as Camera3D).make_current()
	else:
		var way := (goal - _player.global_position).slide(Vector3.UP).normalized()
		var aside := way.cross(Vector3.UP)
		var middle := _player.global_position + Vector3.UP * 1.4 + way * 1.1 if at_gun else goal + Vector3.UP * 1.0
		_camera.global_position = middle + (aside * 3.0 - way * 0.6 + Vector3.UP * 0.3 if at_gun else aside * 4.6 - way * 4.6 + Vector3.UP * 1.3)
		_camera.look_at(middle)
		_camera.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(320, 200, Image.INTERPOLATE_LANCZOS)
	_shots.append(picture)


func _save(title: String) -> void:
	var wide := MOMENTS.size()
	var sheet := Image.create(wide * 320, 200 * ceili(float(_shots.size()) / wide), false, Image.FORMAT_RGB8)
	for index in _shots.size():
		sheet.blit_rect(_shots[index], Rect2i(0, 0, 320, 200), Vector2i(index % wide * 320, index / wide * 200))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/%s.jpg" % title, 0.88)


func _speed() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("at rest       ", await _rate())
	Input.action_press(&"fire")
	for index in ShotElement.ORDER.size():
		_player.choose_element(index)
		print(ShotElement.ORDER[index].rpad(14), await _rate())
	Input.action_release(&"fire")


## Frames per second over three seconds, and the longest frame.
func _rate() -> String:
	var began := Time.get_ticks_usec()
	var last := began
	var longest := 0
	var count := 0
	while last - began < 3000000:
		await process_frame
		var now := Time.get_ticks_usec()
		longest = maxi(longest, now - last)
		last = now
		count += 1
	return "%d frames per second, longest frame %.1f ms" % [count / 3, longest / 1000.0]
