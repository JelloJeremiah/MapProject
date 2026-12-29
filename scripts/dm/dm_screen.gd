class_name DmScreen
extends Node3D
## The DM's own mode: a free camera, and creatures to put on the map, move, hide, reveal and remove.
## Each map remembers its creatures, also after the game closes.

const HINT: String = "WASD fly   |   Q E down, up   |   Hold right mouse to look   |   Wheel nearer, farther   |   Shift faster   |   T look down   |   G leave the DM screen\nLeft click choose, drag to move   |   Right click send walking   |   R turn   |   H hide   |   Delete remove   |   Ctrl+Z undo"
## Mouse movement below this many pixels is still a click.
const CLICK: float = 6.0
const MOST_UNDO: int = 100
const TURN_STEP: float = PI / 4.0

## Where each map's creatures are kept. Tests point it somewhere else.
var folder: String = "user://creatures"
## Tests run the game from a script of their own, and must not see or change anybody's creatures.
var remembers: bool = true
var open: bool = false
var creatures: Array[Creature] = []
var chosen: Creature
var camera := DmCamera.new()

var _map: GameMap
var _panel := DmPanel.new()
var _tags := NameTags.new()
var _people: Dictionary[String, String] = {}
var _monsters: Dictionary[String, String] = {}
var _stand_ins: Dictionary[String, Vector2] = {"Small": Vector2(1, 1.1), "Medium": Vector2(1, 1.7), "Large": Vector2(2, 2.8), "Huge": Vector2(3, 4.4)}
var _kinds: Dictionary[String, int] = {}
var _next: int = 1
var _undo: Array[Array] = []
var _lost: Array = [] # Saved creatures whose kind is missing here. They are kept, not thrown away.
var _held: Creature # Following the mouse.
var _is_new: bool = false # Whether the held one has not been put down yet.
var _pressed_on: Creature
var _mouse := Vector2.ZERO
var _dragged: float = 0.0
var _right_down: bool = false


## Both lists give names and scenes.
func build(hud: CanvasLayer, people: Dictionary[String, String], monsters: Dictionary[String, String]) -> void:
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
	_tags.creatures = creatures
	hud.add_child(_tags)
	hud.move_child(_tags, 0)
	hud.add_child(_panel)
	_panel.build(_kinds)
	_panel.kind_wanted.connect(pick_up_new)
	_panel.title_typed.connect(rename)
	_panel.asked.connect(_do)
	_panel.hide()
	_tags.hide()


# --- Opening and closing ---

func enter(view: Transform3D) -> void:
	open = true
	camera.start_from(view, Vector3(0.0, 4.5, 3.0))
	camera.make_current()
	_refresh()


func leave() -> void:
	drop_held()
	_stop_looking()
	_panel.stop_typing()
	choose(null)
	camera.look_down(false)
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
	drop_held()
	_panel.stop_typing()
	choose(null)
	_clear()


# --- What the DM can do ---

## Takes a new creature in hand. It follows the mouse until it is put down.
func pick_up_new(kind: String) -> void:
	drop_held()
	_panel.stop_typing()
	_held = _make(kind)
	_held.title = _free_title(kind)
	_is_new = true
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
	made.facing = facing
	made.rotation.y = facing
	made.put_at(place)
	creatures.append(made)
	_changed()
	return made


## Lets go of whatever is in hand: a new one is put away, another goes back to where it was.
func drop_held() -> void:
	if _held == null:
		return
	var held := _held
	_held = null
	held.lift(false)
	if _is_new:
		choose(null)
		held.queue_free()
	else:
		undo()


func choose(creature: Creature) -> void:
	chosen = creature
	_tags.chosen = creature
	_refresh()


func rename(title: String) -> void:
	if chosen == null or title == "" or title == chosen.title:
		_panel.show_chosen(chosen)
		return
	_remember()
	chosen.title = title
	_changed()


func set_secret(creature: Creature, secret: bool) -> void:
	_remember()
	creature.secret = secret
	_changed()


func turn(creature: Creature, angle: float) -> void:
	_remember()
	creature.facing = wrapf(creature.facing + angle, -PI, PI)
	_changed()


func send(creature: Creature, place: Vector3) -> void:
	_remember()
	creature.walk_to(place)
	_changed()


func remove(creature: Creature) -> void:
	if creature == _held:
		drop_held()
		return
	_remember()
	creatures.erase(creature)
	creature.queue_free()
	choose(null)
	_changed()


func undo() -> void:
	if _held != null:
		drop_held()
		return
	if _undo.is_empty():
		return
	_restore(_undo.pop_back())
	_changed()


func look_down(straight: bool) -> void:
	camera.look_down(straight)
	_refresh()


# --- Keys and mouse ---

func _process(delta: float) -> void:
	if not open or _map == null:
		return
	var wish := Vector3.ZERO
	if not _panel.is_typing() and not Input.is_key_pressed(KEY_CTRL):
		var keys := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		wish = Vector3(keys.x, Input.get_axis(&"dm_down", &"dm_up"), keys.y)
	camera.fly(wish, Input.is_action_pressed(&"run"), delta)


func _physics_process(_delta: float) -> void:
	if _held != null:
		var place := point_under(_mouse)
		if place != Vector3.INF:
			_held.global_position = _held.global_position.lerp(place, 0.4)


func _unhandled_input(event: InputEvent) -> void:
	if not open or _map == null:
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
	if _pressed_on != null and _held == null and _dragged > CLICK:
		_remember()
		_held = _pressed_on
		_is_new = false
		_held.lift(true)


func _mouse_pressed(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				camera.zoom(1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		MOUSE_BUTTON_LEFT:
			_mouse = event.position
			_panel.stop_typing()
			if event.pressed:
				_dragged = 0.0
				if _held == null:
					_pressed_on = creature_under(_mouse)
					choose(_pressed_on)
			elif _held != null:
				_put_down(event.shift_pressed)
			if not event.pressed:
				_pressed_on = null
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_dragged = 0.0
				_mouse = event.position
				_right_down = true
			elif _right_down:
				_stop_looking()
				if _dragged <= CLICK:
					_right_clicked()


func _right_clicked() -> void:
	if _held != null:
		drop_held()
	elif chosen != null:
		var place := point_under(_mouse)
		if place != Vector3.INF:
			send(chosen, place)


func _key_pressed(event: InputEventKey) -> bool:
	if event.is_command_or_control_pressed():
		if event.keycode == KEY_Z:
			undo()
			return true
		return false
	if event.is_action(&"dm_view"):
		_do(&"view")
	elif event.is_action(&"dm_turn"):
		_do(&"turn")
	elif event.is_action(&"dm_hide"):
		_do(&"hide")
	elif event.is_action(&"dm_remove"):
		_do(&"remove")
	elif event.is_action(&"release_mouse") and (_held != null or chosen != null):
		if _held != null:
			drop_held()
		else:
			choose(null)
	else:
		return false
	return true


func _do(what: StringName) -> void:
	match what:
		&"view":
			look_down(not camera.top_down)
		&"undo":
			undo()
		&"turn", &"hide":
			if chosen == null:
				return
			if chosen == _held: # Not on the table yet, so there is nothing to undo.
				if what == &"turn":
					_held.facing = wrapf(_held.facing + TURN_STEP, -PI, PI)
				else:
					_held.secret = not _held.secret
				_refresh()
			elif what == &"turn":
				turn(chosen, TURN_STEP)
			else:
				set_secret(chosen, not chosen.secret)
		&"remove":
			if chosen != null:
				remove(chosen)


func _put_down(again: bool) -> void:
	var place := point_under(_mouse)
	if place == Vector3.INF:
		if not _is_new:
			drop_held() # Nowhere to stand, so back it goes.
		return
	var held := _held
	if _is_new:
		_remember()
		creatures.append(held)
	_held = null
	held.lift(false)
	held.put_at(place)
	SoundKit.play("steps/rock_land", place, -8.0, 0.8 if held.squares > 1 else 1.1, 1.0, 4.0)
	if _is_new and not held.secret:
		held.enter()
	_changed()
	if _is_new and again: # Shift keeps handing out more of the same.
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

func creature_under(spot: Vector2) -> Creature:
	return _look(spot).get("collider") as Creature


## Ground or floor to stand on, or INF. Pointing at a wall gives the ground at its foot.
func point_under(spot: Vector2) -> Vector3:
	var people: Array[RID] = []
	for creature in creatures:
		people.append(creature.get_rid())
	if _held != null:
		people.append(_held.get_rid())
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
	var from := camera.project_ray_origin(spot)
	var unseen := besides.duplicate()
	for fence: CollisionObject3D in get_tree().get_nodes_in_group(&"unseen"):
		unseen.append(fence.get_rid())
	var roof := _map.get_node_or_null("Ceiling")
	if camera.top_down and roof != null:
		for part: CollisionObject3D in roof.find_children("*", "CollisionObject3D", true, false):
			unseen.append(part.get_rid())
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(spot) * 600.0, 1, unseen))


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


## "Thornmaw", then "Thornmaw 2" and so on.
func _free_title(kind: String) -> String:
	var taken: Array[String] = []
	for creature in creatures:
		taken.append(creature.title)
	var title := kind
	var count := 1
	while title in taken:
		count += 1
		title = "%s %d" % [kind, count]
	return title


func _table() -> Array:
	return creatures.map(func(creature: Creature) -> Dictionary: return creature.state())


func _remember() -> void:
	_undo.append(_table())
	if _undo.size() > MOST_UNDO:
		_undo.pop_front()


## Makes the map hold exactly these creatures. Those already there are changed, not made anew.
func _restore(table: Array) -> void:
	var here: Dictionary[int, Creature] = {}
	for creature in creatures:
		here[creature.number] = creature
	creatures.clear()
	for saved: Dictionary in table:
		var number := int(saved["number"])
		var creature := here.get(number) as Creature
		if creature == null:
			creature = _make(saved["kind"])
			creature.number = number
			_next = maxi(_next, number + 1)
			creature.rotation.y = saved["facing"]
		here.erase(number)
		creature.title = saved["title"]
		creature.facing = saved["facing"]
		creature.secret = saved["secret"]
		var place := Vector3(saved["place"][0], saved["place"][1], saved["place"][2])
		if not creature.place_now().is_equal_approx(place):
			creature.put_at(place)
		creatures.append(creature)
	for number in here:
		if chosen == here[number]:
			choose(null)
		here[number].queue_free()


func _clear() -> void:
	for creature in creatures:
		creature.queue_free()
	creatures.clear()
	_undo.clear()
	_lost.clear()


func _changed() -> void:
	_refresh()
	_save()


func _refresh() -> void:
	for creature in creatures:
		creature.mark(open, creature == chosen)
	if _held != null:
		_held.mark(open, true)
	_panel.visible = open
	_tags.visible = open
	_panel.show_chosen(chosen)
	_panel.show_view(camera.top_down)
	if _map != null:
		var roof := _map.get_node_or_null("Ceiling") as Node3D
		if roof != null:
			roof.visible = not (open and camera.top_down)


func _file() -> String:
	return "%s/%s.json" % [folder, _map.scene_file_path.get_file().get_basename()]


func _save() -> void:
	if not remembers or _map == null:
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(_file(), FileAccess.WRITE)
	if file == null:
		push_warning("The creatures on this map could not be saved.")
		return
	file.store_string(JSON.stringify({"version": 1, "creatures": _table() + _lost}, "\t"))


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
	_restore(known)
