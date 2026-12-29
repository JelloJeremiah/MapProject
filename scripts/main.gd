extends Node3D
## Starts the game: puts the player on the map and passes on keyboard and mouse input.

const DEFAULT_CHARACTER: String = "Ranger"
## Shown for characters who can summon guns.
## Shown for characters with a second form.
const FORM_KEYS: String = "T battle mode and back"
const GUN_KEYS: String = "F summon or put away the gun   |   Q switch guns   |   Hold right mouse to aim"

var _changing_map: bool = false
var _maps: Dictionary[String, String] = {} # Name in the Tab menu, and scene.
var _characters: Dictionary[String, String] = {}
var _character: String = DEFAULT_CHARACTER
var _sound := Soundscape.new()
var _crosshair := Crosshair.new()
var _hint: Tween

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
	_enter_map()
	_camera.follow(_player)
	_player.form_changed.connect(func(folder: String) -> void:
		_character = folder.capitalize()
		_panel.show_character(_character))
	_panel.map_chosen.connect(change_map)
	_panel.remember_defaults(_atmosphere)
	_atmosphere.start()
	_maps = find_maps()
	_characters = find_characters()
	_panel.character_chosen.connect(change_character)
	_panel.build(_maps.keys(), _characters.keys(), _character)
	_panel.hide()
	$Hud.add_child(_crosshair)
	$Hud.move_child(_crosshair, 0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_show_controls()


## Lists the keys, then lets the view speak for itself after a while.
func _show_controls() -> void:
	if _hint != null:
		_hint.kill()
	_controls.text = GUN_KEYS if _player.model().has_guns() else _keys_text
	if _player.model().other_form != "":
		_controls.text = FORM_KEYS + "   |   " + _controls.text
	_controls.modulate.a = 1.0
	_hint = create_tween()
	_hint.tween_property(_controls, "modulate:a", 0.0, 2.0).set_delay(12.0)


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
static func find_characters() -> Dictionary[String, String]:
	var found := _scenes_in("res://characters")
	var ordered: Dictionary[String, String] = {DEFAULT_CHARACTER: found[DEFAULT_CHARACTER]}
	ordered.merge(found) # The default comes first in the menu.
	return ordered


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
	_player.wear(load(_characters[title]) as PackedScene)
	_show_controls()


func _enter_map() -> void:
	_atmosphere.enter(_map.surroundings)
	_player.place_at((_map.get_node("SpawnPoint") as Marker3D).global_position)
	_sound.enter(_map)


func _process(delta: float) -> void:
	_atmosphere.follow(_player.global_position)
	_atmosphere.streak(_camera.rush())
	_atmosphere.press_grass(_player.global_position, _player.is_grounded(), delta)
	_crosshair.strength = _player.model().aimed()
	_prompt.text = "" if _panel.visible or _changing_map else _player.prompt()


func _physics_process(_delta: float) -> void:
	var keys := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_player.move_direction = _camera.to_world_direction(keys)
	_player.drive_input = Vector2(keys.x, -keys.y)
	_player.wants_brake = Input.is_action_pressed(&"jump")
	_player.wants_run = Input.is_action_pressed(&"run")
	_player.wants_aim = Input.is_action_pressed(&"aim") and not _panel.visible
	_player.aim_point = _camera.aim_point()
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
	if event.is_action_pressed(&"toggle_look_panel"):
		_show_panel(not _panel.visible)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"release_mouse"):
		_show_panel(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed():
		_show_panel(false)


func _show_panel(open: bool) -> void:
	_panel.visible = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
