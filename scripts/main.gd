extends Node3D
## Starts the game: puts the player on the map and passes on keyboard and mouse input.

@onready var _player: Player = $Player
@onready var _camera: FollowCamera = $FollowCamera
@onready var _map: Node3D = $Map
@onready var _atmosphere: Atmosphere = $Atmosphere
@onready var _panel: LookPanel = $Hud/LookPanel
@onready var _controls: Label = $Hud/Controls


func _ready() -> void:
	GameInput.ensure_actions()
	var spawn: Marker3D = _map.get_node("SpawnPoint")
	_player.place_at(spawn.global_position)
	_camera.follow(_player)
	_panel.remember_defaults(_atmosphere)
	_atmosphere.start()
	_panel.build()
	_panel.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Let the view speak for itself after a while.
	create_tween().tween_property(_controls, "modulate:a", 0.0, 2.0).set_delay(12.0)


func _process(delta: float) -> void:
	_atmosphere.follow(_player.global_position)
	_atmosphere.press_grass(_player.global_position, _player.is_grounded(), delta)


func _physics_process(_delta: float) -> void:
	var keys := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_player.move_direction = _camera.to_world_direction(keys)
	_player.wants_run = Input.is_action_pressed(&"run")
	if Input.is_action_just_pressed(&"jump") and not _panel.visible:
		_player.request_jump()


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
