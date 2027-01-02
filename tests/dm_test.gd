extends SceneTree
## Plays the DM: opens the screen, flies, puts creatures down with real clicks, moves, hides, removes and undoes.
## Usage: <godot> --headless --path . --fixed-fps 60 --quit-after 20000 -s res://tests/dm_test.gd   (exit code 0 = pass)
## Add `-- table`, `-- maps`, `-- combat`, `-- grids`, `-- groups`, `-- dice`, `-- sheets`, `-- classes`, `-- npcs` or `-- turns` to run one part, so they can run side by side.
## Without --headless and with `-- pictures`, it saves test_output/small/dm.jpg instead, with `-- pictures combat` combat.jpg,
## with `-- pictures turns` turns.jpg: a turn as the player and the DM see it,
## and with `-- pictures moves` moves.jpg: the blue squares, somebody running, a box around several, and dice.

const Places := preload("res://tests/places.gd")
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
	Places.open(_main)
	await _frames(40)
	_dm = _main.get_node("DmScreen")
	var parts := OS.get_cmdline_user_args()
	if pictures:
		if parts.has("npc"):
			await _take_npc_pictures()
		elif parts.has("import"):
			await _take_import_picture()
		elif parts.has("sheet"):
			await _take_sheet_picture()
		elif parts.has("combat"):
			await _take_combat_pictures()
		elif parts.has("moves"):
			await _take_move_pictures()
		elif parts.has("turns"):
			await _take_turn_pictures()
		elif parts.has("monster"):
			await _take_monster_pictures(parts[-1])
		else:
			await _take_pictures()
	else:
		_start_clean("_".join(parts))
		_dm.turns.free = true # Only the last part takes turns. The others move whom they like.
		if parts.is_empty() or parts.has("table"):
			await _test_table()
		if parts.is_empty() or parts.has("maps"):
			await _test_maps()
		if parts.is_empty() or parts.has("combat"):
			await _test_combat()
		if parts.is_empty() or parts.has("grids"):
			await _test_grids()
		if parts.is_empty() or parts.has("groups"):
			await _test_groups()
		if parts.is_empty() or parts.has("dice"):
			await _test_dice()
		if parts.is_empty() or parts.has("sheets"):
			await _test_sheets()
		if parts.is_empty() or parts.has("classes"):
			await _test_classes()
		if parts.is_empty() or parts.has("npcs"):
			await _test_npcs()
		if parts.is_empty() or parts.has("import"):
			await _test_import()
		if parts.is_empty() or parts.has("turns"):
			await _test_turns()
		if parts.is_empty() or parts.has("follows"):
			await _test_follows()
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
	var first := _dm._kinds.keys().find("Thornmaw")
	var monster := _dm.creatures[first]
	_check("the Thornmaw takes up one square", monster.kind == "Thornmaw" and monster.squares == 1)

	await _click(_seen(monster))
	_check("a click chooses it", _dm.chosen == monster)
	var from := monster.global_position
	var target := _seen(monster) + Vector2(-150.0, 0.0)
	await _drag(_seen(monster), target)
	await _frames(12)
	_check("it goes there on its own feet", monster.is_walking() and from.distance_to(monster.global_position) < 1.0)
	await _frames(400)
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
	monster = _dm.creatures.filter(func(one: Creature) -> bool: return one.kind == "Thornmaw")[0]
	_check("undo brings it back", _dm.creatures.size() == spots.size() and monster.kind == "Thornmaw")
	monster.put_at(start + Vector3(0.0, 0.0, 3.0))
	await _frames(5)
	from = monster.global_position
	_dm.send(monster, from + Vector3(3.0, 0.0, 0.0))
	await _frames(300)
	_check("walks where it is sent (%.1f m)" % from.distance_to(monster.global_position), absf(from.distance_to(monster.global_position) - 3.0) < 0.6)
	var huge := _dm.add("Spindlejaw", player.global_position + Vector3(9.0, 0.0, 9.0))
	await _frames(120)
	_check("the Spindlejaw takes up 3 by 3 squares", huge.squares == 3)
	var moves := huge.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_check("it has every move", ["Stand", "Walk", "Run", "Shriek", "Strike"].all(func(move: String) -> bool: return moves.has_animation(move)))
	_dm.choose(huge)
	await _key(KEY_F)
	_check("F shows its attack", moves.current_animation == "Strike")
	await _frames(90)
	var slid := await _slide(huge, "leg_", "_3")
	_check("its feet grip the ground (slide %.0f%% of speed)" % (slid * 100.0), slid < 0.35)
	_dm.remove_all([huge] as Array[Creature])
	_check("its tendrils grip the ground (slide %.0f%% of speed)" % (await _slide(monster) * 100.0), await _slide(monster) < 0.35)

	_dm.choose(monster)
	await _key(KEY_H)
	_check("H hides it", monster.secret and monster.visible)
	_dm.rename("Old Gnasher")
	await _key(KEY_G)
	await _frames(5)
	_check("G returns to the character", not _dm.open and root.get_camera_3d() == _main.get_node("FollowCamera/Camera"))
	_check("a hidden creature cannot be seen or bumped into", not monster.visible and monster.process_mode == Node.PROCESS_MODE_DISABLED)
	_check("the rest can", _dm.creatures.all(func(one: Creature) -> bool: return one == monster or one.visible))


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
	await _main.call("change_map", "Underground")
	await _frames(30)
	_check("another map starts empty", _dm.creatures.is_empty())
	await _key(KEY_G)
	await _frames(30)
	_check("underground the camera stays under the roof", _dm.camera.global_position.y < _main.get_node("Map").terrain.ceiling_at(_dm.camera.global_position.x, _dm.camera.global_position.z))
	await _key(KEY_T)
	await _frames(120)
	_check("from above, the roof opens up", not (_main.get_node("Map/Ceiling") as Node3D).visible)
	_dm.pick_up_new("Medium")
	await _click(middle)
	var floor_height: float = _main.get_node("Map").terrain.height_at(_dm.creatures[0].global_position.x, _dm.creatures[0].global_position.z) if _dm.creatures.size() == 1 else INF
	_check("a piece lands on the floor, not the roof", _dm.creatures.size() == 1 and absf(_dm.creatures[0].global_position.y - floor_height) < 1.5)
	await _key(KEY_G)
	_check("the roof closes again", (_main.get_node("Map/Ceiling") as Node3D).visible)
	await _main.call("change_map", "Valley")
	await _frames(30)
	_check("the valley remembers its creatures", _dm.creatures.size() == count and _dm.creatures.any(func(one: Creature) -> bool: return one.title == "Old Gnasher" and one.secret))


## An encounter is prepared, waits unseen, is fought on a grid, and can be put back or ended.
func _test_combat() -> void:
	var player := _main.get_node("Player") as Player
	await _main.call("change_map", "Open Land")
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
	await _main.call("change_map", "Underground")
	await _main.call("change_map", "Open Land")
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
	var far_off := 0.0
	_dm.combat.grid.complete()
	for cell in _dm.combat.grid.cells:
		far_off = maxf(far_off, _flat(_dm.combat.grid.cells[cell], player.global_position))
	_check("the grid covers the whole map (as far as %.0f m)" % far_off, far_off > 40.0)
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
	await _frames(300)
	_check("dragging moves it to another square (%.1f m)" % from.distance_to(small.global_position), from.distance_to(small.global_position) > 1.4 and _is_snapped(small))
	await _key(KEY_Z, true)
	await _frames(5)
	_check("undo puts it back", small.global_position.distance_to(from) < 0.05)
	var goal := _dm.combat.place_near(monster.global_position + Vector3(-1.5, 0.0, -6.0), monster)
	_check("it can move %d squares and no farther" % Combat.movement_of(monster), _reaches_as_far(monster))
	var too_far := _dm.combat.place_near(monster.global_position + Vector3(-10.5, 0.0, 0.0), monster)
	_dm.send(monster, too_far)
	_check("sending it too far does nothing", not monster.is_walking())
	_dm.choose(monster)
	await _frames(20)
	_check("its moves are shown in blue", (_dm.combat.grid.get("_reach_shown") as Dictionary).size() > 20)
	_dm.send(monster, goal)
	await _frames(60)
	_check("it runs (%.1f m a second)" % float(monster.get("_speed")), float(monster.get("_speed")) > 2.0)
	_check("and the blue is gone meanwhile", (_dm.combat.grid.get("_reach_shown") as Dictionary).is_empty())
	await _frames(500)
	_check("the monster walks over the squares (%.2f m off)" % monster.global_position.distance_to(goal), monster.global_position.distance_to(goal) < 0.1)

	# The players' view of the same fight.
	await _key(KEY_G)
	await _frames(20)
	_check("the players see it from the same angle", not _dm.open and root.get_camera_3d() == _dm.camera and monster.visible)
	_check("an ambusher stays hidden", not ambusher.visible)
	goal = _dm.combat.place_near(player.global_position + Vector3(4.5, 0.0, 3.0), player)
	await _click(_dm.camera.unproject_position(goal))
	await _frames(40)
	_check("the player runs (%.1f m a second)" % player.velocity.length(), player.velocity.length() > 3.5)
	await _frames(360)
	_check("a click walks the player to a square (%.2f m off)" % _flat(player.global_position, goal), _flat(player.global_position, goal) < 0.12)
	_check("nobody shares a square", _has_own_squares())
	await _drag_player(player, Vector3(-3.0, 0.0, -1.5), "a player drags their character like a piece")
	var stood := player.global_position
	await _drag(_seen_player(player), _dm.camera.unproject_position(stood + Vector3(-13.5, 0.0, 0.0)))
	await _frames(20)
	_check("but no farther than the blue squares", not _dm.combat.is_walking(player))
	await _drag(_seen(monster), _dm.camera.unproject_position(monster.global_position + Vector3(3.0, 0.0, 0.0)))
	await _frames(20)
	_check("and nobody else's piece", not monster.is_walking())
	_dm.combat.put_player(player, stood) # That drag ended on a blue square, perhaps.
	await _frames(5)
	var faced := player.model().rotation.y
	await _key(KEY_R)
	await _frames(40)
	_check("R turns it", absf(absf(angle_difference(player.model().rotation.y, faced)) - PI / 4.0) < 0.05)

	await _key(KEY_G)
	await _frames(5)
	await _click(_seen_player(player))
	_check("the DM can choose a player's character", _dm.piece == player and _dm.chosen == null)
	await _frames(12)
	_check("and sees its blue squares", (_dm.combat.grid.get("_reach_shown") as Dictionary).size() > 10)
	stood = player.global_position
	await _drag_player(player, Vector3(3.0, 0.0, 0.0), "the DM drags it too")
	await _key(KEY_Z, true)
	await _frames(5)
	_check("undo puts it back", _flat(player.global_position, stood) < 0.1)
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


## Nobody gets farther than their sheet says from side to side, and most places that near can be reached.
func _reaches_as_far(who: Creature) -> bool:
	var found := _dm.combat.moves_of(who)
	var here := CombatGrid.base_at(who.global_position, who.squares)
	for base in found:
		if found[base].z > Combat.movement_of(who) or absi(base.x - here.x) + absi(base.y - here.y) > found[base].z:
			return false
	return found.size() > 20


## Character sheets: the sums, everybody's own movement, who may change what, undo and saving.
func _test_sheets() -> void:
	var player := _main.get_node("Player") as Player
	var plain := CharacterSheet.new()
	plain.might = 6
	plain.insight = 10
	_check("the sums are right for players", plain.most_hp() == 35 and plain.most_mp() == 45 and plain.defense() == 8 and plain.magic_defense() == 10 and plain.initiative() == 0 and plain.movement() == 6)
	plain.is_npc = true
	plain.level = 20
	_check("and for monsters", plain.most_hp() == 70 and plain.initiative() == 9 and plain.attack_bonus() == 2 and plain.attack_damage() == 5)
	var moves: Array[int] = []
	for title: String in ["Yuna", "Beatrice", "Jericho", "Ranger"]:
		_main.call("change_character", title)
		await _frames(3)
		moves.append(player.sheet.movement())
	_check("everybody has a movement of their own %s" % [moves], moves == ([8, 6, 4, 6] as Array[int]))

	var monster := _dm.add("Thornmaw", player.global_position + Vector3(6.0, 0.0, 0.0))
	await _key(KEY_C)
	_check("C opens the player's own sheet", _dm.sheet_is_open() and _dm.get("_sheet_who") == player)
	var sheet := _dm.get("_sheet") as SheetPanel
	var hp := (sheet.get("_numbers") as Dictionary)[&"hp"] as SpinBox
	hp.value = 20
	_check("a player can change it", player.sheet.hp() == 20)
	_dm.change_sheet(monster, &"level", 9)
	_check("but not a monster's", monster.sheet.level == 5)
	_dm.open_sheet(monster)
	_check("nor look at it", _dm.get("_sheet_who") == player)
	var notes := sheet.get("_notes") as TextEdit
	notes.grab_focus()
	await _frames(2)
	await _key(KEY_G)
	_check("letters go to the sheet while writing", not _dm.open and _dm.is_writing())
	notes.text = "Rogue 2"
	await _key(KEY_ESCAPE)
	if _dm.sheet_is_open(): # The first press may only end the writing.
		await _key(KEY_ESCAPE)
	_check("Esc closes it and keeps what was written", not _dm.sheet_is_open() and player.sheet.notes == "Rogue 2")

	await _key(KEY_G)
	await _frames(20)
	_dm.choose(monster)
	await _key(KEY_C)
	_check("the DM opens a monster's", _dm.get("_sheet_who") == monster)
	_dm.change_sheet(monster, &"dexterity", 12)
	_check("more Dexterity, more movement", Combat.movement_of(monster) == 10)
	_dm.change_sheet(monster, &"hp", 10)
	_dm.undo()
	_check("undo takes back one change", monster.sheet.hp() == monster.sheet.most_hp() and monster.sheet.dexterity == 12)
	_dm.copy()
	_dm.paste(monster.global_position + Vector3(0.0, 0.0, 6.0))
	_check("a copy has the same numbers, but its own sheet", _dm.chosen != monster and _dm.chosen.sheet.dexterity == 12 and _dm.chosen.sheet != monster.sheet)
	_check("an open sheet follows the chosen one", _dm.get("_sheet_who") == _dm.chosen)
	_dm.remove(_dm.chosen)
	await _frames(3)
	_check("and closes when they are removed", not _dm.sheet_is_open())
	_dm.open_sheet(player)
	_dm.change_sheet(player, &"dexterity", 10)
	_check("the DM can change a player's", player.sheet.movement() == 8)
	_dm.open_sheet(monster)
	await _key(KEY_G)
	_check("the players never see the DM's sheets", not _dm.sheet_is_open())

	_main.call("change_character", "Yuna")
	_main.call("change_character", "Ranger")
	_check("a character keeps their sheet", player.sheet.hp() == player.sheet.most_hp() - 15 + 0 and player.sheet.dexterity == 10)
	(_dm.get("_sheets") as Dictionary).clear()
	_dm.call("_load_sheets")
	_dm.give_sheet(player)
	_check("also after the game closes", player.sheet.dexterity == 10 and player.sheet.notes == "Rogue 2")
	await _main.call("change_map", "Open Land")
	await _main.call("change_map", "Valley")
	await _frames(30)
	_check("and so do monsters", _dm.creatures.size() == 1 and _dm.creatures[0].sheet.dexterity == 12)


## Classes, abilities and gear, with a small made-up rulebook, so nobody needs the real one to test.
func _test_classes() -> void:
	var player := _main.get_node("Player") as Player
	var real := Rulebook.is_there()
	if real: # The one on this computer: everything it promises must be there.
		var lost: Array[String] = []
		for title: String in Rulebook.classes():
			var all := CharacterSheet.new()
			all.change(&"add_class", title)
			for skill: Dictionary in Rulebook.skills_of(title):
				all.change(&"skill", [title, skill["name"], 1])
				if Rulebook.words(skill["text"], 2).contains("{"):
					lost.append(skill["name"])
			if all.class_level(title) != Rulebook.skills_of(title).size():
				lost.append(title)
		_check("the rulebook here is whole (%d classes) %s" % [Rulebook.classes().size(), lost], lost.is_empty())
	_check("the sample is read", Rulebook.read("res://tests/rulebook_sample/rulebook.json"))
	_check("words count along", Rulebook.words("{5} and {2+3}", 2) == "10 and 7")
	var climber := CharacterSheet.starting(player.model().sheet, false)
	for level in [6, 7, 13]:
		climber.change(&"level", level)
	_check("a new level never changes movement", climber.level == 13 and climber.movement() == 6)

	await _key(KEY_C)
	var sheet := player.sheet
	var hp := sheet.most_hp()
	_dm.change_sheet(player, &"add_class", "Baker")
	_check("an empty class gives nothing yet", sheet.most_hp() == hp)
	_dm.change_sheet(player, &"skill", ["Baker", "Crusty", 2])
	_check("a class and its skills raise HP", sheet.most_hp() == hp + 11 and sheet.class_level("Baker") == 2)
	_dm.change_sheet(player, &"skill", ["Baker", "Crusty", 9])
	_check("no skill goes past its limit", sheet.skill_level("Baker", "Crusty") == 5)
	_dm.change_sheet(player, &"skill", ["Baker", "Crusty", 1])
	_dm.change_sheet(player, &"skill", ["Baker", "Bread Magic", 1])
	_dm.change_sheet(player, &"learn", ["Loaves", "Hot Bun", true])
	_check("a skill teaches abilities", sheet.knows("Loaves", "Hot Bun") and sheet.learns()["Loaves"] == 1 and sheet.problems().is_empty())
	_dm.change_sheet(player, &"learn", ["Loaves", "Soft Roll", true])
	_check("too many are pointed out", sheet.problems().size() == 1)
	var mp := sheet.mp()
	_dm.change_sheet(player, &"pay_mp", 30)
	_check("casting costs MP", sheet.mp() == mp - 30)
	_dm.change_sheet(player, &"pay_mp", 30)
	_check("but never more than there is", sheet.mp() == mp - 30)
	_dm.change_sheet(player, &"skill", ["Baker", "Bread Magic", 0])
	_check("abilities go with their skill", not sheet.knows("Loaves", "Hot Bun"))
	_dm.change_sheet(player, &"add_class", "Tailor")
	_dm.change_sheet(player, &"skill", ["Tailor", "Light Feet", 1])
	mp = sheet.most_mp()
	_dm.change_sheet(player, &"class_choice", ["Tailor", "mp"])
	_check("some classes let you choose", sheet.most_mp() == mp + 5)

	var book := Rulebook.book()
	var items: Array = [book["weapons"][0], book["weapons"][1], book["weapons"][2], book["armor"][0], book["armor"][1], book["shields"][0]]
	for item: Dictionary in items:
		_dm.change_sheet(player, &"add_item", Rulebook.item(item)) # 1 knife, 2 peel, 3 bag, 4 apron, 5 door, 6 tray, after the dagger.
	_dm.change_sheet(player, &"wear", [1, true])
	_check("weapons do not change movement", sheet.movement() == 6 and sheet.weapon == "Bread Knife")
	_dm.change_sheet(player, &"wear", [2, true])
	_check("a big weapon takes both hands", sheet.worn().size() == 1 and sheet.movement() == 6 and sheet.damage_bonus == 12 and sheet.reach() == Vector2i(2, 0))
	_check("the class does allow it", sheet.problems().is_empty())
	_dm.change_sheet(player, &"damage_bonus", 15)
	_dm.change_sheet(player, &"wear", [3, true])
	_check("ranged weapons reach far, but not near", sheet.reach() == Vector2i(18, 2) and sheet.damage_bonus == 2)
	_dm.change_sheet(player, &"wear", [6, true])
	_check("a shield fits beside it", sheet.worn().size() == 2 and sheet.defense() == 10)
	_dm.change_sheet(player, &"wear", [6, false])
	_dm.change_sheet(player, &"wear", [4, true])
	_check("light armor adds to the die, and light feet", sheet.defense() == 10 and sheet.magic_defense() == 11 and sheet.initiative() == -1)
	_dm.change_sheet(player, &"wear", [5, true])
	_check("heavy armor has its own number", sheet.defense() == 11 and sheet.problems().size() == 1)
	_dm.change_sheet(player, &"wear", [2, true])
	_check("changes to a weapon stay with it", sheet.damage_bonus == 15)
	_dm.change_sheet(player, &"drop_item", 2)
	_check("without a weapon there are bare hands", sheet.weapon == "Unarmed" and sheet.damage_bonus == 0)

	var before := sheet.state()
	_dm.change_sheet(player, &"pay_ip", 3)
	_check("supplies cost IP", sheet.ip() == 3)
	await _key(KEY_G)
	_dm.undo()
	_check("undo knows all of it", sheet.state() == before)
	var panel := _dm.get("_sheet") as SheetPanel
	_dm.open_sheet(player)
	var lists := panel.get("_lists") as SheetLists
	for page in [1, 2, 3, 0]:
		panel.turn_to(page)
		await _frames(4)
		if page > 0:
			_check("page %d has rows" % page, (lists.get("_rows") as Node).get_child_count() > 0)
	panel.turn_to(1)
	await _frames(4)
	var level := sheet.skill_level("Baker", "Crusty")
	for button: Button in lists.find_children("*", "Button", true, false):
		if button.text == " + ":
			button.pressed.emit()
			break
	await _frames(4)
	_check("the + on the page works", sheet.skill_level("Baker", "Crusty") == level + 1)
	(_dm.get("_sheets") as Dictionary).clear()
	before = sheet.state()
	_dm.call("_load_sheets")
	_dm.give_sheet(player)
	_check("all of it is saved", player.sheet.class_level("Baker") == level + 1 and player.sheet.gear.size() == (before["gear"] as Array).size() and player.sheet.defense() == 11)


## The adversary creator: an NPC built from nothing, with the made-up rulebook, and what the monsters here start with.
func _test_npcs() -> void:
	var player := _main.get_node("Player") as Player
	if not Rulebook.npcs().is_empty(): # The real one, if it is on this computer.
		for title: String in Rulebook.npcs()["starts"]:
			var one := _dm.add(title.capitalize(), player.global_position)
			var wrong := one.sheet.problems()
			_check("%s starts by the rules %s" % [one.title, wrong], wrong.is_empty() and NpcRules.skills_used(one.sheet) == NpcRules.skills_allowed(one.sheet))
			_dm.remove(one)
		var all := CharacterSheet.starting(null, true)
		for list: String in Rulebook.npc_list("spells_from"):
			for spell: Dictionary in Rulebook.abilities(list):
				all.change(&"add_spell", Rulebook.npc_spell(spell))
		for spell: Dictionary in Rulebook.npc_list("spells"):
			all.change(&"add_spell", Rulebook.npc_spell(spell))
		_check("its spells can be learned (%d)" % all.spells.size(), all.spells.size() > 40 and all.spells.any(func(one: Dictionary) -> bool: return one["deals"] and one["type"] != ""))
	_check("the sample is read", Rulebook.read("res://tests/rulebook_sample/rulebook.json"))
	_check("a new sheet has nothing for players", CharacterSheet.starting(player.model().sheet, false).attacks.is_empty())

	await _key(KEY_G)
	await _frames(20)
	var monster := _dm.add("Thornmaw", player.global_position + Vector3(6.0, 0.0, 0.0))
	var sheet := monster.sheet
	_check("a monster starts with its own kit", sheet.species == "Crumb" and sheet.most_hp() == 70 and sheet.problems().is_empty() and sheet.attacks.size() == 1)
	_dm.choose(monster)
	await _key(KEY_C)
	var panel := _dm.get("_sheet") as SheetPanel
	var pages := panel.get("_npc") as NpcPages
	_check("C opens the creator for it", pages.visible and not (panel.get("_first") as Control).visible)

	var tell := func(what: StringName, value: Variant) -> void: _dm.change_sheet(monster, what, value)
	tell.call(&"drop_npc_skill", 0)
	tell.call(&"species", "Dough")
	_check("a new Species forgets the choices of the old one", sheet.species_picks.is_empty() and NpcRules.skills_allowed(sheet) == 1)
	_check("and brings its own damage types", NpcRules.affinities(sheet) == ({"blunt": "", "hot": "vulnerable", "cold": "", "sour": "immune"} as Dictionary[String, String]))
	tell.call(&"vulnerable_to", ["blunt", true])
	tell.call(&"vulnerable_to", ["cold", true])
	_check("Vulnerabilities buy skills, the first type two", NpcRules.skills_allowed(sheet) == 4 and sheet.problems().is_empty())
	tell.call(&"add_npc_skill", "Oven Proof")
	_check("open choices are pointed out", sheet.problems().size() == 1)
	tell.call(&"edit_npc_skill", [0, "types", ["hot"]])
	_check("resisting takes away a Vulnerability of the Species", NpcRules.affinities(sheet)["hot"] == "" and sheet.problems().is_empty())
	tell.call(&"edit_npc_skill", [0, "types", ["cold"]])
	_check("but not one that bought a skill", sheet.problems().size() == 1)
	tell.call(&"drop_npc_skill", 0)

	tell.call(&"level", 20)
	_check("at level 20 one die must be raised", sheet.problems().size() == 1)
	tell.call(&"might", 12)
	_check("and then the dice fit", sheet.problems().is_empty() and NpcRules.skills_allowed(sheet) == 6)
	tell.call(&"use_array", [8, 8, 8, 8])
	_check("an array sets all four", sheet.might == 8 and sheet.dexterity == 8)
	tell.call(&"willpower", 10)
	var hp := sheet.most_hp()
	_check("level and dice make HP and MP", hp == 80 and sheet.most_mp() == 70)
	tell.call(&"add_npc_skill", "Thick Crust")
	tell.call(&"rank", "Feast")
	tell.call(&"replaces", 4)
	_check("the rank multiplies HP and MP", sheet.most_hp() == 360 and sheet.most_mp() == 140 and sheet.initiative() == 12 and NpcRules.skills_allowed(sheet) == 10)
	tell.call(&"add_npc_skill", "Hard Shell")
	tell.call(&"edit_npc_skill", [1, "option", 1])
	_check("a skill with options", sheet.defense() == 9 and sheet.magic_defense() == 10)
	tell.call(&"add_npc_skill", "Hard Shell")
	tell.call(&"add_npc_skill", "Hard Shell")
	_check("too many of one are pointed out", sheet.problems().size() == 1)
	tell.call(&"drop_npc_skill", 3)
	tell.call(&"add_npc_skill", "Never Sleeps")
	tell.call(&"edit_npc_skill", [3, "statuses", ["sleepy"]])
	_check("status effects it cannot suffer", NpcRules.immunities(sheet) == (["sleepy"] as Array[String]))

	tell.call(&"add_attack", {"name": "Bite", "type": "hot"})
	_check("no two attacks share a name", sheet.attacks[1]["name"] == "Bite 2")
	tell.call(&"add_npc_skill", ["Heavy Hand", "Bite 2"])
	tell.call(&"add_npc_skill", ["Trick", "Bite 2"])
	tell.call(&"edit_npc_skill", [5, "text", "The target suffers sticky."])
	tell.call(&"edit_attack", [1, "name", "Spit"])
	tell.call(&"edit_attack", [1, "ranged", true])
	var attack := NpcRules.all_attacks(sheet)[1]
	_check("skills stay with a renamed attack", attack["name"] == "Spit" and attack["deal"] == 15 and attack["hit"] == 2 and attack["effects"] == "The target suffers sticky." and attack["ranged"])
	_check("and leave the others alone", NpcRules.all_attacks(sheet)[0]["deal"] == 10 and sheet.problems().is_empty())

	tell.call(&"add_npc_skill", "Recipe")
	tell.call(&"edit_npc_skill", [6, "option", 1])
	tell.call(&"add_spell", Rulebook.npc_spell(Rulebook.npc_part("spells", "Sneeze")))
	tell.call(&"add_spell", Rulebook.npc_spell(Rulebook.abilities("Loaves")[0]))
	_check("a spell asks for its choices", sheet.problems().size() == 2)
	tell.call(&"edit_spell", [0, "type", "cold"])
	tell.call(&"edit_spell", [0, "statuses", ["sticky"]])
	var spells := NpcRules.all_spells(sheet)
	_check("spells count level and skills", sheet.problems().is_empty() and spells[0]["deal"] == 15 and spells[1]["deal"] == 10 and spells[1]["type"] == "hot" and spells[1]["text"] == "Smells good.")
	tell.call(&"add_spell", Rulebook.npc_spell(Rulebook.npc_part("spells", "Flood")))
	_check("one too many, and above its level", sheet.problems().size() == 3)
	_dm.undo()
	_check("undo takes back one thing", sheet.spells.size() == 2 and sheet.problems().is_empty())

	tell.call(&"add_item", Rulebook.item(Rulebook.book()["weapons"][0]))
	tell.call(&"wear", [0, true])
	_check("some cannot use equipment", sheet.problems().size() == 1 and NpcRules.all_attacks(sheet).size() == 3)
	tell.call(&"species", "Cook")
	_check("others can for free", NpcRules.total(sheet, "equip") == 1 and sheet.problems().is_empty())
	tell.call(&"edit_item", [0, "quality", "Glazed"])
	tell.call(&"edit_item", [0, "quality_types", ["sour"]])
	_check("a rare item gives what it says", NpcRules.affinities(sheet)["sour"] == "resistant")
	tell.call(&"villain", "Burglar")
	tell.call(&"up", 4)
	_check("villains have points to spend", NpcRules.up(sheet) == 4)
	tell.call(&"add_npc_skill", "")
	tell.call(&"edit_npc_skill", [7, "title", "Sings"])
	tell.call(&"add_class", "Baker")
	tell.call(&"skill", ["Baker", "Crusty", 1])
	_check("skills of classes count as well, without what the class gives", NpcRules.skills_used(sheet) == 9 and sheet.most_hp() == 372)

	for page in NpcPages.PAGES.size():
		panel.turn_to(page)
		await _frames(4)
		_check("page %s has rows" % NpcPages.PAGES[page], (pages.get("_rows") as Node).get_child_count() > 3)
	panel.turn_to(NpcPages.NpcPage.ATTACKS)
	await _frames(4)
	var box := _box(pages, "attack0name")
	box.grab_focus()
	box.text = "Chomp"
	var next := _box(pages, "attack0text")
	next.grab_focus()
	await _frames(4)
	_check("what is typed is kept, and the next box stays open", sheet.attacks[0]["name"] == "Chomp" and root.gui_get_focus_owner() == _box(pages, "attack0text"))
	await _key(KEY_G)
	_check("letters go to the creator while writing", _dm.open and _dm.is_writing())
	root.gui_get_focus_owner().release_focus()

	var before := sheet.state()
	_dm.copy()
	_dm.paste(monster.global_position + Vector3(0.0, 0.0, 6.0))
	_check("a copy has all of it", _dm.chosen != monster and _dm.chosen.sheet.state() == before)
	_dm.change_sheet(_dm.chosen, &"edit_attack", [0, "damage", 0])
	_check("and shares nothing", sheet.state() == before)
	_dm.remove(_dm.chosen)
	await _main.call("change_map", "Open Land")
	await _main.call("change_map", "Valley")
	await _frames(30)
	_check("all of it is saved", _dm.creatures.size() == 1 and JSON.parse_string(JSON.stringify(_dm.creatures[0].sheet.state())) == JSON.parse_string(JSON.stringify(before))) # Files know no whole numbers.

	var older := {"level": 9, "dexterity": 8, "weapon": "Bite", "damage_bonus": 5, "hp_lost": 3}
	var loaded := CharacterSheet.starting((_dm.creatures[0].get("_model") as CreatureModel).sheet, true)
	loaded.apply(Rulebook.start_of("Thornmaw"))
	loaded.apply(older)
	_check("an older sheet loads and keeps the new kit", loaded.level == 9 and loaded.species == "Crumb" and loaded.attacks[0]["name"] == "Bite")
	older["weapon"] = "Claw"
	older["damage_bonus"] = 7
	loaded.apply(older)
	_check("and what somebody typed over the weapon", loaded.attacks.size() == 1 and loaded.attacks[0]["name"] == "Claw" and loaded.attacks[0]["damage"] == 7)
	loaded.apply({"attacks": [3, {"name": 5}], "npc_skills": [{"option": "x"}], "vulnerable": [1], "spells": "no"})
	_check("a damaged one does no harm", loaded.attacks.size() == 1 and loaded.npc_skills.size() == 1 and loaded.vulnerable.is_empty() and NpcRules.all_attacks(loaded).size() == 1)

	Rulebook._book = {} # Nobody has to have a rulebook.
	var plain := _dm.add("Spindlejaw", player.global_position + Vector3(-9.0, 0.0, 0.0))
	_dm.choose(plain)
	_dm.open_sheet(plain)
	_dm.change_sheet(plain, &"add_attack", {"name": "Stomp"})
	_dm.change_sheet(plain, &"add_npc_skill", "")
	for page in NpcPages.PAGES.size():
		panel.turn_to(page)
		await _frames(4)
	_check("without a rulebook it still works", plain.sheet.problems().is_empty() and NpcRules.all_attacks(plain.sheet).size() == 2 and plain.sheet.most_hp() == 60)


## Sheets from pictures made in Fultimator. Real pictures are full of names from the books, so they are in `rules/samples`,
## which Git ignores, with what each must give in `expected.json`. Without them only the parts are tested.
func _test_import() -> void:
	_check("numbers are read through lookalike letters", PictureWords.number("dlO") == 10 and PictureWords.number("I2") == 12 and PictureWords.number("-") == -1)
	_check("names are recognized although misread", PictureWords.likeness("MIRA V0SS", "Mira Voss") == 1.0 and PictureWords.likeness("Thom of Dusk", "Thorn of Dusk") > 0.8 and PictureWords.likeness("Staff", "Sword") < 0.6)
	_check("dice of an attack are read", FultimatorPicture._check_in("Bite [DEX + lNS) +2") == ["dexterity", "insight", 2] and FultimatorPicture._check_in("Bite MIG+MIG") == ["might", "might", 0] and FultimatorPicture._check_in("a claw") == [])
	_check("a stroke read as a 1 is found", FultimatorPicture._now_and_most("MP 40157", 42) == Vector2i(40, 57) and FultimatorPicture._now_and_most("IP 5/8", 6) == Vector2i(5, 8) and FultimatorPicture._now_and_most("HP", 6).y == -1)
	await _key(KEY_G)
	await _frames(3)
	var beast := _dm.add("Thornmaw", (_main.get_node("Player") as Player).global_position + Vector3(6.0, 0.0, 0.0))
	var made := FultimatorPicture.new()
	made.title = "Grumbler"
	made.is_npc = true
	made.doubts.append("One small thing.")
	made.sheet = CharacterSheet.new()
	made.sheet.is_npc = true
	made.sheet.level = 20
	made.sheet.might = 12
	var before := beast.state()
	_dm.open_sheet(beast)
	_dm.import_sheet(beast, made)
	_check("an NPC takes over the numbers and the name", beast.title == "Grumbler" and beast.sheet.might == 12 and beast.sheet.level == 20 and beast.sheet.most_hp() == 100)
	_check("doubts are shown on the sheet", _dm._sheet._said.visible and _dm._sheet._said_words.text.contains("One small thing."))
	_dm.undo()
	await _frames(2)
	beast = _dm.creatures[0]
	_check("one undo takes it back", beast.title == before["title"] and beast.sheet.state() == before["sheet"])
	var player := _main.get_node("Player") as Player
	var kept := player.sheet.state()
	_dm.import_sheet(player, made)
	_check("an NPC does not fit on a player's sheet", player.sheet.state() == kept)
	made.is_npc = false
	made.sheet.is_npc = false
	_dm.import_sheet(player, made)
	_check("a player's picture does", player.sheet.might == 12 and not player.sheet.is_npc)
	_dm.undo()
	var why: Array[String] = []
	_check("other pictures are refused with a reason", FultimatorPicture.read(ProjectSettings.globalize_path("res://art/brush.png"), why) == null and why.size() == 1)
	var folder := ProjectSettings.globalize_path("res://rules/samples/")
	if not FileAccess.file_exists(folder + "expected.json") or OS.get_name() != "Windows":
		print("  (no sample pictures here, so none were read)")
		return
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "expected.json"))
	for place: String in expected:
		why = []
		var picture := FultimatorPicture.read(folder + place, why)
		var wrong: Array[String] = []
		for what: String in expected[place]:
			var got: Variant = null
			if picture != null:
				got = picture.title if what == "title" else picture.sheet.call(what) if picture.sheet.has_method(what) else picture.sheet.get(what)
				if got is Array:
					got = got.map(func(one: Dictionary) -> String: return one["name"])
			if JSON.parse_string(JSON.stringify(got)) != expected[place][what]:
				wrong.append("%s is %s" % [what, got])
		_check("%s is read right %s" % [place, wrong], picture != null and wrong.is_empty())


func _box(pages: Node, key: String) -> LineEdit:
	for box: LineEdit in pages.find_children("*", "LineEdit", true, false):
		if box.get_meta(&"key", "") == key:
			return box
	return null


## Every page of the adversary creator, with the biggest monster in it.
func _take_npc_pictures() -> void:
	var player := _main.get_node("Player") as Player
	await _key(KEY_G)
	_dm.choose(_dm.add("Spindlejaw", player.global_position + Vector3(5.0, 0.0, 0.0)))
	_dm.open_sheet(_dm.chosen)
	var sheet := Image.create_empty(1860, 1580, false, Image.FORMAT_RGB8)
	for page in NpcPages.PAGES.size():
		(_dm.get("_sheet") as SheetPanel).turn_to(page)
		await _frames(20)
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(picture, Rect2i(340, 90, 620, 790), Vector2i(page % 3 * 620, page / 3 * 790))
	sheet.save_jpg("res://test_output/small/npc_pages.jpg", 0.85)


## An NPC and a player filled from the sample pictures, through the same steps as a click on the button.
func _take_import_picture() -> void:
	var player := _main.get_node("Player") as Player
	await _key(KEY_G)
	var importer := _dm.get("_import") as SheetImport
	var both := Image.create_empty(1240, 860, false, Image.FORMAT_RGB8)
	var index := 0
	for one: Array in [[_dm.add("Thornmaw", player.global_position + Vector3(5.0, 0.0, 0.0)), "npc_light.png"], [player, "player_dark.png"]]:
		_dm.open_sheet(one[0])
		importer.read(one[0], ProjectSettings.globalize_path("res://rules/samples/" + one[1]))
		while importer.is_reading():
			await process_frame
		await _frames(20)
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		both.blit_rect(picture, Rect2i(340, 40, 610, 860), Vector2i(index * 620, 0))
		index += 1
	both.save_jpg("res://test_output/small/import.jpg", 0.85)


func _take_sheet_picture() -> void:
	var player := _main.get_node("Player") as Player
	await _key(KEY_G)
	_dm.choose(_dm.add("Thornmaw", player.global_position + Vector3(5.0, 0.0, 0.0)))
	_dm.encounters.append("Ambush")
	_dm.open_encounter("Ambush")
	_dm.open_sheet(player)
	_dm.choose(_dm.creatures[0])
	await _frames(60)
	var picture := root.get_texture().get_image()
	picture.resize(1200, 675, Image.INTERPOLATE_LANCZOS)
	picture.save_jpg("res://test_output/small/sheet.jpg", 0.85)
	if not Rulebook.is_there():
		return
	for change: Array in [[&"add_class", "Elementalist"], [&"skill", ["Elementalist", "Elemental Magic", 2]], [&"skill", ["Elementalist", "Cataclysm", 1]], [&"learn", ["Elementalist spells", "Ignis", true]], [&"add_item", Rulebook.item(Rulebook.book()["armor"][3])], [&"wear", [1, true]]]:
		_dm.change_sheet(player, change[0], change[1])
	_dm.choose(null)
	_dm.open_sheet(player)
	var sheet := Image.create_empty(1650, 720, false, Image.FORMAT_RGB8)
	for page in [1, 2, 3]:
		(_dm.get("_sheet") as SheetPanel).turn_to(page)
		await _frames(20)
		picture = root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(picture, Rect2i(350, 90, 610, 720), Vector2i((page - 1) * 550, 0))
	sheet.save_jpg("res://test_output/small/sheet_pages.jpg", 0.85)


## Several at once: chosen with a box, moved, hidden, copied, pasted and removed, on the map and in a fight.
func _test_groups() -> void:
	var player := _main.get_node("Player") as Player
	await _main.call("change_map", "Open Land")
	await _frames(30)
	var start := player.global_position
	await _key(KEY_G)
	await _frames(60)
	_dm.look_down(true)
	await _frames(120)
	var land: MapLand = _main.get_node("Map").terrain
	var places: Array[Vector2] = [Vector2(-3.0, -4.0), Vector2(0.0, -4.0), Vector2(3.0, -4.0), Vector2(0.0, 5.0)]
	for index in places.size():
		var spot := Vector3(start.x + places[index].x, 0.0, start.z + places[index].y)
		spot.y = land.height_at(spot.x, spot.z)
		_dm.add(["Thornmaw", "Beatrice", "Small", "Medium"][index], spot)
	await _frames(20)
	var three: Array[Creature] = _dm.creatures.slice(0, 3)
	await _drag(_seen(three[0]) + Vector2(-60.0, -70.0), _seen(three[2]) + Vector2(60.0, 60.0))
	_check("a box chooses those inside it (%d)" % _dm.picked.size(), _dm.picked.size() == 3 and not _dm.creatures[3] in _dm.picked)
	var before: Array[Vector3] = []
	for one in three:
		before.append(one.global_position)
	await _drag(_seen(three[1]), _seen(three[1]) + Vector2(80.0, -60.0))
	_check("they set off together", three.all(func(one: Creature) -> bool: return one.is_walking()))
	await _frames(500)
	var shift: Vector3 = three[1].global_position - before[1]
	_check("and keep their distance (%.1f m along)" % shift.length(), shift.length() > 1.0 and _flat(three[0].global_position - before[0], shift) < 0.3 and _flat(three[2].global_position - before[2], shift) < 0.3)
	await _key(KEY_Z, true)
	await _frames(5)
	_check("undo puts all of them back", _flat(three[0].global_position, before[0]) < 0.05 and _flat(three[2].global_position, before[2]) < 0.05)
	_dm.choose_all(three)
	await _key(KEY_H)
	_check("H hides them all", three.all(func(one: Creature) -> bool: return one.secret))
	await _key(KEY_H)
	_check("and shows them again", not three.any(func(one: Creature) -> bool: return one.secret))
	await _key(KEY_C, true)
	await _move(_dm.camera.unproject_position(start + Vector3(0.0, 0.0, 1.0)), Vector2.ONE)
	await _key(KEY_V, true)
	await _frames(5)
	_check("copies are pasted and chosen", _dm.creatures.size() == 7 and _dm.picked.size() == 3 and not three[0] in _dm.picked)
	_check("with names of their own (%s)" % _dm.creatures[4].title, _dm.creatures[4].title == "Thornmaw 2")
	_check("standing as the first ones do", _flat(_dm.creatures[6].global_position - _dm.creatures[4].global_position, before[2] - before[0]) < 0.1)
	await _key(KEY_DELETE)
	_check("Delete removes them all", _dm.creatures.size() == 4)
	await _key(KEY_Z, true)
	_check("undo brings them back", _dm.creatures.size() == 7)
	await _key(KEY_A, true)
	_check("Ctrl+A chooses everybody", _dm.picked.size() == 7)
	var one := _dm.creatures[0]
	_dm.choose_all([_dm.creatures[1]])
	await _button(_seen(one), true, true)
	await _button(_seen(one), false, true)
	_check("Shift+click adds one", _dm.picked.size() == 2 and one in _dm.picked)

	# The same in a fight, where everybody ends on a square of their own.
	_dm.add_encounter()
	_dm.add("Large", start + Vector3(4.0, 0.0, -7.0))
	_check("a fight begins", _dm.begin_combat(_dm.encounter))
	await _frames(200)
	_dm.choose_all(_dm.creatures.slice(0, 3))
	await _key(KEY_C, true)
	_dm.paste(start + Vector3(0.0, 0.0, -6.0))
	await _frames(10)
	_check("copies join the fight, each on a square", _dm.creatures.size() == 11 and _dm.picked.all(func(copy: Creature) -> bool: return _is_snapped(copy)) and _nobody_shares())
	_dm.send_all(_dm.picked, _dm.chosen, _dm.chosen.global_position + Vector3(-4.5, 0.0, 3.0))
	await _frames(500)
	_check("a group moves over the squares", _dm.picked.all(func(copy: Creature) -> bool: return _is_snapped(copy)) and _nobody_shares())
	_dm.end_combat()

	# Nobody shares a place outside of a fight either.
	var two := _dm.creatures.slice(0, 2)
	_dm.send(two[0], two[1].place_now())
	_check("nobody is sent onto somebody else (%.1f m apart)" % _flat(two[0].place_now(), two[1].place_now()), _flat(two[0].place_now(), two[1].place_now()) > 1.2)

	# Around a wall instead of through it.
	await _main.call("change_map", "Tarnholm")
	await _frames(20)
	var inn := (_main.get_node("Map/Buildings/The Silver Pike") as Node3D).global_transform
	var walker := _dm.add("Medium", inn * Vector3(0.0, 0.2, 0.0))
	await _frames(5)
	var outside := inn * Vector3(0.0, 0.0, 9.0)
	outside.y = (_main.get_node("Map").terrain as MapLand).height_at(outside.x, outside.z)
	var way := _dm.combat.way_outside(_main.get_node("Map"), walker, outside)
	print("      out of the inn past %d corners" % way.size())
	_dm.send(walker, outside)
	await _frames(1500)
	_check("somebody finds the way out of the inn (%.1f m off)" % _flat(walker.global_position, outside), _flat(walker.global_position, outside) < 0.2)


## Drags a player's character to the free square nearest to somewhere beside it.
func _drag_player(player: Player, shift: Vector3, what: String) -> void:
	var goal := _dm.combat.place_near(player.global_position + shift, player)
	await _drag(_seen_player(player), _dm.camera.unproject_position(goal))
	await _frames(300)
	_check("%s (%.2f m off)" % [what, _flat(player.global_position, goal)], _flat(player.global_position, goal) < 0.12 and shift.length() > 1.0)


func _seen_player(player: Player) -> Vector2:
	return _dm.camera.unproject_position(player.global_position + Vector3.UP * 1.0)


func _nobody_shares() -> bool:
	var seen: Dictionary[Vector2i, bool] = {}
	for one in _dm.creatures:
		if one.is_hidden():
			continue
		for cell in CombatGrid.squares_of(CombatGrid.base_at(one.global_position, one.squares), one.squares):
			if seen.has(cell):
				return false
			seen[cell] = true
	return true


## Dice land, are read, and are fair. They also come to rest on every map.
func _test_dice() -> void:
	var player := _main.get_node("Player") as Player
	var rolls: Array[Vector2i] = []
	var catch := func(found: Array[Vector2i]) -> void: rolls.assign(found)
	_dm.dice.rolled.connect(catch)
	await _main.call("change_map", "Open Land")
	await _key(KEY_G)
	await _frames(60)
	var panel := _dm.get("_dice_panel") as DicePanel
	panel.add(20, 1)
	panel.add(6, 2)
	(panel.get("_roll") as Button).pressed.emit()
	_check("dice are thrown", _dm.dice.is_rolling)
	await _until_read()
	_check("three dice have a result %s" % [rolls], rolls.size() == 3 and (panel.get("_total") as Label).text == "%d" % (rolls[0].y + rolls[1].y + rolls[2].y) and (panel.get("_result") as Control).visible)
	_check("and each shows its own number", _dm.dice.shown().map(func(one: Dictionary) -> int: return one["result"]) == rolls.map(func(roll: Vector2i) -> int: return roll.y) and _dm.dice.shown().all(func(one: Dictionary) -> bool: return one["time"] > 0.0 and one["places"].size() == 1))
	# A bonus and a multiplier, a D100, and a secret.
	panel.call("_on_die_input", _right_click(), 20)
	panel.set_bonus(5)
	panel.set_times(2)
	panel.throw()
	await _until_read()
	_check("a bonus and a multiplier count (%s)" % (panel.get("_total") as Label).text, rolls.size() == 2 and (panel.get("_total") as Label).text == "%d" % ((rolls[0].y + rolls[1].y) * 2 + 5))
	panel.set_bonus(0)
	panel.set_times(1)
	_dm.roll({100: 3, 10: 1} as Dictionary[int, int])
	_check("a D100 is thrown as two dice", (_dm.dice.get("_dice") as Array).size() == 7)
	await _until_read()
	_check("but has one result %s" % [rolls], _dm.dice.shown()[1]["places"].size() == 2 and _dm.dice.shown().size() == 4 and rolls.size() == 4 and rolls.all(func(roll: Vector2i) -> bool: return roll.y >= 1 and roll.y <= roll.x))
	panel.set_secret(true)
	panel.throw()
	await _frames(5)
	var result := panel.get("_result") as Control
	_check("the DM sees a secret roll", _dm.dice.is_secret and _dm.dice.visible and result.is_visible_in_tree())
	_dm.add_encounter()
	_dm.add("Medium", player.global_position + Vector3(-3.0, 0.0, 0.0))
	_dm.begin_combat(_dm.encounter)
	await _key(KEY_G)
	await _until_read()
	await _frames(5)
	_check("the players do not, nor its result", not _dm.open and panel.is_visible_in_tree() and not _dm.dice.visible and not result.is_visible_in_tree())
	panel.throw()
	_check("players roll in the open", not _dm.dice.is_secret and _dm.dice.visible and result.is_visible_in_tree())
	await _key(KEY_G)
	_dm.end_combat()
	panel.set_secret(false)
	# 400 of each number on average, for every kind of die.
	for sides in DiceTable.KINDS:
		var counts: Dictionary[int, int] = {}
		for index in 400 * sides:
			var value := _dm.dice.pick(sides)
			counts[value] = counts.get(value, 0) + 1
		var off := 0.0
		for value in range(1, sides + 1):
			off += pow(counts.get(value, 0) - 400.0, 2.0) / 400.0
		var limit := (sides - 1) + 5.0 * sqrt(2.0 * (sides - 1)) + 8.0 # A fair generator practically always passes.
		_check("a D%d is fair (%.1f, at most %.1f)" % [sides, off, limit], off < limit and counts.size() == sides and counts.keys().min() == 1 and counts.keys().max() == sides)
	for title: String in _main.get("_maps"):
		await _main.call("change_map", title)
		await _frames(20)
		_dm.add_encounter()
		_dm.add("Medium", player.global_position + Vector3(-3.0, 0.0, 0.0))
		_dm.begin_combat(_dm.encounter)
		await _frames(60)
		rolls.clear()
		_dm.roll({2: 1, 4: 1, 6: 1, 8: 1, 10: 1, 12: 1, 20: 1, 100: 1} as Dictionary[int, int])
		var time := await _until_read()
		_check("%s: eight dice come to rest in %.1f s %s" % [title, time, rolls.map(func(roll: Vector2i) -> int: return roll.y)], rolls.size() == 8 and rolls.all(func(roll: Vector2i) -> bool: return roll.y >= 1 and roll.y <= roll.x))
		_check("%s: nobody waits longer than 3.5 seconds for them (%.1f)" % [title, _dm.dice.get("_time")], float(_dm.dice.get("_time")) < 3.55)
		_dm.end_combat()
	_dm.dice.rolled.disconnect(catch)


func _right_click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	return event


func _until_read() -> float:
	var waited := 0
	while _dm.dice.is_rolling and waited < 900:
		await physics_frame
		waited += 1
	return waited / 60.0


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
		if title == "Tarnholm":
			var inn := (_main.get_node("Map/Buildings/The Silver Pike") as Node3D).global_position
			player.place_at(inn + Vector3(0.0, 0.3, 0.0))
			await _frames(30)
			_dm.add_encounter()
			_dm.add("Medium", player.global_position + Vector3(2.0, 0.0, 0.0))
			good = _dm.begin_combat(_dm.encounter)
			await _frames(150)
			_check("inside the inn: %d squares, and the roof is cut away %s" % [_dm.combat.grid.cells.size(), _dm.get("_note")], good and _dm.combat.roof.z > 0.0 and absf(player.global_position.y - inn.y) < 0.6)
			if good:
				_dm.end_combat()


func _test_turns() -> void:
	# The order alone, without anybody on a map.
	var order: Array[String] = []
	var people: Array[Battle.Fighter] = []
	for one: Array in [["a", 0, 1, 0], ["b", 0, 1, 5], ["boss", 1, 3, 9], ["rat", 1, 1, 12], ["cat", 2, 1, 20]]:
		var made := Battle.Fighter.new()
		made.key = one[0]
		made.side = one[1]
		made.turns = one[2]
		made.initiative = one[3]
		people.append(made)
	var plain := Battle.new()
	plain.start(true, people)
	for index in 6:
		order.append("%d%s" % [plain.round, plain.current])
		plain.end_turn(people)
	order.append("%d%s" % [plain.round, plain.current])
	_check("sides alternate, and the larger one finishes the round %s" % [order], order == (["1b", "1rat", "1a", "1boss", "1boss", "1boss", "2b"] as Array[String]))
	_check("nobody hands a turn to the other side", not plain.hand_to("boss", people))
	plain.end_turn(people)
	_check("but to their own", plain.hand_to("boss", people) and plain.current == "boss")
	people[2].able = false
	plain.tend(people)
	_check("the fallen lose their turn", plain.current != "boss" and plain.current != "")
	people[3].able = false
	plain.tend(people)
	_check("a side that has fallen ends it", plain.current == "" and plain.winner(people) == Battle.Side.HEROES)
	_check("two sixes are critical, two ones a fumble", ActionRules.judge([Vector2i(8, 6), Vector2i(8, 6)] as Array[Vector2i], 0)["critical"] and not ActionRules.judge([Vector2i(8, 5), Vector2i(8, 5)] as Array[Vector2i], 0)["critical"] and not ActionRules.reaches(ActionRules.judge([Vector2i(8, 1), Vector2i(8, 1)] as Array[Vector2i], 50), 5))
	_check("words are understood", Rulebook.read("res://tests/rulebook_sample/rulebook.json") and ActionRules.statuses_in("Ouch. The target suffers sticky.") == (["sticky"] as Array[String]) and ActionRules.statuses_in("The target suffers sticky or sleepy.").is_empty() and ActionRules.healing_in("Recover 40 HP, 50 from level 20, 60 from level 40.", 25) == 50)

	# A real fight.
	var player := _main.get_node("Player") as Player
	await _main.call("change_map", "Moor")
	await _frames(30)
	_dm.turns.free = false
	var turns := _dm.turns
	var battle := turns.battle
	await _key(KEY_G)
	_dm.add_encounter()
	var foe := _dm.add("Thornmaw", player.global_position + Vector3(1.5, 0.0, -4.5))
	var ghost := _dm.add("Medium", player.global_position + Vector3(6.0, 0.0, -4.5))
	_dm.set_secret(ghost, true)
	foe.sheet.apply({"species": "Dough", "rank": "Double", "npc_skills": []})
	_dm.open_encounter("")
	var witness := _dm.add("Small", player.global_position + Vector3(-4.5, 0.0, 0.0))
	_check("combat starts", _dm.begin_combat(_dm.encounters[0]))
	await _frames(200)
	_check("nobody has a turn before the initiative", turns.current() == null and not turns.may_move(player) and not battle.started)
	await _key(KEY_G)
	_check("the players can roll it", (turns.get("_bar") as TurnBar).is_visible_in_tree())
	((turns.get("_bar") as TurnBar).get("_roll") as Button).pressed.emit()
	_check("with their Dexterity and Insight", _dm.dice.is_rolling)
	_force(8, 7)
	_check("heroes who reach %d go first" % turns.highest_initiative(), battle.heroes_first and turns.current() == player and battle.round == 1)
	_check("two turns for the higher rank, none for who stands by", Battle.find(turns.key_of(foe), turns.fighters()).turns == 2 and turns.side_of(witness) == Battle.Side.NOBODY)
	_check("the menu is there", (turns.get("_menu") as ActionMenu).is_visible_in_tree())

	# Moving once, and then no more.
	_dm.combat.put_player(player, _dm.combat.place_near(foe.global_position + Vector3(0.0, 0.0, 4.5), player))
	await _frames(5)
	_check("the foe is %d squares away" % _dm.combat.distance(player, foe), _dm.combat.distance(player, foe) == 3)
	turns.prepare(ActionRules.attacks_of(player.sheet)[0])
	_check("too far to strike", turns.why_not(foe) == "too far" and turns.missing() != "")
	turns.put_back()
	_check("a move", _dm.send_player(player, _dm.combat.place_near(foe.global_position + Vector3(0.0, 0.0, 1.5), player)))
	await _frames(240)
	_check("only one each turn", not _dm.send_player(player, _dm.combat.place_near(foe.global_position + Vector3(0.0, 0.0, 4.5), player)) and _dm.combat.distance(player, foe) == 1)

	# An attack: the higher die and the damage of the weapon.
	turns.prepare(ActionRules.attacks_of(player.sheet)[0])
	await _click(_seen(foe))
	_check("a click aims at the foe", turns.targets == ([foe] as Array[Node3D]))
	_check("the players cannot aim at who is hidden", turns.why_not(ghost) == "unseen")
	turns.confirm()
	_force(8, 5)
	_check("a hit costs HP (%d)" % foe.sheet.hp_lost, foe.sheet.hp_lost == 8 + player.sheet.attack_damage() and battle.acted)
	turns.prepare(ActionRules.guard(player.sheet))
	turns.confirm()
	_check("one action each turn", not turns.is_guarding(player))
	turns.end_turn()
	_check("then the foes", turns.current() == foe and not turns.may_command(foe))
	_check("the hidden one goes unnamed", not _words_of(turns.get("_bar") as Control).contains(ghost.title))
	turns.end_turn()
	_check("players cannot end a foe's turn", turns.current() == foe)

	# The DM's side, undo, status effects and affinities.
	await _key(KEY_G)
	var hp := player.sheet.hp()
	var bite: Dictionary = ActionRules.attacks_of(foe.sheet)[0]
	bite["statuses"] = ["sticky"]
	turns.prepare(bite)
	turns.press_on(player)
	turns.confirm()
	_force(8, 7)
	_check("the foe strikes back", player.sheet.hp() == hp - 8 - int(bite["damage"]) and player.sheet.statuses == ["sticky"])
	_check("a status effect makes a die smaller", player.sheet.die("dexterity") == maxi(player.sheet.dexterity - 2, 6) and player.sheet.defense() < player.sheet.dexterity + 1)
	_dm.undo()
	_check("undo takes all of it back", player.sheet.hp() == hp and player.sheet.statuses.is_empty() and not battle.acted and turns.current() == foe)
	turns.prepare(bite)
	turns.press_on(player)
	turns.confirm()
	_force(1, 1)
	_check("a fumble misses", player.sheet.hp() == hp and battle.acted)
	turns.act_again()
	turns.prepare(ActionRules.guard(foe.sheet))
	turns.confirm()
	_check("guarding resists, but not what one is Vulnerable to", ActionRules.takes(foe.sheet, "cold", true) == "resistant" and ActionRules.takes(foe.sheet, "hot", true) == "" and ActionRules.takes(foe.sheet, "hot", false) == "vulnerable" and turns.is_guarding(foe))
	turns.end_turn()
	_check("both of the foes' turns come before the round ends", battle.round == 1 and turns.side_of(turns.current()) == Battle.Side.FOES)
	while turns.current() != player:
		turns.end_turn()
	_check("round two", battle.round == 2 and not turns.is_guarding(foe))

	# Spells, items and hindering.
	player.sheet.learned = {"Loaves": ["Hot Bun"]}
	var before := foe.sheet.hp()
	var mp := player.sheet.mp()
	var spell: Dictionary = ActionRules.spells_of(player.sheet)[0]
	turns.prepare(spell)
	turns.press_on(foe)
	turns.confirm()
	_force(8, 6)
	_check("a spell costs MP and finds a weakness", player.sheet.mp() == mp - 10 and before - foe.sheet.hp() == (8 + 5) * 2)
	turns.act_again()
	player.sheet.change(&"hp", 5)
	turns.prepare(ActionRules.supplies()[0])
	turns.press_on(player)
	turns.confirm()
	_check("an item heals and costs IP", player.sheet.hp() == mini(55, player.sheet.most_hp()) and player.sheet.ip() == player.sheet.most_ip() - 3)
	turns.act_again()
	turns.prepare(ActionRules.hinder())
	turns.press_on(foe)
	turns.confirm()
	_force(6, 5)
	_check("hindering leaves a status effect", foe.sheet.statuses.size() == 1)
	_check("studying tells more for a better result", ActionRules.learned_from(foe.sheet, 9).is_empty() and ActionRules.learned_from(foe.sheet, 16).size() > ActionRules.learned_from(foe.sheet, 10).size())
	turns.act_again()
	turns.prepare(ActionRules.objective())
	turns.confirm()
	_check("undo stops dice that still roll", _dm.dice.is_rolling)
	_dm.undo()
	_check("and nothing comes of them", not _dm.dice.is_rolling and not battle.acted)
	await _frames(30)

	# The end.
	foe.sheet.change(&"hp", 1)
	ghost.sheet.change(&"hp", 0)
	turns.act_again()
	turns.prepare(ActionRules.attacks_of(player.sheet)[0])
	turns.press_on(foe)
	turns.confirm()
	_force(8, 8)
	_check("the last foe falls, and nobody goes on", foe.sheet.hp() == 0 and turns.current() == null and battle.winner(turns.fighters()) == Battle.Side.HEROES)
	_dm.call_off_combat()
	await _frames(10)
	_check("everything can be put back", foe.sheet.hp_lost == 0 and not battle.started and player.sheet.ip_lost == 0)
	_check("and the menu is gone", not (turns.get("_menu") as ActionMenu).visible and not (turns.get("_bar") as TurnBar).visible)


## Free attacks: after a skill that costs HP, by an ally, as an answer to a foe, and after something else.
func _test_follows() -> void:
	_check("the sample is read", Rulebook.read("res://tests/rulebook_sample/rulebook.json"))
	_check("only real free attacks are understood", ActionRules.follow_in("Action: a free attack with one disabled weapon module.").is_empty() and ActionRules.follow_in("Spend 10 MP for a free attack.").is_empty() and ActionRules.follow_in("Put it on them by a harmless free attack.").is_empty())
	var words := ActionRules.follow_in("The weapon deals hot, cold or sour damage. If it is yours, make a free attack with it.")
	_check("a choice of damage is found", words["types"] == ["hot", "cold", "sour"] and words["who"] == "self" and not words["no_high"])
	_check("and what falling grants", ActionRules.follow_in("At 0 HP it makes one last free attack.")["when"] == "falls" and ActionRules.follow_in("After a melee attack misses it, it makes a free attack against the attacker.")["when"] == "missed")

	var player := _main.get_node("Player") as Player
	await _main.call("change_map", "Moor")
	await _frames(30)
	_dm.turns.free = false
	var turns := _dm.turns
	var battle := turns.battle
	await _key(KEY_G)
	_dm.add_encounter()
	var foe := _dm.add("Thornmaw", player.global_position + Vector3(1.5, 0.0, -4.5))
	foe.sheet.apply({"species": "Dough", "level": 30, "npc_skills": []})
	_dm.open_encounter("")
	var friend := _dm.add("Medium", player.global_position + Vector3(-4.5, 0.0, 0.0))
	friend.side = "hero"
	player.sheet.classes = {"Baker": {"skills": {"Hot Temper": 3, "Dinner Bell": 2, "Slap Back": 1, "Second Helping": 1}, "choice": "hp"}}
	player.sheet.level = 20
	_dm.begin_combat(_dm.encounters[0])
	await _frames(200)
	turns.roll_initiative()
	_force(8, 8)
	while turns.current() != player and turns.current() != null:
		turns.hand_to(turns.key_of(player))
		if turns.current() != player:
			turns.end_turn()
	_dm.combat.put_player(player, _dm.combat.place_near(foe.global_position + Vector3(0.0, 0.0, 1.5), player))
	await _frames(5)
	_check("the player stands before the foe", turns.current() == player and _dm.combat.distance(player, foe) == 1)
	var skills := ActionRules.skills_of(player.sheet)
	_check("only skills that take an action are in the list", skills.map(func(one: Dictionary) -> String: return one["name"]) == ["Hot Temper", "Dinner Bell"])

	# HP for damage, then the strike.
	var weapon: Dictionary = ActionRules.attacks_of(player.sheet)[0]
	var hp := player.sheet.hp()
	var before := foe.sheet.hp()
	turns.prepare(skills[0])
	turns.confirm()
	_force_one(6, 5)
	_check("the skill costs what was rolled", player.sheet.hp() == hp - 5 and battle.acted and before == foe.sheet.hp())
	_check("and a free attack is ready", turns.act.get("free", false) and turns.doer() == player and turns.act["type"] == "hot" and int(turns.act["damage"]) == int(weapon["damage"]) + 5 + 3)
	turns.press_on(foe)
	turns.confirm()
	_force(8, 8)
	_check("it strikes with the extra damage (%d)" % (before - foe.sheet.hp()), before - foe.sheet.hp() == ActionRules.suffered(8 + int(weapon["damage"]) + 8, ActionRules.takes(foe.sheet, "hot", false)))
	_check("only once", turns.next_follow().is_empty() and turns.act.is_empty())
	_dm.undo()
	_check("undo gives the free attack back", foe.sheet.hp() == before and not turns.next_follow().is_empty() and player.sheet.hp() == hp - 5)
	turns.skip_follow()
	_check("it can be skipped", turns.next_follow().is_empty() and battle.acted)
	_check("another one is offered after acting", turns.offers().size() == 1)
	turns.take_offer(turns.offers()[0])
	_check("and taken once each turn", turns.act.get("free", false) and turns.offers().is_empty())
	turns.skip_follow()
	turns.act_again()
	player.sheet.change(&"hp", 3)
	turns.prepare(skills[0])
	turns.confirm()
	_force_one(6, 6)
	_check("whoever falls for it does not strike", player.sheet.hp() == 0 and battle.follows.is_empty())
	_dm.undo()
	player.sheet.change(&"hp", 999)

	# Somebody else strikes.
	turns.prepare(skills[1])
	_check("the caller cannot choose themselves", turns.why_not(player) != "" and turns.why_not(friend) == "")
	turns.press_on(friend)
	turns.confirm()
	_check("the ally strikes, the higher die counts for nothing", turns.doer() == friend and turns.act["no_high"] and int(turns.act["bonus"]) == int(ActionRules.attacks_of(friend.sheet)[0]["bonus"]) + 2 and turns.current() == player)
	turns.skip_follow()
	turns.end_turn()

	# An answer to a foe.
	while turns.current() != foe and turns.current() != null:
		turns.end_turn()
	var bite: Dictionary = ActionRules.attacks_of(foe.sheet)[0]
	bite["bonus"] = 0
	turns.prepare(bite)
	turns.press_on(player)
	turns.confirm()
	_force(8, 7)
	_check("an odd result is not answered", battle.follows.is_empty())
	turns.act_again()
	turns.prepare(bite)
	turns.press_on(player)
	turns.confirm()
	_force(8, 6)
	_check("an even one is, at the attacker alone", turns.speaker() == player and turns.targets == ([foe] as Array[Node3D]) and turns.why_not(friend) != "" and turns.act["no_high"])
	await _key(KEY_G)
	_check("the player decides about it on their own screen", turns.may_command(turns.speaker()) and not turns.may_command(foe) and (turns.get("_menu") as ActionMenu).is_visible_in_tree())
	before = foe.sheet.hp()
	turns.confirm()
	_force(8, 8)
	_check("and it hurts", before - foe.sheet.hp() == int(weapon["damage"]) and turns.current() == foe and battle.follows.is_empty())
	await _key(KEY_G)
	turns.end_turn()
	_check("the round goes on", turns.current() != foe and turns.current() != null)


func _force_one(sides: int, result: int) -> void:
	_dm.dice.clear()
	_dm.call("_dice_rolled", [Vector2i(sides, result)] as Array[Vector2i])


## Lets the dice under way show these two numbers.
func _force(one: int, two: int) -> void:
	_dm.dice.clear()
	_dm.call("_dice_rolled", [Vector2i(8, one), Vector2i(8, two)] as Array[Vector2i])


func _words_of(holder: Control) -> String:
	var words := ""
	for part: Control in holder.find_children("*", "Control", true, false):
		if part is Label or part is Button:
			words += str(part.get("text")) + "\n"
	return words


## A turn as the player sees it, choosing a target, what came of it, and the DM's view of a monster's turn.
func _take_turn_pictures() -> void:
	var atmosphere := _main.get_node("Atmosphere")
	var player := _main.get_node("Player") as Player
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", 0, true)
	await _main.call("change_map", "Moor")
	atmosphere.call("set_mood", 0, true)
	_main.call("change_character", "Jericho")
	await _frames(30)
	var start := player.global_position
	_main.call("show_dm_screen", true)
	_dm.add_encounter()
	for foe: Array in [["Thornmaw", 1.0, -3.0], ["Thornmaw", -3.0, -6.0], ["Spindlejaw", 4.5, -7.5]]:
		_dm.add(foe[0], start + Vector3(foe[1], 0.0, foe[2]), PI)
	_dm.begin_combat(_dm.encounter)
	_main.call("show_dm_screen", false)
	await _frames(260)
	var shots: Array[Image] = []
	_dm.turns.roll_initiative()
	_force(8, 8)
	await _frames(100)
	shots.append(root.get_texture().get_image())
	_dm.combat.put_player(player, _dm.combat.place_near(_dm.creatures[0].global_position + Vector3(0.0, 0.0, 1.5), player))
	_dm.turns.prepare(ActionRules.attacks_of(player.sheet)[0])
	_dm.turns.press_on(_dm.creatures[0])
	await _frames(30)
	shots.append(root.get_texture().get_image())
	_dm.turns.confirm()
	_force(8, 8)
	await _frames(28)
	shots.append(root.get_texture().get_image())
	_dm.turns.end_turn()
	_main.call("show_dm_screen", true)
	(_dm.get("_dice_panel") as DicePanel).forget()
	await _frames(100)
	shots.append(root.get_texture().get_image())
	var sheet := Image.create_empty(1600, 900, false, Image.FORMAT_RGB8)
	for index in shots.size():
		shots[index].convert(Image.FORMAT_RGB8)
		shots[index].resize(800, 450, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shots[index], Rect2i(0, 0, 800, 450), Vector2i(index % 2 * 800, index / 2 * 450))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/turns.jpg", 0.92)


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


## Preparing, just begun, the players' view, and fights inside the inn, and in a cave.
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
	await _main.call("change_map", "Tarnholm")
	player.place_at((_main.get_node("Map/Buildings/The Silver Pike") as Node3D).global_position + Vector3(0.0, 0.3, 0.0))
	await _frames(30)
	_main.call("show_dm_screen", true)
	_dm.add_encounter()
	_dm.add("Medium", player.global_position + Vector3(2.0, 0.0, 0.0))
	_dm.begin_combat(_dm.encounter)
	await _frames(260)
	shots.append(root.get_texture().get_image())
	for title: String in ["Underground"]:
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
	for index in shots.size():
		sheet.blit_rect(shots[index], Rect2i(Vector2i.ZERO, size), Vector2i(index % 2, index / 2) * size)
	PictureSaver.save(sheet, "combat")


func _take_move_pictures() -> void:
	var atmosphere := _main.get_node("Atmosphere")
	var player := _main.get_node("Player") as Player
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", 0, true)
	await _main.call("change_map", "Open Land")
	atmosphere.call("set_mood", 0, true)
	await _frames(30)
	var start := player.global_position
	_main.call("show_dm_screen", true)
	_dm.add_encounter()
	for foe: Array in [["Thornmaw", 1.0, -6.0], ["Thornmaw", -3.0, -7.0], ["Jericho", 3.5, -4.0], ["Spindlejaw", -5.0, -6.5]]:
		_dm.add(foe[0], start + Vector3(foe[1], 0.0, foe[2]), PI)
	_dm.begin_combat(_dm.encounter)
	await _frames(240)
	for step in 3:
		_dm.camera.zoom(1.0)
	var monster := _dm.creatures[3]
	_dm.choose(monster)
	await _frames(90)
	var shots: Array[Image] = [root.get_texture().get_image()]
	_dm.send(monster, _dm.combat.place_near(monster.global_position + Vector3(0.0, 0.0, -6.0), monster))
	await _frames(70)
	shots.append(root.get_texture().get_image())
	await _frames(200)
	_dm.choose_all(_dm.creatures.slice(0, 3))
	(_dm.get("_tags") as NameTags).box = Rect2(420.0, 200.0, 700.0, 420.0)
	await _frames(20)
	(_dm.get("_tags") as NameTags).box = Rect2()
	_main.call("show_dm_screen", false)
	await _frames(20)
	var goal := _dm.combat.place_near(player.global_position + Vector3(3.0, 0.0, -3.0), player)
	await _button(_seen_player(player), true)
	await _move(_dm.camera.unproject_position(goal), Vector2(60.0, 40.0))
	await _frames(20)
	shots.append(root.get_texture().get_image()) # A player holding their own piece.
	await _button(_dm.camera.unproject_position(goal), false)
	await _frames(120)
	var panel := _dm.get("_dice_panel") as DicePanel
	for sides in DiceTable.KINDS:
		panel.add(sides, 1)
	(panel.get("_roll") as Button).pressed.emit()
	while _dm.dice.is_rolling:
		await physics_frame
	await _frames(20)
	shots.append(root.get_texture().get_image())
	var size := shots[0].get_size()
	var sheet := Image.create_empty(size.x * 2, size.y * 2, false, shots[0].get_format())
	for index in 4:
		sheet.blit_rect(shots[index], Rect2i(Vector2i.ZERO, size), Vector2i(index % 2, index / 2) * size)
	PictureSaver.save(sheet, "moves")


## A monster beside a character, near and far, walking and striking, by day and at night.
func _take_monster_pictures(kind: String) -> void:
	var atmosphere := _main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	atmosphere.call("set_weather", 0, true)
	await _main.call("change_map", "Open Land")
	atmosphere.call("set_mood", 0, true)
	var start := (_main.get_node("Map/SpawnPoint") as Node3D).global_position
	_main.call("show_dm_screen", true)
	var land: MapLand = _main.get_node("Map").terrain
	var spot := start + Vector3(0.0, 0.0, -9.0)
	spot.y = land.height_at(spot.x, spot.z)
	var monster := _dm.add(kind, spot, PI)
	_dm.add("Jericho", spot + Vector3(-2.6, 0.0, 2.6), PI)
	_dm.choose(null)
	for part: CanvasLayer in _main.find_children("*", "CanvasLayer", true, false):
		part.hide()
	var camera := Camera3D.new()
	camera.fov = 50.0
	_main.add_child(camera)
	camera.make_current()
	var moves := monster.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var shots: Array[Image] = []
	for view: Array in [[Vector3(-3.4, 2.2, 6.4), "Stand", 0.5, 0], [Vector3(-1.2, 2.0, 4.1), "Stand", 2.0, 0], [Vector3(6.5, 3.0, 3.5), "Strike", 0.75, 0], [Vector3(-3.4, 2.2, 6.4), "Shriek", 1.5, 3]]:
		atmosphere.call("set_mood", view[3], true)
		await _frames(100)
		moves.play(view[1])
		moves.seek(view[2], true)
		moves.pause()
		camera.global_position = spot + (view[0] as Vector3)
		camera.look_at(spot + Vector3(0.0, 2.1, 0.6))
		camera.make_current()
		await _frames(20)
		shots.append(root.get_texture().get_image())
	var size := shots[0].get_size()
	var sheet := Image.create_empty(size.x * 2, size.y * 2, false, shots[0].get_format())
	for index in 4:
		sheet.blit_rect(shots[index], Rect2i(Vector2i.ZERO, size), Vector2i(index % 2, index / 2) * size)
	PictureSaver.save(sheet, "monster")


## How much the tips on the ground slide while it walks, as a share of its speed.
func _slide(monster: Creature, limb: String = "tendril_", last_part: String = "_5") -> float:
	var skeleton := monster.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var tips: Array[int] = []
	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone).begins_with(limb) and skeleton.get_bone_name(bone).ends_with(last_part):
			tips.append(bone)
	_dm.send(monster, monster.global_position + Vector3(0.0, 0.0, -6.0 if monster.global_position.z > 0.0 else 6.0))
	await _frames(60)
	var slowest := 0.0
	var monster_speed: float = monster.get("_speed")
	var last: Array[Vector3] = []
	var samples := 0
	for frame in 80:
		var now: Array[Vector3] = []
		for tip in tips:
			now.append(skeleton.global_transform * skeleton.get_bone_global_pose(tip) * Vector3(0.0, 0.3 if limb == "tendril_" else 1.03, 0.0))
		if not last.is_empty():
			var speeds: Array[float] = []
			for index in now.size():
				speeds.append(Vector2(now[index].x - last[index].x, now[index].z - last[index].z).length() * 60.0)
			speeds.sort()
			slowest += speeds[speeds.size() / 4 if limb == "tendril_" else 0] # More than half stand still at any time.
			samples += 1
		last = now
		await physics_frame
	return slowest / samples / monster_speed


func _take_pictures() -> void:
	var atmosphere := _main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	await _main.call("change_map", "Open Land")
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


func _button(spot: Vector2, down: bool, shift: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.shift_pressed = shift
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
