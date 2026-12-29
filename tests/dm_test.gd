extends SceneTree
## Plays the DM: opens the screen, flies, puts creatures down with real clicks, moves, hides, removes and undoes.
## Usage: <godot> --headless --path . --fixed-fps 60 --quit-after 20000 -s res://tests/dm_test.gd   (exit code 0 = pass)
## Add `-- table` or `-- maps` to run one part, so they can run side by side.
## Without --headless and with `-- pictures`, it saves test_output/small/dm.jpg instead.

const ErrorWatch := preload("res://tests/error_watch.gd")
const PictureSaver := preload("res://tests/picture_saver.gd")
const FOLDER: String = "user://creatures_test"

var _failures: int = 0
var _errors := ErrorWatch.new()
var _main: Node
var _dm: DmScreen


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	await process_frame
	var pictures := OS.get_cmdline_user_args().has("pictures")
	if pictures:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1600, 900)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(40)
	_dm = _main.get_node("DmScreen")
	var parts := OS.get_cmdline_user_args()
	if pictures:
		await _take_pictures()
	else:
		_start_clean("_".join(parts))
		if parts.is_empty() or parts.has("table"):
			await _test_table()
		if parts.is_empty() or parts.has("maps"):
			await _test_maps()
		var found := _errors.take()
		_check("no errors along the way" + ("" if found.is_empty() else ": " + "; ".join(found.slice(0, 5))), found.is_empty())
	print("RESULT: ", "all passed" if _failures == 0 else "%d failed" % _failures)
	_main.queue_free()
	await process_frame
	OS.remove_logger(_errors)
	quit(mini(_failures, 1))


## Every part keeps its creatures in a folder of its own, so parts running side by side cannot disturb each other.
func _start_clean(part: String) -> void:
	_check("tests never touch the DM's own creatures", not _dm.remembers and _dm.creatures.is_empty())
	_dm.remembers = true
	_dm.folder = FOLDER + "_" + part
	for old in DirAccess.get_files_at(_dm.folder) if DirAccess.dir_exists_absolute(_dm.folder) else PackedStringArray():
		DirAccess.remove_absolute(_dm.folder + "/" + old)


func _test_table() -> void:
	var player := _main.get_node("Player") as Player

	await _key(KEY_G)
	_check("G opens the DM screen", _dm.open and root.get_camera_3d() == _dm.camera)
	await _frames(90)
	var before := _dm.camera.global_position
	var stood := player.global_position
	Input.action_press(&"move_forward")
	await _frames(60)
	Input.action_release(&"move_forward")
	_check("the camera flies (%.1f m)" % before.distance_to(_dm.camera.global_position), before.distance_to(_dm.camera.global_position) > 3.0)
	_check("the character stays behind", stood.distance_to(player.global_position) < 0.2)
	await _key(KEY_T)
	await _frames(120)
	_check("looks straight down", _dm.camera.global_basis.z.y > 0.999)

	# Every kind can be put down with a click.
	var middle := root.get_visible_rect().size * 0.5
	var spots: Array[Vector2] = []
	for kind: String in _dm._kinds:
		var spot := middle + Vector2((spots.size() % 4 - 1.5) * 130.0, (spots.size() / 4 - 0.5) * 170.0)
		spots.append(spot)
		_dm.pick_up_new(kind)
		await _click(spot)
		var there: Vector3 = _dm.creatures[-1].global_position if not _dm.creatures.is_empty() else Vector3.INF
		var land: MapLand = _main.get_node("Map").terrain
		_check("%s is put down on the ground" % kind, _dm.creatures.size() == spots.size() and absf(there.y - land.height_at(there.x, there.z)) < 2.5)
	await _frames(150)
	var monster := _dm.creatures[0]
	_check("the Thornmaw is a large monster", monster.kind == "Thornmaw" and monster.squares == 2)

	await _click(_seen(monster))
	_check("a click chooses it", _dm.chosen == monster)
	var from := monster.global_position
	var target := _seen(monster) + Vector2(-150.0, 0.0)
	await _drag(_seen(monster), target)
	await _frames(20)
	_check("dragging moves it (%.1f m)" % from.distance_to(monster.global_position), from.distance_to(monster.global_position) > 1.5)
	await _key(KEY_Z, true)
	await _frames(5)
	_check("undo puts it back", monster.global_position.distance_to(from) < 0.05)

	# Sent walking, in the open.
	var start := (_main.get_node("Map/SpawnPoint") as Node3D).global_position
	_dm.remove(monster)
	_check("removed", _dm.creatures.size() == spots.size() - 1)
	_dm.undo()
	await _frames(3)
	monster = _dm.creatures[0]
	_check("undo brings it back", _dm.creatures.size() == spots.size() and monster.kind == "Thornmaw")
	monster.put_at(start + Vector3(0.0, 0.0, 3.0))
	await _frames(5)
	from = monster.global_position
	_dm.send(monster, from + Vector3(3.0, 0.0, 0.0))
	await _frames(300)
	_check("walks where it is sent (%.1f m)" % from.distance_to(monster.global_position), absf(from.distance_to(monster.global_position) - 3.0) < 0.6)
	_check("its tendrils grip the ground (slide %.0f%% of speed)" % (await _slide(monster) * 100.0), await _slide(monster) < 0.35)

	_dm.choose(monster)
	await _key(KEY_H)
	_check("H hides it", monster.secret and monster.visible)
	_dm.rename("Old Gnasher")
	await _key(KEY_G)
	await _frames(5)
	_check("G returns to the character", not _dm.open and root.get_camera_3d() == _main.get_node("FollowCamera/Camera"))
	_check("a hidden creature cannot be seen or bumped into", not monster.visible and monster.process_mode == Node.PROCESS_MODE_DISABLED)
	_check("the rest can", _dm.creatures[1].visible)


## Each map keeps its own creatures, and a cave opens up from above.
func _test_maps() -> void:
	var middle := root.get_visible_rect().size * 0.5
	var start := (_main.get_node("Map/SpawnPoint") as Node3D).global_position
	if _dm.creatures.is_empty():
		_dm.add("Small", start + Vector3(2.0, 0.0, 0.0))
		_dm.choose(_dm.add("Large", start + Vector3(-3.0, 0.0, 0.0)))
		_dm.rename("Old Gnasher")
		_dm.set_secret(_dm.chosen, true)
	var count := _dm.creatures.size()
	await _main.call("change_map", "Cave")
	await _frames(30)
	_check("another map starts empty", _dm.creatures.is_empty())
	await _key(KEY_G)
	await _frames(30)
	_check("in a cave the camera stays under the roof", _dm.camera.global_position.y < _main.get_node("Map").terrain.ceiling_at(_dm.camera.global_position.x, _dm.camera.global_position.z))
	await _key(KEY_T)
	await _frames(120)
	_check("from above, the cave opens up", not (_main.get_node("Map/Ceiling") as Node3D).visible)
	_dm.pick_up_new("Medium")
	await _click(middle)
	var floor_height: float = _main.get_node("Map").terrain.height_at(_dm.creatures[0].global_position.x, _dm.creatures[0].global_position.z) if _dm.creatures.size() == 1 else INF
	_check("a piece lands on the cave's floor, not its roof", _dm.creatures.size() == 1 and absf(_dm.creatures[0].global_position.y - floor_height) < 1.5)
	await _key(KEY_G)
	_check("the roof closes again", (_main.get_node("Map/Ceiling") as Node3D).visible)
	await _main.call("change_map", "Valley")
	await _frames(30)
	_check("the valley remembers its creatures", _dm.creatures.size() == count and _dm.creatures.any(func(one: Creature) -> bool: return one.title == "Old Gnasher" and one.secret))


## How much the tips on the ground slide while it walks, as a share of its speed.
func _slide(monster: Creature) -> float:
	var skeleton := monster.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var tips: Array[int] = []
	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone).begins_with("tendril_") and skeleton.get_bone_name(bone).ends_with("_5"):
			tips.append(bone)
	_dm.send(monster, monster.global_position + Vector3(0.0, 0.0, -6.0 if monster.global_position.z > 0.0 else 6.0))
	await _frames(60)
	var slowest := 0.0
	var last: Array[Vector3] = []
	var samples := 0
	for frame in 80:
		var now: Array[Vector3] = []
		for tip in tips:
			now.append(skeleton.global_transform * skeleton.get_bone_global_pose(tip) * Vector3(0.0, 0.3, 0.0))
		if not last.is_empty():
			var speeds: Array[float] = []
			for index in now.size():
				speeds.append(Vector2(now[index].x - last[index].x, now[index].z - last[index].z).length() * 60.0)
			speeds.sort()
			slowest += speeds[speeds.size() / 4] # More than half stand still at any time.
			samples += 1
		last = now
		await physics_frame
	return slowest / samples / 1.2


func _take_pictures() -> void:
	var atmosphere := _main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	await _main.call("change_map", "Moor")
	var land: MapLand = _main.get_node("Map").terrain
	var start := (_main.get_node("Map/SpawnPoint") as Node3D).global_position
	atmosphere.call("set_mood", 0, true)
	_main.call("show_dm_screen", true)
	_dm.camera.start_from(Transform3D(Basis(), start + Vector3.UP * 2.0), Vector3(0.0, 4.5, 3.0))
	var put := func(kind: String, x: float, z: float, facing: float) -> Creature:
		return _dm.add(kind, Vector3(start.x + x, land.height_at(start.x + x, start.z + z), start.z + z), facing)
	var monster: Creature = put.call("Thornmaw", 0.0, -8.0, PI * 0.8)
	put.call("Beatrice", 2.6, -4.6, 0.6)
	put.call("Large", -4.0, -6.0, 0.0)
	put.call("Medium", -2.2, -4.0, 0.0)
	(put.call("Yuna", 1.5, -3.0, 1.2) as Creature).secret = true
	_dm.choose(monster)
	var shots: Array[Image] = []
	await _frames(150)
	shots.append(root.get_texture().get_image())
	_dm.look_down(true)
	await _frames(150)
	shots.append(root.get_texture().get_image())
	_main.call("show_dm_screen", false)
	(_main.get_node("Hud") as CanvasLayer).hide()
	var close := Camera3D.new()
	root.add_child(close)
	close.fov = 40.0
	close.look_at_from_position(monster.global_position + Vector3(3.4, 1.5, 4.8), monster.global_position + Vector3(0.0, 1.45, 0.3))
	close.make_current()
	await _frames(40)
	shots.append(root.get_texture().get_image())
	monster.enter()
	await _frames(80)
	shots.append(root.get_texture().get_image())
	var size := shots[0].get_size()
	var sheet := Image.create_empty(size.x * 2, size.y * 2, false, shots[0].get_format())
	for index in 4:
		sheet.blit_rect(shots[index], Rect2i(Vector2i.ZERO, size), Vector2i(index % 2, index / 2) * size)
	PictureSaver.save(sheet, "dm")


func _seen(creature: Creature) -> Vector2:
	return _dm.camera.unproject_position(creature.global_position + Vector3.UP * creature.tall * 0.6)


func _key(key: Key, ctrl: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.ctrl_pressed = ctrl
		event.pressed = down
		root.push_input(event)
		await _frames(2)


func _button(spot: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = spot
	event.global_position = spot
	event.pressed = down
	root.push_input(event, true)
	await _frames(3)


func _move(spot: Vector2, by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = spot
	event.global_position = spot
	event.relative = by
	event.screen_relative = by
	root.push_input(event, true)
	await _frames(3)


func _click(spot: Vector2) -> void:
	await _move(spot, Vector2.ONE)
	await _button(spot, true)
	await _button(spot, false)


func _drag(from: Vector2, to: Vector2) -> void:
	await _move(from, Vector2.ONE)
	await _button(from, true)
	for step in 10:
		await _move(from.lerp(to, (step + 1) / 10.0), (to - from) / 10.0)
	await _button(to, false)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good:
		_failures += 1
