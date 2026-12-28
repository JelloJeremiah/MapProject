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
@export_group("Riding")
## Extra distance behind a vehicle, in metres.
@export_range(0.0, 6.0, 0.1) var riding_distance: float = 0.6
## How quickly the view swings back behind a vehicle once the mouse rests.
@export_range(0.0, 6.0, 0.1) var riding_swing: float = 2.0
## How much wider the view gets at speed, in degrees.
@export_range(0.0, 25.0, 0.5) var riding_widen: float = 9.0

@export_group("Sprinting")
## How much wider the view gets when a character with enhanced speed runs flat out, in degrees.
@export_range(0.0, 25.0, 0.5) var sprint_widen: float = 9.0

const MIN_PITCH: float = -70.0
const MAX_PITCH: float = 35.0

var target: Player

var _mouse_rest: float = 0.0 # Seconds since the mouse last moved.
var _view: float = 0.0 # The normal width of the view.
var _seen: Motorcycle
var _rush: float = 0.0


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
		_mouse_rest = 0.0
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
	spring_length = lerpf(spring_length, distance + _ride_along(delta), 1.0 - exp(-10.0 * delta))


## Trails behind a vehicle, a little farther and wider the faster it goes. Returns the extra distance.
func _ride_along(delta: float) -> float:
	var camera := $Camera as Camera3D
	if _view == 0.0:
		_view = camera.fov
	if target.vehicle != _seen:
		if is_instance_valid(_seen):
			remove_excluded_object(_seen.get_rid())
		_seen = target.vehicle
		if _seen != null:
			add_excluded_object(_seen.get_rid())
	_mouse_rest += delta
	var pace := 0.0
	if _seen != null:
		pace = clampf(absf(_seen.forward_speed) / _seen.top_speed, 0.0, 1.0)
		if _mouse_rest > 1.2 and _seen.forward_speed > 1.5:
			var swing := 1.0 - exp(-riding_swing * delta * smoothstep(1.5, 6.0, _seen.forward_speed))
			rotation.y = lerp_angle(rotation.y, _seen.global_rotation.y, swing)
			rotation.x = lerp_angle(rotation.x, deg_to_rad(-9.0), swing * 0.5)
	_rush = lerpf(_rush, target.rush(), 1.0 - exp(-(4.0 if target.rush() > _rush else 6.0) * delta))
	camera.fov = lerpf(camera.fov, _view + riding_widen * pace, 1.0 - exp(-3.0 * delta)) if _seen != null or _rush < 0.001 else _view + sprint_widen * _rush
	return 0.0 if _seen == null else riding_distance + pace * 1.2


## How strongly the world should streak past, for the final picture.
func rush() -> float:
	return _rush


func _focus_point() -> Vector3:
	return target.global_position + Vector3.UP * look_height
