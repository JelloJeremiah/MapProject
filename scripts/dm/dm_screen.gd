class_name DmScreen
extends Node3D
## The DM's own mode: a free camera, and creatures to put on the map, move, hide, reveal and remove.
## Each map remembers its creatures, also after the game closes.
## Fights are prepared here as encounters, whose creatures wait unseen until the DM starts combat.

## Combat started or ended.
signal combat_changed
## A character sheet opened or closed.
signal sheet_changed

const HINT: String = "WASD fly   |   Q E down, up   |   Hold right mouse to look   |   Wheel nearer, farther   |   Shift faster   |   T look down   |   G leave the DM screen\nClick or drag a box to choose   |   Shift+click adds   |   Drag, or right click, to move   |   R turn   |   F attack   |   C character sheet   |   H hide   |   Delete remove\nCtrl+C copy   |   Ctrl+V paste   |   Ctrl+A all   |   Ctrl+Z undo"
const FIGHT_HINT: String = "Q E turn the view   |   WASD move it   |   Wheel nearer, farther   |   Hold right mouse to tilt   |   T fly freely   |   G the players' view\nClick or drag a box to choose   |   Shift+click adds   |   Drag, or right click, to move   |   R turn   |   F attack   |   C character sheet   |   H hide   |   Delete remove\nCtrl+C copy   |   Ctrl+V paste   |   Ctrl+A all   |   Ctrl+Z undo   |   Hold Shift to move past the blue squares"
const COMBAT_HINT: String = "Choose what to do in the menu, then click a target   |   Drag your character onto a blue square, or click one, to go there   |   R turn it   |   C character sheet\nQ E turn the view   |   WASD move it   |   Wheel nearer, farther   |   Hold right mouse to tilt   |   G DM screen"
## Mouse movement below this many pixels is still a click.
const CLICK: float = 6.0
const MOST_UNDO: int = 100
const TURN_STEP: float = PI / 4.0
## Changes to the same number within this many milliseconds are undone together.
const SAME_CHANGE: int = 2000

## Where each map's creatures are kept. Tests point it somewhere else.
var folder: String = "user://creatures"
## Tests run the game from a script of their own, and must not see or change anybody's creatures.
var remembers: bool = true
var open: bool = false
var creatures: Array[Creature] = []
## The one chosen last, and everybody chosen, which includes it.
var chosen: Creature
var picked: Array[Creature] = []
## A player's character the DM has chosen instead, during a fight. In the players' own view it is always theirs.
var piece: Player
var camera := DmCamera.new()
var combat := Combat.new()
var dice := DiceTable.new()
## Whose turn it is in a fight, and what they do with it.
var turns := Turns.new()
## The encounters prepared on this map, and the one whose creatures are being put down.
var encounters: Array[String] = []
var encounter: String = ""
## Whether the view from here is on the screen: always for the DM, and for the players while they fight.
var watching: bool:
	get:
		return open or combat.active

var _map: GameMap
var _panel := DmPanel.new()
var _fights := EncounterPanel.new()
var _party: Array[Player] = []
var _note: String = ""
var _before: Dictionary = {} # How everything stood before combat.
var _makes_room: bool = false
var _cutaway := CutAway.new()
var _tags := NameTags.new()
var _dice_panel := DicePanel.new()
var _dice_numbers := DiceNumbers.new()
var _sheet := SheetPanel.new()
var _sheet_who: Node3D # Whose sheet is open.
var _import := SheetImport.new()
var _import_said: Array = [] # Whom the last import was for, and what it had to say.
var _sheets: Dictionary[String, Dictionary] = {} # What is kept of every character a player has played.
var _when_rolled: Callable # What waits for the dice of a check.
var _last_change: Array = [] # Whose number was changed last, which one, and when.
var _people: Dictionary[String, String] = {}
var _monsters: Dictionary[String, String] = {}
var _stand_ins: Dictionary[String, Vector2] = {"Small": Vector2(1, 1.1), "Medium": Vector2(1, 1.7), "Large": Vector2(2, 2.8), "Huge": Vector2(3, 4.4)}
var _kinds: Dictionary[String, int] = {}
var _next: int = 1
var _undo: Array[Dictionary] = []
var _lost: Array = [] # Saved creatures whose kind is missing here. They are kept, not thrown away.
var _held: Creature # A new one, following the mouse until it is put down.
var _pressed_on: Creature
var _pressed_player: Player
var _dragging: bool = false # The chosen ones are being moved. They stay where they are until the mouse lets go.
var _box_from := Vector2.INF # Where a box around several was begun.
var _marks: Array[Decal] = [] # Rings where the dragged ones would go.
var _copied: Array[Dictionary] = []
var _until_reach: int = 0
var _reach: Dictionary[Vector2i, Vector3i] = {} # Where the one whose squares are blue can go.
var _mouse := Vector2.ZERO
var _dragged: float = 0.0
var _right_down: bool = false


## Both lists give names and scenes.
func build(hud: CanvasLayer, people: Dictionary[String, String], monsters: Dictionary[String, String], party: Array[Player]) -> void:
	_party = party
	remembers = get_tree().get_script() == null
	_people = people
	_monsters = monsters
	for kind in monsters:
		_kinds[kind] = Creature.Group.MONSTER
	for kind in people:
		_kinds[kind] = Creature.Group.PERSON
	for kind in _stand_ins:
		_kinds[kind] = Creature.Group.STAND_IN
	camera.name = "DmCamera"
	add_child(camera)
	combat.name = "Combat"
	add_child(combat)
	dice.name = "Dice"
	add_child(dice)
	combat.know(creatures, party)
	_tags.creatures = creatures
	_tags.party = party
	hud.add_child(_tags)
	hud.move_child(_tags, 0)
	hud.add_child(_panel)
	_panel.build(_kinds)
	_panel.kind_wanted.connect(pick_up_new)
	_panel.title_typed.connect(rename)
	_panel.asked.connect(_do)
	_panel.hide()
	hud.add_child(_fights)
	_fights.build()
	_fights.chosen.connect(open_encounter)
	_fights.title_typed.connect(rename_encounter)
	_fights.asked.connect(_do_encounter)
	_fights.hide()
	_tags.hide()
	hud.add_child(_sheet)
	_sheet.build()
	_sheet.hide()
	_sheet.closed.connect(close_sheet)
	_sheet.changed.connect(func(field: StringName, value: Variant) -> void: change_sheet(_sheet_who, field, value))
	add_child(_import)
	_sheet.import_wanted.connect(func() -> void: _import.choose(_sheet_who))
	_sheet.said_away.connect(func() -> void: _import_said = [])
	_import.said.connect(_say_import)
	_import.finished.connect(import_sheet)
	_dice_numbers.dice = dice
	hud.add_child(_dice_numbers)
	hud.add_child(_dice_panel)
	_dice_panel.build()
	_dice_numbers.panel = _dice_panel.total_box()
	_dice_panel.hide()
	_dice_panel.wanted.connect(roll)
	dice.rolled.connect(_dice_rolled)
	turns.name = "Turns"
	add_child(turns)
	turns.build(self, hud)
	_tags.guards = turns.is_guarding
	_load_sheets()
	for player in _party:
		give_sheet(player)


# --- Opening and closing ---

func enter(view: Transform3D) -> void:
	close_sheet()
	open = true
	if combat.active: # The view is here already.
		_refresh()
		return
	camera.start_from(view, Vector3(0.0, 4.5, 3.0))
	camera.make_current()
	_refresh()


func leave() -> void:
	close_sheet() # The players must not see a monster's.
	drop_held()
	_stop_looking()
	_stop_typing()
	choose(null)
	camera.look_down(false)
	if combat.active:
		camera.watch_fight()
	open = false
	_refresh()


func enter_map(map: GameMap) -> void:
	_map = map
	camera.enter(map)
	_load()
	if open:
		var start := (map.get_node("SpawnPoint") as Node3D).global_transform
		camera.start_from(start.translated(Vector3.UP * 2.0), Vector3(0.0, 4.5, 6.0))
	_refresh()


## Call before a map goes away.
func leave_map() -> void:
	close_sheet()
	drop_held()
	_stop_typing()
	choose(null)
	_forget_check()
	if combat.active:
		turns.finish()
		combat.finish(true)
		camera.stop_watching()
		_cutaway.prepare(false)
		combat_changed.emit()
	_clear()


# --- What the DM can do ---

## Takes a new creature in hand. It follows the mouse until it is put down.
func pick_up_new(kind: String) -> void:
	drop_held()
	_stop_typing()
	_held = _make(kind)
	_held.title = _free_title(kind)
	_held.encounter = combat.title if combat.active else encounter
	_held.lift(true)
	_held.facing = deg_to_rad(camera.rotation_degrees.y) + PI # Toward the DM.
	_held.rotation.y = _held.facing
	_held.position = camera.focus()
	choose(_held)


## Puts a creature on the map at once.
func add(kind: String, place: Vector3, facing: float = 0.0) -> Creature:
	_remember()
	var made := _make(kind)
	made.title = _free_title(kind)
	made.encounter = combat.title if combat.active else encounter
	made.facing = facing
	made.rotation.y = facing
	made.put_at(combat.place_near(place, made) if combat.active else place)
	creatures.append(made)
	_changed()
	return made


## Lets go of whatever is in hand: a new one is put away, and those being dragged stay where they were.
func drop_held() -> void:
	_stop_dragging()
	if _held == null:
		return
	var held := _held
	_held = null
	choose(null)
	held.queue_free()


func choose(creature: Creature) -> void:
	var one: Array[Creature] = []
	if creature != null:
		one.append(creature)
	choose_all(one)


## Takes a player's character as the piece to move. Only during a fight.
func choose_player(player: Player) -> void:
	choose(null)
	piece = player
	_follow_sheet(player)
	_refresh()


## Walks a player's character to a square, at most as far as the blue ones reach unless the DM wants it `far`.
func send_player(player: Player, place: Vector3, far: bool = false) -> bool:
	var before := _snapshot()
	if not combat.active or not (far or turns.may_move(player)) or not combat.send(player, place, far):
		return false
	_remember(before) # So undo knows about the players' moves as well.
	if not far:
		turns.has_moved(player)
	return true


func choose_all(these: Array[Creature]) -> void:
	piece = null
	picked = these.duplicate()
	chosen = null if picked.is_empty() else picked[-1]
	_tags.picked = picked
	if chosen != null:
		_follow_sheet(chosen)
	if chosen != null and chosen.encounter != "" and not combat.active:
		encounter = chosen.encounter
	_refresh()


func rename(title: String) -> void:
	if chosen == null or title == "" or title == chosen.title:
		_panel.show_chosen(picked, encounter)
		return
	_remember()
	chosen.title = title
	_changed()


func set_secret(creature: Creature, secret: bool) -> void:
	set_all_secret([creature], secret)


func set_all_secret(these: Array[Creature], secret: bool) -> void:
	_remember()
	for creature in these:
		creature.secret = secret
		if combat.active and not secret:
			creature.put_at(combat.place_near(creature.place_now(), creature)) # Somebody may have stepped there meanwhile.
	_changed()


func turn(creature: Creature, angle: float) -> void:
	turn_all([creature], angle)


func turn_all(these: Array[Creature], angle: float) -> void:
	_remember()
	for creature in these:
		creature.facing = wrapf(creature.facing + angle, -PI, PI)
	_changed()


## In a fight somebody goes as far as the blue squares, unless the DM wants it `far`.
func send(creature: Creature, place: Vector3, far: bool = false) -> void:
	send_all([creature], creature, place, far)


## Moves everybody along with `leader`, who goes to `place`. They keep their distance from each other.
## Several at once is the DM rearranging the table, so the blue squares do not hold them back.
func send_all(these: Array[Creature], leader: Creature, place: Vector3, far: bool = false) -> void:
	var goals := _goals_for(these, leader, place, far)
	if goals.is_empty():
		return
	var before := _snapshot()
	var moved := false
	var ways: Dictionary[Creature, Array] = {}
	for creature in goals: # All ways are found before anybody sets off.
		if creature.global_position.distance_to(goals[creature]) < 0.05:
			continue
		if creature.is_hidden() and not creature.visible:
			continue
		if not combat.active:
			ways[creature] = combat.way_outside(_map, creature, goals[creature])
	var together: Array[Creature] = []
	if these.size() > 1:
		together.assign(these)
	for creature in goals:
		if combat.active:
			moved = combat.send(creature, goals[creature], far or these.size() > 1, together) or moved
		elif ways.has(creature):
			creature.walk_along(ways[creature] as Array[Vector3])
			moved = true
	if moved:
		_remember(before)
		if these.size() == 1 and not far:
			turns.has_moved(leader)
		_changed()


## Where everybody would end up. Empty if the leader cannot go there.
func _goals_for(these: Array[Creature], leader: Creature, place: Vector3, far: bool) -> Dictionary[Creature, Vector3]:
	var goals: Dictionary[Creature, Vector3] = {}
	if place == Vector3.INF or leader == null:
		return goals
	if these.size() == 1:
		if not combat.active:
			goals[leader] = combat.room_near(place, leader, combat.places_of_others(these))
			return goals
		var base := combat.squares_at(place, leader)
		if base != CombatGrid.NOWHERE and (far or turns.may_move(leader) and combat.moves_of(leader).has(base)):
			goals[leader] = combat.grid.place_of(base, leader.squares)
		return goals
	var shift := place - leader.place_now()
	var sorted := these.duplicate()
	sorted.sort_custom(func(a: Creature, b: Creature) -> bool: return a.squares > b.squares)
	if not combat.active:
		var others := combat.places_of_others(these)
		for creature: Creature in sorted:
			goals[creature] = combat.room_near(_ground_near(creature.place_now() + shift), creature, others)
			others[creature] = goals[creature]
		return goals
	var taken := combat.taken_by_others(null, these)
	for creature: Creature in sorted:
		var base := combat.grid.nearest(creature.place_now() + shift, creature.squares, taken)
		if base == CombatGrid.NOWHERE:
			continue
		for cell in CombatGrid.squares_of(base, creature.squares):
			taken[cell] = true
		goals[creature] = combat.grid.place_of(base, creature.squares)
	return goals


## The ground or floor at about this height, or the land itself where there is none.
func _ground_near(place: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(place + Vector3.UP * 2.2, place + Vector3.DOWN * 12.0, 1, _people_here()))
	return Vector3(place.x, _map.terrain.height_at(place.x, place.z), place.z) if hit.is_empty() else hit["position"]


func remove(creature: Creature) -> void:
	remove_all([creature])


func remove_all(these: Array[Creature]) -> void:
	if _held != null and _held in these:
		drop_held()
		return
	if these.is_empty():
		return
	_stop_dragging()
	_remember()
	for creature in these.duplicate() as Array[Creature]:
		creatures.erase(creature)
		creature.queue_free()
	choose(null)
	_changed()


# --- Copying ---

## Remembers the chosen ones and how they stand together, also for other maps.
func copy() -> void:
	if picked.is_empty() or _held != null:
		return
	_copied.clear()
	var middle := Vector3.ZERO
	for creature in picked:
		middle += creature.place_now() / picked.size()
	for creature in picked:
		var saved := creature.state()
		saved["shift"] = creature.place_now() - middle
		_copied.append(saved)
	_refresh()


## Puts copies down around a place, or around the mouse. They are chosen then, ready to be dragged along.
func paste(place: Vector3 = Vector3.INF) -> void:
	if _copied.is_empty() or _held != null:
		return
	if place == Vector3.INF:
		place = point_under(_mouse)
	if place == Vector3.INF:
		place = camera.focus()
	_remember()
	var made: Array[Creature] = []
	for saved in _copied:
		var one := _make(saved["kind"])
		one.sheet.apply(saved["sheet"])
		one.title = _free_title(saved["title"])
		one.secret = saved["secret"]
		one.encounter = combat.title if combat.active else encounter
		one.side = saved["side"]
		one.facing = saved["facing"]
		one.rotation.y = one.facing
		var spot := place + (saved["shift"] as Vector3)
		one.put_at(combat.place_near(spot, one) if combat.active else combat.room_near(_ground_near(spot), one, combat.places_of_others([])))
		creatures.append(one) # At once, so the next copy leaves its square alone.
		made.append(one)
	choose_all(made)
	_changed()


# --- Character sheets ---

## Opens somebody's sheet. Players only ever get their own.
func open_sheet(who: Node3D) -> void:
	if who == null or (not open and who != _own_piece()):
		return
	_sheet.stop_typing()
	_sheet_who = who
	_show_import_said()
	_refresh()
	sheet_changed.emit()


func close_sheet() -> void:
	if not sheet_is_open():
		return
	_sheet.stop_typing()
	_sheet.hide()
	_sheet_who = null
	sheet_changed.emit()


func sheet_is_open() -> bool:
	return _sheet.visible


## The keys belong to the sheet while somebody writes on it.
func is_writing() -> bool:
	return _sheet.is_typing()


## Opens the sheet of whoever is chosen, or else the player's own. Again closes it.
func toggle_sheet() -> void:
	if sheet_is_open():
		close_sheet()
	else:
		open_sheet(chosen if open and chosen != null else _own_piece())


## An open sheet always shows the one chosen last.
func _follow_sheet(who: Node3D) -> void:
	if open and sheet_is_open() and who != _sheet_who:
		open_sheet(who)


static func sheet_of(who: Node3D) -> CharacterSheet:
	return (who as Creature).sheet if who is Creature else (who as Player).sheet


## Changes one thing on a sheet. See CharacterSheet.change.
func change_sheet(who: Node3D, field: StringName, value: Variant) -> void:
	if who == null or (not open and who != _own_piece()):
		return
	var sheet := sheet_of(who)
	var next := CharacterSheet.starting(sheet, sheet.is_npc)
	next.change(field, value)
	if next.state() == sheet.state():
		return
	var about := String(field)
	if value is Array and value.size() == 3 and value[0] is int and value[2] is int: # A number of one thing in a list.
		about = "%s %d %s" % [field, value[0], value[1]]
	var same: bool = (value is int or about != String(field)) and _last_change.size() == 3 and _last_change[0] == who.get_instance_id() and _last_change[1] == about and Time.get_ticks_msec() - int(_last_change[2]) < SAME_CHANGE
	if not same and who != _held:
		_remember()
	_last_change = [who.get_instance_id(), about, Time.get_ticks_msec()]
	sheet.apply(next.state())
	_until_reach = 0
	_changed()


## Fills somebody's sheet from a picture made in Fultimator. One undo takes it back.
func import_sheet(who: Node3D, picture: FultimatorPicture) -> void:
	if picture.is_npc != sheet_of(who).is_npc:
		_say_import(who, "This picture shows a player's character, so it fits only on the sheet of a player." if sheet_of(who).is_npc else
				"This picture shows an NPC. Press G, choose somebody you put down, and import it on their sheet.")
		return
	change_sheet(who, &"import", picture.sheet.state())
	if who is Creature and picture.title != "":
		(who as Creature).title = picture.title
		_changed()
	var words := "%s is imported. Ctrl+Z on the DM screen takes it back." % picture.title
	if not picture.doubts.is_empty():
		words += "\nPlease check:\n- " + "\n- ".join(picture.doubts)
	_say_import(who, words)


func _say_import(who: Node3D, words: String) -> void:
	_import_said = [who, words]
	_show_import_said()


func _show_import_said() -> void:
	_sheet.say(_import_said[1] if _import_said.size() == 2 and is_same(_import_said[0], _sheet_who) else "", _import.is_reading())


## Gives a player the sheet of the character they play: the one kept from before, or a new one.
func give_sheet(player: Player) -> void:
	var title := character_of(player)
	player.sheet = CharacterSheet.starting(player.model().sheet, false)
	if _sheets.has(title):
		player.sheet.apply(_sheets[title])
	_until_reach = 0
	_refresh()


## Whose sheet it is. An armored second form shares the sheet of the first.
static func character_of(player: Player) -> String:
	if player.model().armor != null:
		return player.model().other_form.capitalize()
	return player.model().scene_file_path.get_file().get_basename().capitalize()


func _keep_sheets() -> void:
	for player in _party:
		_sheets[character_of(player)] = player.sheet.state()


# --- Dice ---

## Throws dice, such as {20: 1, 6: 2}, onto the ground in the middle of the view.
## Secret ones, and what they show, are only ever seen on the DM screen.
func roll(wanted: Dictionary[int, int], secret: bool = false) -> void:
	if _when_rolled.is_valid(): # The dice of a check are still on their way.
		return
	var people: Array[RID] = _people_here()
	dice.throw(wanted, _dice_spot(), camera, people, secret and open)
	_dice_panel.show_rolling(dice.is_secret)
	_refresh()


## Throws the two dice of a check, and calls `then` with what they show. The table sees them unless they are secret.
func roll_check(sides: Array[int], title: String, secret: bool, then: Callable) -> void:
	var wanted: Dictionary[int, int] = {}
	for one in sides:
		wanted[one] = wanted.get(one, 0) + 1
	_when_rolled = then
	dice.throw(wanted, _dice_spot(), camera, _people_here(), secret)
	_dice_panel.show_check(title, secret)
	_refresh()


## Level ground that can be seen close to the middle of the screen, because the numbers are read from the dice.
## In a fight it is also beside everybody, if there is room.
func _dice_spot() -> Vector3:
	var screen := get_viewport().get_visible_rect().size
	var people := _people_here()
	var middle := camera.focus()
	var in_the_way: Array[Vector2] = []
	if camera.tactical:
		for one: Node3D in _tags.creatures + _tags.party:
			if one.visible:
				in_the_way.append(camera.unproject_position(one.global_position + Vector3.UP * 0.8))
	var best := middle
	var most := -INF
	for down: float in [0.5, 0.56, 0.44, 0.62, 0.38]:
		for across: float in [0.5, 0.42, 0.58, 0.34, 0.66]:
			var spot := screen * Vector2(across, down)
			var room := 1.0
			for one in in_the_way:
				room = minf(room, one.distance_to(spot) / (screen.y * 0.22))
			var worth := room * 3.0 - Vector2(across - 0.5, down - 0.5).length()
			if worth <= most:
				continue
			var hit := _look(spot, people)
			if hit.is_empty() or (hit["normal"] as Vector3).y < 0.85 or camera.global_position.distance_to(hit["position"]) > (300.0 if camera.tactical else 70.0):
				continue
			if camera.tactical and absf((hit["position"] as Vector3).y - middle.y) > 1.5: # A roof, or the foot of a cliff.
				continue
			best = hit["position"]
			most = worth
	return best


func _dice_rolled(rolls: Array[Vector2i]) -> void:
	if not _when_rolled.is_valid():
		_dice_panel.show_result(rolls)
		return
	var then := _when_rolled
	_when_rolled = Callable()
	then.call(rolls)


func show_outcome(title: String, rolls: Array[Vector2i], bonus: int, lines: Array[Dictionary], secret: bool) -> void:
	_dice_panel.show_outcome(title, rolls, bonus, lines, secret)


func shows_result() -> bool:
	return _dice_panel.has_result()


func _forget_check() -> void:
	_when_rolled = Callable()
	dice.clear()
	_dice_panel.forget()


func party() -> Array[Player]:
	return _party


func tags() -> NameTags:
	return _tags


## The DM's hand goes to whoever has the turn, unless it is busy.
func choose_turn(who: Node3D) -> void:
	if _held != null or _dragging or not open:
		return
	if who is Creature:
		choose(who as Creature)
	else:
		choose_player(who as Player)


func undo() -> void:
	if _held != null or _dragging:
		drop_held()
		return
	if _when_rolled.is_valid(): # Nothing has come of it yet, so only the roll is called off.
		_forget_check()
		turns.call_off()
		return
	if _undo.is_empty():
		return
	_last_change.clear()
	_sheet.stop_typing()
	_restore(_undo.pop_back())
	_changed()


func look_down(straight: bool) -> void:
	camera.look_down(straight)
	_refresh()


# --- Encounters ---

func add_encounter() -> void:
	_remember()
	var count := 1
	while "Encounter %d" % count in encounters:
		count += 1
	encounters.append("Encounter %d" % count)
	encounter = encounters[-1]
	choose(null)
	_changed()


## Creatures put down from now on join it. Nothing ("") puts them on the map in plain sight again.
func open_encounter(title: String) -> void:
	drop_held()
	_stop_typing()
	encounter = title
	_note = ""
	choose(null)


func rename_encounter(title: String) -> void:
	if encounter == "" or combat.active or title == "" or title == encounter:
		_refresh()
		return
	if title in encounters:
		_note = "There already is an encounter with that name."
		_refresh()
		return
	_remember()
	encounters[encounters.find(encounter)] = title
	for creature in creatures:
		if creature.encounter == encounter:
			creature.encounter = title
	encounter = title
	_note = ""
	_changed()


## Its creatures go with it. Undo brings all of it back.
func delete_encounter(title: String) -> void:
	drop_held()
	_remember()
	choose(null)
	for creature in creatures.duplicate():
		if creature.encounter == title:
			creatures.erase(creature)
			creature.queue_free()
	encounters.erase(title)
	encounter = ""
	_changed()


## Shows the encounter's creatures to everybody, and moves everybody onto a grid seen from above.
func begin_combat(title: String) -> bool:
	drop_held()
	_stop_typing()
	if combat.active or _map == null:
		return false
	var before := _snapshot()
	var places: Array[Vector3] = []
	for player in _party:
		places.append(player.global_position)
	_note = combat.begin(title, _map, creatures, _party)
	if _note != "":
		_refresh()
		return false
	_before = {"table": before, "party": places}
	turns.begin()
	_undo.clear() # Undo never reaches back past the start. "Put everything back" does.
	choose(null)
	var middle := combat.grid.middle
	var ground := combat.grid.cells[combat.grid.nearest(Vector3(middle.x, _party[0].global_position.y, middle.y), 1, {})]
	_changed()
	_cutaway.prepare(true)
	camera.watch_fight(Vector3(middle.x, ground.y + 0.5, middle.y), clampf(combat.grid.reach * 0.55, 8.0, 18.0),
			combat.best_heading(camera.tactics_tilt, camera.rotation_degrees.y))
	_refresh()
	for creature in creatures:
		if creature.encounter == title and not creature.secret:
			creature.enter()
	combat_changed.emit()
	return true


## Whoever is left stays where they stand, in plain sight, and the encounter is over.
func end_combat() -> void:
	drop_held()
	var title := combat.title
	piece = null
	_forget_check()
	combat.finish()
	turns.finish()
	camera.stop_watching()
	_cutaway.prepare(false)
	for creature in creatures:
		if creature.encounter == title:
			creature.encounter = ""
	encounters.erase(title)
	encounter = ""
	_undo.clear()
	_changed()
	combat_changed.emit()


## As if combat had never started.
func call_off_combat() -> void:
	drop_held()
	piece = null
	_forget_check()
	combat.finish()
	turns.finish()
	camera.stop_watching()
	_cutaway.prepare(false)
	_undo.clear()
	_restore(_before["table"])
	for index in _party.size():
		combat.set_down(_party[index], _before["party"][index])
	_changed()
	combat_changed.emit()


func _do_encounter(what: StringName) -> void:
	_stop_typing()
	match what:
		&"new":
			add_encounter()
		&"go":
			var middle := Vector3.ZERO
			var inside := creatures.filter(func(one: Creature) -> bool: return one.encounter == encounter)
			for creature: Creature in inside:
				middle += creature.place_now() / inside.size()
			if not inside.is_empty():
				camera.show_area(middle, 12.0)
				_refresh()
		&"delete":
			delete_encounter(encounter)
		&"begin":
			begin_combat(encounter)
		&"end":
			end_combat()
		&"back":
			call_off_combat()
		&"free":
			turns.set_free(not turns.free)


## The list of encounters steps aside for the Tab menu, which opens in the same corner.
func make_room(wanted: bool) -> void:
	_makes_room = wanted
	_fights.visible = open and not wanted


func _stop_typing() -> void:
	_panel.stop_typing()
	_sheet.stop_typing()
	_fights.stop_typing()


# --- Keys and mouse ---

func _process(delta: float) -> void:
	if not watching or _map == null:
		return
	var wish := Vector3.ZERO
	if not _panel.is_typing() and not _fights.is_typing() and not _sheet.is_typing() and not Input.is_key_pressed(KEY_CTRL):
		var keys := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		wish = Vector3(keys.x, Input.get_axis(&"dm_down", &"dm_up"), keys.y)
	camera.fly(wish, Input.is_action_pressed(&"run"), delta)
	if not camera.tactical:
		_cutaway.close()
		return
	var fighters: Array[Node3D] = []
	fighters.assign(_party)
	for creature in creatures:
		if creature.visible:
			fighters.append(creature)
	_cutaway.open_up(combat.roof, combat.room, -camera.global_basis.z, camera.focus(), fighters)


func _physics_process(_delta: float) -> void:
	if not watching or _map == null:
		return
	if combat.active:
		_show_squares()
	if _held != null:
		var place := _spot_for_held()
		if place != Vector3.INF:
			_held.global_position = _held.global_position.lerp(place, 0.4)
	if _dragging:
		_show_marks()


## The squares somebody can move to are blue, and those under the mouse light up.
func _show_squares() -> void:
	var who: Node3D = _held
	if who == null:
		if piece != null or not open:
			who = _own_piece()
		elif picked.size() == 1:
			who = chosen
	var is_walking := who != null and combat.is_moving(who)
	_until_reach -= 1
	if _until_reach <= 0 or who == null or is_walking:
		_until_reach = 8
		_reach = combat.moves_of(who) if who != null and who != _held and not is_walking and not turns.is_aiming() and turns.may_move(who) else ({} as Dictionary[Vector2i, Vector3i])
		combat.grid.show_reach(_reach, 1 if who == null else Combat.width_of(who))
	var there := CombatGrid.NOWHERE if who == null else combat.squares_at(point_under(_mouse), who)
	if who != null and who != _held and not (open and Input.is_key_pressed(KEY_SHIFT)) and not _reach.has(there):
		there = CombatGrid.NOWHERE
	combat.grid.point_at(there, 1 if who == null else Combat.width_of(who))


## Rings on the ground where the dragged ones would go.
func _show_marks() -> void:
	var goals: Dictionary[Node3D, Vector3] = {}
	if _pressed_player != null:
		var place := point_under(_mouse)
		var base := combat.squares_at(place, _pressed_player)
		if base != CombatGrid.NOWHERE and (_reach.has(base) or (open and Input.is_key_pressed(KEY_SHIFT))):
			goals[_pressed_player] = combat.grid.place_of(base, 1)
	else:
		goals.assign(_goals_for(picked, chosen, point_under(_mouse), Input.is_key_pressed(KEY_SHIFT)))
	var index := 0
	for one in goals:
		if index >= _marks.size():
			_marks.append(Creature.new_ring(1))
			add_child(_marks[-1])
		var mark := _marks[index]
		var wide := Combat.width_of(one) * Creature.SQUARE
		mark.size = Vector3(wide, 1.3, wide)
		mark.modulate = (one as Creature).ring_color() if one is Creature else Combat.PARTY_COLOR
		mark.emission_energy = 1.6
		mark.global_position = goals[one]
		index += 1
	for spare in range(index, _marks.size()):
		_marks[spare].hide()
	for used in index:
		_marks[used].show()


func _stop_dragging() -> void:
	_dragging = false
	_pressed_on = null
	_pressed_player = null
	_box_from = Vector2.INF
	_tags.box = Rect2()
	for mark in _marks:
		mark.queue_free()
	_marks.clear()


func _unhandled_input(event: InputEvent) -> void:
	if not watching or _map == null:
		return
	if event is InputEventMouseMotion:
		_mouse_moved(event as InputEventMouseMotion)
	elif event is InputEventMouseButton:
		_mouse_pressed(event as InputEventMouseButton)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		if _key_pressed(event as InputEventKey):
			get_viewport().set_input_as_handled()


func _mouse_moved(event: InputEventMouseMotion) -> void:
	_dragged += event.screen_relative.length()
	if _right_down:
		if _dragged > CLICK:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # The mouse never runs out of desk.
			camera.look_around(event.screen_relative)
		return
	_mouse = event.position
	if _dragged <= CLICK or _held != null:
		return
	if _pressed_on != null or _pressed_player != null:
		_dragging = true
	elif _box_from != Vector2.INF:
		_tags.box = Rect2(_box_from, _mouse - _box_from).abs()


func _mouse_pressed(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				camera.zoom(1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		MOUSE_BUTTON_LEFT:
			_mouse = event.position
			_stop_typing()
			if event.pressed and turns.is_aiming():
				var on := _look(_mouse).get("collider") as Node3D
				if on is Creature or on is Player:
					turns.press_on(on)
			elif event.pressed:
				_dragged = 0.0
				var player := player_under(_mouse) if _held == null and combat.active else null
				if player != null and (open or player == _own_piece()):
					if open:
						choose_player(player)
					_pressed_player = player
				elif not open: # The players' own view: a click on a blue square walks there.
					send_player(_own_piece(), point_under(_mouse))
				elif _held == null:
					_press(creature_under(_mouse), event.shift_pressed)
			elif _pressed_player != null:
				var player := _pressed_player
				var was_dragging := _dragging
				_stop_dragging()
				if was_dragging:
					send_player(player, point_under(_mouse), event.shift_pressed and open)
			elif not open:
				pass
			elif _held != null:
				_put_down(event.shift_pressed)
			else:
				_let_go(event.shift_pressed)
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_dragged = 0.0
				_mouse = event.position
				_right_down = true
			elif _right_down:
				_stop_looking()
				if _dragged <= CLICK:
					_right_clicked()


## The mouse goes down on somebody, or on the ground, where a box around several may begin.
func _press(on: Creature, adding: bool) -> void:
	if on == null:
		_box_from = _mouse
	elif adding: # Shift adds them, or lets them go.
		var these := picked.duplicate()
		if on in these:
			these.erase(on)
		else:
			these.append(on)
		choose_all(these)
	else:
		if on in picked: # The whole group comes along, led by this one.
			var these := picked.duplicate()
			these.erase(on)
			these.append(on)
			choose_all(these)
		else:
			choose(on)
		_pressed_on = on


func _let_go(shift: bool) -> void:
	var pressed_on := _pressed_on
	var was_dragging := _dragging
	var box := _tags.box
	var was_boxing := _box_from != Vector2.INF
	_stop_dragging()
	if was_dragging:
		send_all(picked, chosen, point_under(_mouse), shift)
	elif was_boxing:
		var these: Array[Creature] = []
		if shift:
			these.assign(picked)
		if box.has_area():
			for creature in creatures:
				var middle := creature.global_position + Vector3.UP * creature.tall * 0.4
				if creature.visible and not creature in these and not camera.is_position_behind(middle) and box.has_point(camera.unproject_position(middle)):
					these.append(creature)
		choose_all(these)
	elif pressed_on != null and picked.size() > 1:
		choose(pressed_on) # A plain click in a group leaves only that one.


func _right_clicked() -> void:
	if turns.is_aiming():
		turns.put_back()
	elif _held != null or _dragging:
		drop_held()
	elif piece != null or not open:
		send_player(_own_piece(), point_under(_mouse), open and Input.is_key_pressed(KEY_SHIFT))
	elif chosen != null:
		send_all(picked, chosen, point_under(_mouse), Input.is_key_pressed(KEY_SHIFT))


func _key_pressed(event: InputEventKey) -> bool:
	if event.is_action(&"release_mouse") and sheet_is_open() and _held == null and not _dragging:
		close_sheet()
		return true
	if _sheet.is_typing(): # Whatever the sheet has no use for does nothing here either.
		return false
	if event.is_action(&"release_mouse") and turns.is_aiming():
		turns.put_back()
		return true
	if camera.tactical and (event.is_action(&"dm_down") or event.is_action(&"dm_up")):
		camera.turn_quarter(-1 if event.is_action(&"dm_down") else 1)
		return true
	if not open:
		if event.is_action(&"dm_turn") and combat.active and not combat.is_walking(_own_piece()):
			_own_piece().turn_by(TURN_STEP)
			return true
		if event.is_action(&"release_mouse") and _dragging:
			_stop_dragging()
			return true
		return false
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_Z:
				undo()
			KEY_C:
				copy()
			KEY_V:
				paste()
			KEY_A:
				drop_held()
				choose_all(creatures)
			_:
				return false
		return true
	if event.is_action(&"dm_view"):
		_do(&"view")
	elif event.is_action(&"dm_turn"):
		_do(&"turn")
	elif event.is_action(&"dm_strike"):
		_do(&"strike")
	elif event.is_action(&"dm_hide"):
		_do(&"hide")
	elif event.is_action(&"dm_remove"):
		_do(&"remove")
	elif event.is_action(&"release_mouse") and (_held != null or _dragging or chosen != null or piece != null):
		if _held != null or _dragging:
			drop_held()
		else:
			choose(null)
	else:
		return false
	return true


func _do(what: StringName) -> void:
	match what:
		&"sheet":
			toggle_sheet()
		&"own_sheet":
			if sheet_is_open() and _sheet_who is Player:
				close_sheet()
			else:
				open_sheet(_party[0])
		&"view":
			if not combat.active:
				look_down(not camera.top_down)
			elif camera.tactical:
				camera.stop_watching()
			else:
				camera.watch_fight()
			_refresh()
		&"undo":
			undo()
		&"strike":
			for one: Creature in picked:
				one.strike()
		&"turn", &"hide":
			if chosen == null:
				if piece != null and what == &"turn" and not combat.is_walking(piece):
					piece.turn_by(TURN_STEP)
				return
			if chosen == _held: # Not on the table yet, so there is nothing to undo.
				if what == &"turn":
					_held.facing = wrapf(_held.facing + TURN_STEP, -PI, PI)
				else:
					_held.secret = not _held.secret
				_refresh()
			elif what == &"turn":
				turn_all(picked, TURN_STEP)
			else:
				set_all_secret(picked, not picked.all(func(one: Creature) -> bool: return one.secret))
		&"join":
			if chosen != null and not combat.active:
				var joined := "" if chosen.encounter != "" else encounter
				if chosen != _held:
					_remember()
				for creature in picked:
					creature.encounter = joined
				_changed()
		&"side":
			if chosen != null:
				var fight := combat.title if combat.active else chosen.encounter
				var next: String = ["foe", "none", "hero"][chosen.side_in(fight)]
				if chosen != _held:
					_remember()
				for creature in picked:
					creature.side = next
				_changed()
		&"remove":
			remove_all(picked)
		&"copy":
			copy()
		&"paste":
			paste()


## Where the one in hand would stand: under the mouse, or on the squares under it.
func _spot_for_held() -> Vector3:
	var place := point_under(_mouse)
	if not combat.active:
		return place if place == Vector3.INF else combat.room_near(place, _held, combat.places_of_others([]))
	var base := combat.squares_at(place, _held)
	return Vector3.INF if base == CombatGrid.NOWHERE else combat.grid.place_of(base, _held.squares)


func _put_down(again: bool) -> void:
	var place := _spot_for_held()
	if place == Vector3.INF:
		return
	var held := _held
	_remember()
	creatures.append(held)
	_held = null
	held.lift(false)
	held.put_at(place)
	SoundKit.play("steps/rock_land", place, -8.0, 0.8 if held.squares > 1 else 1.1, 1.0, 4.0)
	if not held.is_hidden():
		held.enter()
	_changed()
	if again: # Shift keeps handing out more of the same.
		var secret := held.secret
		var facing := held.facing
		pick_up_new(held.kind)
		_held.secret = secret
		_held.facing = facing
	_refresh()


func _stop_looking() -> void:
	_right_down = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- What is under the mouse ---

## The character moved by whoever sits here: the one the DM has chosen, or else the player's own.
func _own_piece() -> Player:
	return piece if open and piece != null else _party[0]


func player_under(spot: Vector2) -> Player:
	return _look(spot).get("collider") as Player


func creature_under(spot: Vector2) -> Creature:
	return _look(spot).get("collider") as Creature


func _people_here() -> Array[RID]:
	var people: Array[RID] = []
	for creature in creatures:
		people.append(creature.get_rid())
	if _held != null:
		people.append(_held.get_rid())
	for player in _party:
		people.append(player.get_rid())
	return people


## Ground or floor to stand on, or INF. Pointing at a wall gives the ground at its foot.
func point_under(spot: Vector2) -> Vector3:
	var people := _people_here()
	var hit := _look(spot, people)
	if hit.is_empty():
		return Vector3.INF
	var normal: Vector3 = hit["normal"]
	if normal.y > 0.55:
		return hit["position"]
	var width := 0.4 if _held == null else _held.squares * 0.4
	var beside: Vector3 = hit["position"] + Vector3(normal.x, 0.0, normal.z).normalized() * width + Vector3.UP * 0.1
	hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(beside, beside + Vector3.DOWN * 60.0, 1, people))
	return hit["position"] if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.55 else Vector3.INF


## The first thing somebody can see there. Barriers without a look, and a roof hidden from above, are passed through.
func _look(spot: Vector2, besides: Array[RID] = []) -> Dictionary:
	var from := camera.project_position(spot, camera.near) # Not the camera itself, which may look past a roof.
	var unseen := besides.duplicate()
	for fence: CollisionObject3D in get_tree().get_nodes_in_group(&"unseen"):
		unseen.append(fence.get_rid())
	var roof := _map.get_node_or_null("Ceiling")
	if (camera.top_down or camera.tactical) and roof != null:
		for part: CollisionObject3D in roof.find_children("*", "CollisionObject3D", true, false):
			unseen.append(part.get_rid())
	var way := camera.project_ray_normal(spot)
	var hit: Dictionary = {}
	for index in 12: # Past whatever is cut away in the tactics view.
		hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 600.0, 1, unseen))
		if hit.is_empty() or hit["collider"] is Creature or hit["collider"] is Player or not _cutaway.is_gone(hit["position"], camera.global_position):
			break
		from = hit["position"] + way * 0.05
	return hit


# --- Making and remembering ---

func _make(kind: String) -> Creature:
	var made := Creature.new()
	made.kind = kind
	made.number = _next
	_next += 1
	made.group = _kinds[kind] as Creature.Group
	if _stand_ins.has(kind):
		made.dress(Figurine.of_size(int(_stand_ins[kind].x), _stand_ins[kind].y))
	else:
		made.dress((load(_monsters[kind] if _monsters.has(kind) else _people[kind]) as PackedScene).instantiate())
	add_child(made)
	made.mark(open)
	return made


## "Thornmaw", then "Thornmaw 2" and so on. A copy of "Guard 2" becomes "Guard 3".
func _free_title(like: String) -> String:
	var taken: Array[String] = []
	for creature in creatures:
		taken.append(creature.title)
	var parts := like.rsplit(" ", true, 1)
	var plain := parts[0] if parts.size() == 2 and parts[1].is_valid_int() else like
	var title := plain
	var count := 1
	while title in taken:
		count += 1
		title = "%s %d" % [plain, count]
	return title


func _table() -> Array:
	return creatures.map(func(creature: Creature) -> Dictionary: return creature.state())


func _snapshot() -> Dictionary:
	var all := {"creatures": _table(), "encounters": encounters.duplicate(), "sheets": _party.map(func(player: Player) -> Array: return [character_of(player), player.sheet.state()]), "battle": turns.battle.state()}
	if combat.active: # Outside of a fight players walk about by themselves, and nothing puts them back.
		var places: Array[Vector3] = []
		for player in _party:
			places.append(combat.goal_of(player))
		all["party"] = places
	return all


func _remember(what: Dictionary = {}) -> void:
	_last_change.clear()
	_undo.append(_snapshot() if what.is_empty() else what)
	if _undo.size() > MOST_UNDO:
		_undo.pop_front()


## Makes the map hold exactly these creatures. Those already there are changed, not made anew.
func _restore(all: Dictionary) -> void:
	encounters.assign(all["encounters"])
	if not encounter in encounters:
		encounter = ""
	var here: Dictionary[int, Creature] = {}
	for creature in creatures:
		here[creature.number] = creature
	creatures.clear()
	for saved: Dictionary in all["creatures"]:
		var number := int(saved["number"])
		var creature := here.get(number) as Creature
		if creature == null:
			creature = _make(saved["kind"])
			creature.number = number
			_next = maxi(_next, number + 1)
			creature.rotation.y = saved["facing"]
		here.erase(number)
		creature.title = saved["title"]
		if saved.get("sheet") is Dictionary: # Older saves have none.
			creature.sheet.apply(saved["sheet"])
		creature.facing = saved["facing"]
		creature.secret = saved["secret"]
		creature.encounter = saved.get("encounter", "")
		creature.side = saved.get("side", "")
		var place := Vector3(saved["place"][0], saved["place"][1], saved["place"][2])
		if not creature.place_now().is_equal_approx(place):
			creature.put_at(place)
		creatures.append(creature)
	for kept: Array in all.get("sheets", []):
		_sheets[kept[0]] = kept[1]
		for player in _party:
			if character_of(player) == kept[0]:
				player.sheet.apply(kept[1])
	if all.has("party") and combat.active:
		for index in _party.size():
			if combat.goal_of(_party[index]).distance_to(all["party"][index]) > 0.1:
				combat.put_player(_party[index], all["party"][index])
	if all.has("battle"):
		turns.battle.apply(all["battle"])
	for number in here:
		if here[number] in picked:
			choose(null)
		here[number].queue_free()


func _clear() -> void:
	for creature in creatures:
		creature.queue_free()
	creatures.clear()
	encounters.clear()
	encounter = ""
	_note = ""
	_undo.clear()
	_lost.clear()


func _changed() -> void:
	_refresh()
	_save()


func _refresh() -> void:
	var counts: Dictionary[String, int] = {}
	for title in encounters:
		counts[title] = 0
	for creature in creatures + ([_held] if _held != null and not _held in creatures else []):
		creature.waiting = creature.encounter != "" and creature.encounter != combat.title
		creature.fighting = combat.active
		creature.mark(open, creature in picked)
		if counts.has(creature.encounter) and creature != _held:
			counts[creature.encounter] += 1
	_fights.show_all(counts, encounter, combat.title, _note, turns.free)
	_fights.visible = open and not _makes_room
	_panel.visible = open
	_tags.visible = watching
	_tags.fighting = combat.active
	_tags.is_dm = open
	_panel.show_chosen(picked, "" if combat.active else encounter, not _copied.is_empty(), combat.title)
	_tags.piece = piece
	for player in _party:
		combat.mark_player(player, player == _own_piece() if not open else player == piece)
	if _sheet_who != null and (not is_instance_valid(_sheet_who) or _sheet_who.is_queued_for_deletion()):
		_sheet_who = null
		_sheet.hide()
		sheet_changed.emit()
	if _sheet_who != null:
		_sheet.show_sheet((_sheet_who as Creature).title if _sheet_who is Creature else character_of(_sheet_who as Player), sheet_of(_sheet_who), open)
	turns.refresh()
	_dice_panel.visible = watching
	_dice_numbers.visible = watching
	_dice_panel.put_under(turns.is_on())
	_dice_panel.show_for(open)
	dice.visible = open or not dice.is_secret
	_panel.show_view(("Fly freely" if camera.tactical else "Tactics view") if combat.active else ("Fly freely" if camera.top_down else "Look down"))
	if _map != null:
		var roof := _map.get_node_or_null("Ceiling") as Node3D
		if roof != null:
			roof.visible = not (watching and (camera.top_down or camera.tactical))


## Players keep their sheets on every map, so these have a file of their own.
func _sheet_file() -> String:
	return folder + "/_players.json"


func _load_sheets() -> void:
	if not remembers or not FileAccess.file_exists(_sheet_file()):
		return
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(_sheet_file()))
	if read is not Dictionary or (read as Dictionary).get("sheets") is not Dictionary:
		push_warning("The saved character sheets could not be read.")
		return
	for title: String in read["sheets"]:
		if read["sheets"][title] is Dictionary:
			_sheets[title] = read["sheets"][title]


func _file() -> String:
	return "%s/%s.json" % [folder, _map.scene_file_path.get_file().get_basename()]


func _save() -> void:
	_keep_sheets()
	if not remembers or _map == null:
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var people := FileAccess.open(_sheet_file(), FileAccess.WRITE)
	if people == null:
		push_warning("The character sheets could not be saved.")
	else:
		people.store_string(JSON.stringify({"version": 1, "sheets": _sheets}, "\t"))
		people.close()
	var file := FileAccess.open(_file(), FileAccess.WRITE)
	if file == null:
		push_warning("The creatures on this map could not be saved.")
		return
	file.store_string(JSON.stringify({"version": 1, "creatures": _table() + _lost, "encounters": encounters}, "\t"))


func _load() -> void:
	_clear()
	if not remembers or not FileAccess.file_exists(_file()):
		return
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(_file()))
	if read is not Dictionary or (read as Dictionary).get("creatures") is not Array:
		push_warning("The saved creatures of this map could not be read.")
		return
	var known: Array = []
	for saved: Variant in read["creatures"]:
		if saved is Dictionary and _kinds.has(saved.get("kind", "")) and saved.has_all(["number", "title", "secret", "facing", "place"]):
			known.append(saved)
		else:
			_lost.append(saved)
	var titles: Array = (read["encounters"] as Array).filter(func(title: Variant) -> bool: return title is String) if read.get("encounters") is Array else []
	for saved: Dictionary in known:
		var title := str(saved.get("encounter", ""))
		if title != "" and not title in titles:
			titles.append(title) # Never lose track of somebody who waits unseen.
	_restore({"creatures": known, "encounters": titles})
