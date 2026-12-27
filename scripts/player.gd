class_name Player
extends CharacterBody3D
## A character that walks, runs and jumps. It does not read the keyboard itself:
## something else sets [member move_direction] and calls [method request_jump].

@export_group("Speed")
## Walking speed, in metres per second.
@export_range(1.0, 10.0, 0.1) var walk_speed: float = 2.4
## Running speed, in metres per second.
@export_range(2.0, 20.0, 0.1) var run_speed: float = 4.8
## How quickly the character reaches full speed and stops. Higher is snappier.
@export_range(5.0, 100.0, 1.0) var acceleration: float = 16.0
## How much control there is in mid-air. 0 is none, 1 is the same as on the ground.
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.35
## How quickly the character turns to face where it is going.
@export_range(1.0, 30.0, 0.5) var turn_speed: float = 8.0

@export_group("Jump")
## Jump height, in metres.
@export_range(0.3, 5.0, 0.1) var jump_height: float = 1.3
## Pull of gravity. Higher feels heavier, lower feels floatier.
@export_range(5.0, 50.0, 0.5) var gravity: float = 20.0

## Forgiveness windows, in seconds, for pressing jump slightly late or early.
const COYOTE_TIME: float = 0.1
const JUMP_BUFFER: float = 0.12
const FALL_LIMIT: float = -30.0

## Flat direction to move in, with a length from 0 to 1.
var move_direction: Vector3 = Vector3.ZERO
var wants_run: bool = false
var spawn_position: Vector3 = Vector3.ZERO

var _jump_requested_for: float = 0.0
var _time_since_ground: float = 0.0
var _stride: float = 0.0

@onready var _model: Node3D = $Model


func _ready() -> void:
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D"):
		var plain := part.get_surface_override_material(0) as StandardMaterial3D
		if plain != null:
			part.set_surface_override_material(0, PaintKit.paint(plain.albedo_color))


func request_jump() -> void:
	_jump_requested_for = JUMP_BUFFER


func place_at(point: Vector3) -> void:
	spawn_position = point
	global_position = point
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	var on_ground := is_on_floor()
	_time_since_ground = 0.0 if on_ground else _time_since_ground + delta
	if not on_ground:
		velocity.y -= gravity * delta

	if _jump_requested_for > 0.0 and _time_since_ground <= COYOTE_TIME:
		velocity.y = sqrt(2.0 * gravity * jump_height)
		_jump_requested_for = 0.0
		_time_since_ground = COYOTE_TIME + 1.0
	_jump_requested_for = maxf(_jump_requested_for - delta, 0.0)

	var speed := run_speed if wants_run else walk_speed
	var target := move_direction.limit_length(1.0) * speed
	var rate := acceleration * (1.0 if on_ground else air_control) * delta
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, rate)
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()

	if global_position.y < FALL_LIMIT:
		place_at(spawn_position)
	_animate_stand_in(delta)


## Placeholder motion until the real animated character arrives in step 4.
func _animate_stand_in(delta: float) -> void:
	if move_direction.length_squared() > 0.01:
		var facing := atan2(-move_direction.x, -move_direction.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, facing, 1.0 - exp(-turn_speed * delta))
	var speed := Vector2(velocity.x, velocity.z).length()
	var effort := clampf(speed / run_speed, 0.0, 1.0) if is_on_floor() else 0.0
	_stride += speed * delta * 2.0
	_model.position.y = absf(sin(_stride)) * 0.1 * effort
	_model.rotation.x = lerpf(_model.rotation.x, -0.2 * effort, 1.0 - exp(-10.0 * delta))
