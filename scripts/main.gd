extends Node3D
## Starts the game: puts the player on the map and passes on keyboard and mouse input.

const DEFAULT_CHARACTER: String = "Ranger"
## Shown for characters with a second form.
const FORM_KEYS: String = "T battle mode and back"
## Shown for characters who can summon guns.
const GUN_KEYS: String = "F summon or put away the gun   |   Q switch guns   |   Hold right mouse to aim   |   Left mouse fires   |   1 to 8, or the wheel while aiming, picks the element"

var _changing_map: bool = false
var _maps: Dictionary[String, String] = {} # Name in the Tab menu, and scene.
var _characters: Dictionary[String, String] = {}
var _character: String = DEFAULT_CHARACTER
var _sound := Soundscape.new()
var _crosshair := Crosshair.new()
var _elements := ElementRow.new()
var _click_used: bool = false # The click that catches the mouse again is not a shot.
var _dm := DmScreen.new()
var _controls_fade: Tween

@onready var _player: Player = $Player
@onready var _camera: FollowCamera = $FollowCamera
@onready var _map: GameMap = $Map
@onready var _atmosphere: Atmosphere = $Atmosphere
@onready var _panel: LookPanel = $Hud/LookPanel
@onready var _controls: Label = $Hud/Controls
@onready var _keys_text: String = _controls.text
@onready var _prompt: Label = $Hud/Prompt
@onready var _loading: Label = $Hud/Loading


func _ready() -> void:
	GameInput.ensure_actions()
	_sound.name = "Soundscape"
	add_child(_sound)
	_sound.listen(_player, _atmosphere)
	_dm.name = "DmScreen"
	add_child(_dm)
	_dm.build($Hud as CanvasLayer, find_characters(), find_monsters(), [_player] as Array[Player])
	_dm.combat_changed.connect(_show_view)
	_dm.sheet_changed.connect(_make_room_for_sheet)
	_enter_map()
	_camera.follow(_player)
	_player.form_changed.connect(func(folder: String) -> void:
		_player.model().enter_map(_map.colors)
		_character = folder.capitalize()
		_panel.show_character(_character))
	_panel.map_chosen.connect(change_map)
	_panel.remember_defaults(_atmosphere)
	_atmosphere.start()
	if CrashFinder.wanted(): # From "Find the crash.bat".
		var finder := CrashFinder.new()
		add_child(finder)
		finder.watch(self, _atmosphere)
	_maps = find_maps()
	_characters = find_characters()
	_panel.character_chosen.connect(change_character)
	_panel.build(_maps.keys(), _characters.keys(), _character)
	_panel.hide()
	$Hud.add_child(_crosshair)
	$Hud.move_child(_crosshair, 0)
	$Hud.add_child(_elements)
	$Hud.move_child(_elements, 0)
	_player.fired.connect(_camera.kick)
	ShotEffects.prepare()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_show_controls(_own_controls())


## Swaps the map for another one and puts the player at its start.
func change_map(title: String) -> void:
	if _changing_map or not _maps.has(title) or _map.scene_file_path == _maps[title]:
		return
	_changing_map = true
	_loading.show()
	# Let the word "Loading" appear before the game is busy building.
	await get_tree().process_frame
	await get_tree().process_frame
	if _player.vehicle != null:
		_player.vehicle.release_rider() # The vehicle belongs to the map that is leaving.
	_dm.leave_map()
	remove_child(_map)
	_map.queue_free()
	_map = (load(_maps[title]) as PackedScene).instantiate()
	_map.name = "Map"
	add_child(_map)
	_enter_map()
	_atmosphere.set_quality(_atmosphere.quality) # The new map's grass and water follow it too.
	_loading.hide()
	_changing_map = false


## Every folder in maps/ that holds a scene of the same name is a map. Nothing else needs to list it.
static func find_maps() -> Dictionary[String, String]:
	return _scenes_in("res://maps")


## Characters work the same way, in characters/.
## The bare bodies named base_... are for building characters, not for playing, so only tests ask for them (with_bases).
static func find_characters(with_bases := false) -> Dictionary[String, String]:
	var found := _scenes_in("res://characters")
	if not with_bases:
		for title: String in found.keys():
			if title.begins_with("Base "):
				found.erase(title)
	var ordered: Dictionary[String, String] = {DEFAULT_CHARACTER: found[DEFAULT_CHARACTER]}
	ordered.merge(found) # The default comes first in the menu.
	return ordered


## And monsters for the DM screen, in creatures/.
static func find_monsters() -> Dictionary[String, String]:
	return _scenes_in("res://creatures")


static func _scenes_in(place: String) -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for folder in DirAccess.get_directories_at(place):
		var scene := "%s/%s/%s.tscn" % [place, folder, folder]
		if ResourceLoader.exists(scene):
			found[folder.capitalize()] = scene
	return found


## Swaps who the player looks like, right where they stand.
func change_character(title: String) -> void:
	if title == _character or not _characters.has(title):
		return
	_character = title
	_dm.close_sheet()
	_player.wear(load(_characters[title]) as PackedScene)
	_player.model().enter_map(_map.colors)
	_dm.give_sheet(_player)
	if not _dm.watching:
		_show_controls(_own_controls())


func _enter_map() -> void:
	_atmosphere.enter(_map.surroundings)
	_player.land = _map.terrain
	_player.model().enter_map(_map.colors)
	_player.place_at((_map.get_node("SpawnPoint") as Marker3D).global_position)
	_sound.enter(_map)
	_dm.enter_map(_map)


## Opens the DM screen, or returns to the character.
func show_dm_screen(open: bool) -> void:
	if open == _dm.open or _changing_map:
		return
	if open:
		_dm.enter(($FollowCamera/Camera as Camera3D).global_transform)
	else:
		_dm.leave()
	_show_view()


## The DM's view from above belongs to the players too while they fight. Otherwise theirs follows the character.
func _show_view() -> void:
	if _dm.watching:
		_dm.camera.make_current()
	else:
		($FollowCamera/Camera as Camera3D).make_current()
	_sound.away = _dm.camera if _dm.watching else null
	_show_controls((DmScreen.FIGHT_HINT if _dm.combat.active else DmScreen.HINT) if _dm.open else (DmScreen.COMBAT_HINT if _dm.watching else _own_controls()))
	_camera.set_process_unhandled_input(not _dm.watching) # The mouse and wheel belong to the view from above meanwhile.
	_show_panel(false)


## The keys of whoever is played.
func _own_controls() -> String:
	var words := GUN_KEYS if _player.model().has_guns() else _keys_text
	if _player.model().other_form != "":
		words = FORM_KEYS + "   |   " + words
	return words


## Shows what the keys do, then lets the view speak for itself after a while.
func _show_controls(words: String) -> void:
	if _controls_fade != null:
		_controls_fade.kill()
	_controls.text = words
	var in_fight := _dm.combat.active # Then the bar with the turns is at the top, and lists stand on both sides.
	_controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if in_fight else TextServer.AUTOWRAP_OFF
	_controls.offset_left = 370.0 if in_fight else 24.0
	_controls.offset_top = 112.0 if in_fight else 18.0
	_controls.size = Vector2(840.0, 0.0) if in_fight else Vector2(1076.0, 32.0)
	_controls.modulate.a = 1.0
	_controls_fade = create_tween()
	_controls_fade.tween_property(_controls, "modulate:a", 0.0, 2.0).set_delay(6.0 if in_fight else 12.0)


func _process(delta: float) -> void:
	_controls.visible = not _dm.shows_result() # They share the space at the top.
	_atmosphere.follow(_dm.camera.focus() if _dm.watching else _player.global_position)
	_atmosphere.streak(_camera.rush())
	_atmosphere.press_grass(_player.global_position, _player.is_grounded(), delta)
	_crosshair.strength = 0.0 if _dm.watching else _player.model().aimed()
	_elements.shown = _player.model().gun_out() and not _dm.watching and not _panel.visible
	_elements.choose(_player.element)
	_prompt.text = "" if _panel.visible or _changing_map or _dm.watching else _player.prompt()


func _physics_process(delta: float) -> void:
	if _dm.watching or _dm.is_writing():
		_player.wants_aim = false
	if _dm.watching: # The character waits, or walks from square to square.
		_player.move_direction = _dm.combat.push_for(_player, delta)
		_player.drive_input = Vector2.ZERO
		_player.wants_run = _dm.combat.is_hurrying(_player)
		_player.wants_brake = _player.vehicle != null
		return
	if _dm.is_writing(): # Those letters are not steps.
		_player.move_direction = Vector3.ZERO
		_player.drive_input = Vector2.ZERO
		_player.wants_run = false
		_player.wants_brake = _player.vehicle != null
		return
	var keys := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_player.move_direction = _camera.to_world_direction(keys)
	_player.drive_input = Vector2(keys.x, -keys.y)
	_player.wants_brake = Input.is_action_pressed(&"jump")
	_player.wants_run = Input.is_action_pressed(&"run")
	_player.wants_aim = Input.is_action_pressed(&"aim") and not _panel.visible
	_player.aim_point = _camera.aim_point()
	if not Input.is_action_pressed(&"fire"):
		_click_used = false
	elif not _click_used and not _panel.visible:
		_player.request_shot()
	for index in ShotElement.ORDER.size():
		if Input.is_action_just_pressed(StringName("element_%d" % (index + 1))) and not _panel.visible:
			_player.choose_element(index)
	if Input.is_action_just_pressed(&"summon_gun") and not _panel.visible:
		_player.toggle_gun()
	if Input.is_action_just_pressed(&"change_form") and not _panel.visible:
		_player.change_form()
	if Input.is_action_just_pressed(&"switch_gun") and not _panel.visible:
		_player.switch_gun()
	if Input.is_action_just_pressed(&"jump") and not _panel.visible:
		_player.request_jump()
	if Input.is_action_just_pressed(&"interact") and not _panel.visible:
		_player.interact()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_look_panel") and not _dm.is_writing():
		_show_panel(not _panel.visible)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and _dm.is_writing() and not event.is_action(&"release_mouse"):
		return
	if event.is_action_pressed(&"toggle_dm_screen"):
		show_dm_screen(not _dm.open)
	elif event.is_action_pressed(&"toggle_sheet") and not _changing_map:
		_dm.toggle_sheet()
	elif event.is_action_pressed(&"release_mouse") and _dm.sheet_is_open():
		_dm.close_sheet()
	elif event.is_action_pressed(&"release_mouse"):
		_show_panel(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed():
		_click_used = _click_used or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
		_show_panel(false)
	elif event is InputEventMouseButton and event.is_pressed() and _player.is_aiming() and not _dm.watching:
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
			_player.choose_element(_player.element + (1 if button == MOUSE_BUTTON_WHEEL_DOWN else -1))


## A sheet needs the mouse, and the corner where the Tab menu opens.
func _make_room_for_sheet() -> void:
	if _dm.sheet_is_open():
		_panel.hide()
		_dm.make_room(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _dm.sheet_is_open() or _panel.visible or _dm.watching else Input.MOUSE_MODE_CAPTURED


func _show_panel(open: bool) -> void:
	if open or not _dm.watching: # On the DM screen a sheet stays open beside whatever is clicked.
		_dm.close_sheet()
	_panel.visible = open
	_dm.make_room(open)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open or _dm.watching else Input.MOUSE_MODE_CAPTURED
