class_name FollowCamera
extends SpringArm3D
## Third-person camera: orbits the target with the mouse and avoids walls.

## How fast the view turns when the mouse moves.
@export_range(0.02, 1.0, 0.01) var mouse_sensitivity: float = 0.15
## Flip up and down.
@export var invert_y: bool = false
## Starting distance behind the character, in metres.
@export_range(2.0, 15.0, 0.1) var distance: float = 5.5
@export_range(1.0, 5.0, 0.1) var closest_zoom: float = 2.5
@export_range(5.0, 30.0, 0.5) var farthest_zoom: float = 12.0
## Height of the point the camera looks at, in metres above the feet.
@export_range(0.0, 3.0, 0.05) var look_height: float = 1.6
## How tightly the camera follows. Lower is looser and more cinematic.
@export_range(2.0, 40.0, 0.5) var follow_speed: float = 18.0

const MIN_PITCH: float = -70.0
const MAX_PITCH: float = 35.0

var target: Player


func follow(player: Player) -> void:
	target = player
	add_excluded_object(player.get_rid())
	global_position = _focus_point()


## Turns keyboard left/right/forward/back into a direction relative to the view.
func to_world_direction(input: Vector2) -> Vector3:
	return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, rotation.y)


func _ready() -> void:
	top_level = true
	collision_mask = 1 | 2 # 2 is rock that only the camera bumps into, such as cliff ledges.
	rotation_degrees.x = -12.0
	spring_length = distance


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := (event as InputEventMouseMotion).screen_relative * mouse_sensitivity
		rotation_degrees.y = wrapf(rotation_degrees.y - motion.x, -180.0, 180.0)
		var tilt := motion.y if invert_y else -motion.y
		rotation_degrees.x = clampf(rotation_degrees.x + tilt, MIN_PITCH, MAX_PITCH)
	elif event is InputEventMouseButton and event.is_pressed():
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance - 0.6, closest_zoom)
		elif button == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance + 0.6, farthest_zoom)


func _physics_process(delta: float) -> void:
	if target == null:
		return
	global_position = global_position.lerp(_focus_point(), 1.0 - exp(-follow_speed * delta))
	spring_length = lerpf(spring_length, distance, 1.0 - exp(-10.0 * delta))


func _focus_point() -> Vector3:
	return target.global_position + Vector3.UP * look_height
