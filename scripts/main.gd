extends Node3D
## Starts the game: puts the player on the map and passes on keyboard and mouse input.

@onready var _player: Player = $Player
@onready var _camera: FollowCamera = $FollowCamera
@onready var _map: Node3D = $Map


func _ready() -> void:
	GameInput.ensure_actions()
	var spawn: Marker3D = _map.get_node("SpawnPoint")
	_player.place_at(spawn.global_position)
	_camera.follow(_player)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(_delta: float) -> void:
	var keys := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_player.move_direction = _camera.to_world_direction(keys)
	_player.wants_run = Input.is_action_pressed(&"run")
	if Input.is_action_just_pressed(&"jump"):
		_player.request_jump()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
