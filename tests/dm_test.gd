extends SceneTree
## Plays the DM: opens the screen, flies, puts creatures down with real clicks, moves, hides, removes and undoes.
## Usage: <godot> --headless --path . --fixed-fps 60 --quit-after 20000 -s res://tests/dm_test.gd   (exit code 0 = pass)
## Add `-- table`, `-- maps`, `-- combat` or `-- grids` to run one part, so they can run side by side.
## Without --headless and with `-- pictures`, it saves test_output/small/dm.jpg instead, and with `-- pictures combat` combat.jpg.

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
		if parts.has("combat"):
			await _take_combat_pictures()
		else:
			await _take_pictures()
	else:
		_start_clean("_".join(parts))
		if parts.is_empty() or parts.has("table"):
			await _test_table()
		if parts.is_empty() or parts.has("maps"):
			await _test_maps()
		if parts.is_empty() or parts.has("combat"):
			await _test_combat()
		if parts.is_empty() or parts.has("grids"):
			await _test_grids()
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


## An encounter is prepared, waits unseen, is fought on a grid, and can be put back or ended.
func _test_combat() -> void:
	var player := _main.get_node("Player") as Player
	await _main.call("change_map", "Moor")
	await _frames(30)
	var start := player.global_position
	await _key(KEY_G)
	_dm.add_encounter()
	_dm.rename_encounter("Ambush")
	_check("an encounter is made and named", _dm.encounters == ["Ambush"] and _dm.encounter == "Ambush")
	_check("an empty one cannot start", not _dm.begin_combat("Ambush") and not _dm.combat.active)
	var land: MapLand = _main.get_node("Map").terrain
	var put := func(kind: String, x: float, z: float) -> Creature:
		return _dm.add(kind, Vector3(start.x + x, land.height_at(start.x + x, start.z + z), start.z + z))
	var monster: Creature = put.call("Thornmaw", 1.3, -7.0)
	var small: Creature = put.call("Small", -2.1, -6.2)
	var ambusher: Creature = put.call("Medium", 4.4, -4.1)
	_dm.set_secret(ambusher, true)
	_dm.open_encounter("")
	var friend: Creature = put.call("Beatrice", -1.9, -1.0)
	var bystander_encounter := "Later"
	_dm.add_encounter()
	_dm.rename_encounter(bystander_encounter)
	var later: Creature = put.call("Large", -5.0, -3.0)
	await _key(KEY_G)
	await _frames(5)
	_check("the players see nobody who waits", not monster.visible and not small.visible and not later.visible and friend.visible)

	# Saved, and still waiting after the map comes back.
	await _main.call("change_map", "Cave")
	await _main.call("change_map", "Moor")
	await _frames(30)
	_check("a prepared encounter is remembered", _dm.encounters == ["Ambush", "Later"] and _dm.creatures.size() == 5)
	monster = _dm.creatures[0]
	small = _dm.creatures[1]
	ambusher = _dm.creatures[2]
	friend = _dm.creatures[3]
	later = _dm.creatures[4]
	_check("and still waits unseen", not monster.visible and friend.visible)

	await _key(KEY_G)
	await _frames(10)
	var old_place := monster.place_now()
	var old_player := player.global_position
	_check("combat starts", _dm.begin_combat("Ambush"))
	await _frames(240)
	_check("the view looks down at an angle, from a corner", _dm.camera.tactical and absf(_dm.camera.rotation_degrees.x + 36.0) < 1.0 and absf(wrapf(_dm.camera.rotation_degrees.y, 0.0, 90.0) - 45.0) < 1.0 and root.get_camera_3d() == _dm.camera)
	_check("the grid has squares (%d)" % _dm.combat.grid.cells.size(), _dm.combat.grid.cells.size() > 150 and _dm.combat.grid.visible)
	for one: Node3D in [monster, small, ambusher, friend, player]:
		_check("%s stands on a square" % (one.title if one is Creature else "the player"), _is_snapped(one))
	_check("walls can open up", (load(CutAway.SHADERS[0]) as Shader).code.contains(CutAway.SWITCH))
	_check("nobody shares a square", _has_own_squares())
	_check("other encounters go on waiting", later.waiting and not monster.waiting)

	var heading := _dm.camera.rotation_degrees.y
	await _key(KEY_E)
	await _frames(120)
	_check("E turns the view by a quarter", absf(absf(wrapf(_dm.camera.rotation_degrees.y - heading, -180.0, 180.0)) - 90.0) < 1.0)
	await _key(KEY_Q)
	await _frames(120)
	_check("Q turns it back", absf(wrapf(_dm.camera.rotation_degrees.y - heading, -180.0, 180.0)) < 1.0)
	await _key(KEY_T)
	await _frames(60)
	_check("T flies freely during a fight", not _dm.camera.tactical and _dm.combat.active)
	await _key(KEY_T)
	await _frames(150)

	# The DM's hand snaps too.
	await _click(_seen(small))
	_check("a click chooses it", _dm.chosen == small)
	var from := small.global_position
	await _drag(_seen(small), _seen(small) + Vector2(-90.0, 40.0))
	await _frames(20)
	_check("dragging moves it to another square (%.1f m)" % from.distance_to(small.global_position), from.distance_to(small.global_position) > 1.4 and _is_snapped(small))
	await _key(KEY_Z, true)
	await _frames(5)
	_check("undo puts it back", small.global_position.distance_to(from) < 0.05)
	var goal := _dm.combat.place_near(monster.global_position + Vector3(-1.5, 0.0, -6.0), monster)
	_dm.send(monster, goal)
	await _frames(700)
	_check("a large monster walks over the squares (%.2f m off)" % monster.global_position.distance_to(goal), monster.global_position.distance_to(goal) < 0.1)

	# The players' view of the same fight.
	await _key(KEY_G)
	await _frames(20)
	_check("the players see it from the same angle", not _dm.open and root.get_camera_3d() == _dm.camera and monster.visible)
	_check("an ambusher stays hidden", not ambusher.visible)
	goal = _dm.combat.place_near(player.global_position + Vector3(4.5, 0.0, 3.0), player)
	await _click(_dm.camera.unproject_position(goal))
	await _frames(400)
	_check("a click walks the player to a square (%.2f m off)" % _flat(player.global_position, goal), _flat(player.global_position, goal) < 0.12)
	_check("nobody shares a square", _has_own_squares())

	await _key(KEY_G)
	_dm.call_off_combat()
	await _frames(10)
	_check("everything can be put back", not _dm.combat.active and monster.waiting and monster.global_position.distance_to(old_place) < 0.05 and player.global_position.distance_to(old_player) < 0.3)
	_check("combat starts again", _dm.begin_combat("Ambush"))
	await _frames(30)
	_dm.end_combat()
	await _frames(90)
	_check("walls are fast again after the fight", not (load(CutAway.SHADERS[0]) as Shader).code.contains(CutAway.SWITCH))
	_check("ending it leaves everybody in sight", _dm.encounters == ["Later"] and not monster.waiting and not _dm.combat.grid.visible)
	await _key(KEY_G)
	await _frames(5)
	_check("the view follows the character again", root.get_camera_3d() == _main.get_node("FollowCamera/Camera") and monster.visible)
	await _key(KEY_G)
	_dm.delete_encounter("Later")
	_check("deleting an encounter takes its creatures along", _dm.encounters.is_empty() and _dm.creatures.size() == 4)
	_dm.undo()
	_check("undo brings them back", _dm.encounters == ["Later"] and _dm.creatures.size() == 5)


## Every map can hold a fight at its start, and so can the inside of a building.
func _test_grids() -> void:
	var player := _main.get_node("Player") as Player
	for title: String in _main.get("_maps"):
		await _main.call("change_map", title)
		await _frames(20)
		if not _dm.open:
			await _key(KEY_G)
		_dm.add_encounter()
		_dm.add("Large", player.global_position + Vector3(3.0, 0.0, 0.0))
		_dm.add("Medium", player.global_position + Vector3(-3.0, 0.0, 0.0))
		var began := Time.get_ticks_usec()
		var good := _dm.begin_combat(_dm.encounter)
		var time := (Time.get_ticks_usec() - began) / 1000.0
		await _frames(150)
		_check("%s: a fight at the start, %d squares in %.0f ms %s" % [title, _dm.combat.grid.cells.size(), time, _dm.get("_note")], good and _dm.combat.grid.cells.size() > 40 and _has_own_squares() and _is_snapped(player))
		if good:
			_dm.end_combat()
		if title == "Crossroads":
			var inn := (_main.get_node("Map/Buildings/Inn") as Node3D).global_position
			player.place_at(inn + Vector3(0.0, 0.3, 0.0))
			await _frames(30)
			_dm.add_encounter()
			_dm.add("Medium", player.global_position + Vector3(2.0, 0.0, 0.0))
			good = _dm.begin_combat(_dm.encounter)
			await _frames(150)
			_check("inside the inn: %d squares, and the roof is cut away %s" % [_dm.combat.grid.cells.size(), _dm.get("_note")], good and _dm.combat.roof.z > 0.0 and absf(player.global_position.y - inn.y) < 0.6)
			if good:
				_dm.end_combat()


func _is_snapped(who: Node3D) -> bool:
	var wide := Combat.width_of(who)
	var base := CombatGrid.base_at(who.global_position, wide)
	return _dm.combat.grid.fits(base, wide, {}) and _flat(who.global_position, _dm.combat.grid.place_of(base, wide)) < 0.12


func _has_own_squares() -> bool:
	var seen: Dictionary[Vector2i, bool] = {}
	var everybody: Array[Node3D] = [_main.get_node("Player")]
	for one in _dm.creatures:
		if one.encounter == _dm.combat.title:
			everybody.append(one)
	for one in everybody:
		for cell in CombatGrid.squares_of(CombatGrid.base_at(one.global_position, Combat.width_of(one)), Combat.width_of(one)):
			if seen.has(cell):
				return false
			seen[cell] = true
	return true


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Preparing, just begun, the players' view, and fights inside the inn, in a cave and under trees.
func _take_combat_pictures() -> void:
	var atmosphere := _main.get_node("Atmosphere")
	var player := _main.get_node("Player") as Player
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", 0, true)
	await _main.call("change_map", "Granvale")
	atmosphere.call("set_mood", 1, true)
	await _frames(30)
	var start := player.global_position
	_main.call("show_dm_screen", true)
	_dm.add_encounter()
	_dm.rename_encounter("Ambush in the yard")
	var foes: Array = [["Thornmaw", 1.0, -8.0], ["Small", -3.0, -6.0], ["Small", 4.5, -5.0], ["Large", -5.0, -9.0]]
	for foe: Array in foes:
		_dm.add(foe[0], start + Vector3(foe[1], 0.0, foe[2]), PI)
	_dm.choose(_dm.creatures[0])
	var shots: Array[Image] = []
	await _frames(150)
	shots.append(root.get_texture().get_image())
	var began := Time.get_ticks_msec()
	_dm.begin_combat("Ambush in the yard")
	var longest := 0
	for frame in 40:
		var last := Time.get_ticks_msec()
		await process_frame
		longest = maxi(longest, Time.get_ticks_msec() - last)
	print("Starting took %d ms in all for 40 pictures, the longest %d ms" % [Time.get_ticks_msec() - began, longest])
	await _frames(260)
	shots.append(root.get_texture().get_image())
	_main.call("show_dm_screen", false)
	await _move(_dm.camera.unproject_position(player.global_position + Vector3(3.0, 0.0, 0.0)), Vector2.ONE)
	_dm.camera.zoom(1.0)
	_dm.camera.zoom(1.0)
	await _frames(90)
	shots.append(root.get_texture().get_image())
	await _main.call("change_map", "Crossroads")
	player.place_at((_main.get_node("Map/Buildings/Inn") as Node3D).global_position + Vector3(0.0, 0.3, 0.0))
	await _frames(30)
	_main.call("show_dm_screen", true)
	_dm.add_encounter()
	_dm.add("Medium", player.global_position + Vector3(2.0, 0.0, 0.0))
	_dm.begin_combat(_dm.encounter)
	await _frames(260)
	shots.append(root.get_texture().get_image())
	for title: String in ["Cave", "Sunken Grove"]:
		await _main.call("change_map", title)
		await _frames(30)
		_dm.add_encounter()
		_dm.add("Thornmaw", player.global_position + Vector3(1.0, 0.0, -6.0), PI)
		_dm.add("Medium", player.global_position + Vector3(-3.5, 0.0, -4.0), PI)
		_dm.begin_combat(_dm.encounter)
		await _frames(260)
		shots.append(root.get_texture().get_image())
	var size := shots[0].get_size()
	var sheet := Image.create_empty(size.x * 2, size.y * 3, false, shots[0].get_format())
	for index in 6:
		sheet.blit_rect(shots[index], Rect2i(Vector2i.ZERO, size), Vector2i(index % 2, index / 2) * size)
	PictureSaver.save(sheet, "combat")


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
