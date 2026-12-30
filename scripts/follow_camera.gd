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

@export_group("Shooting")
## How much shots and impacts shake the view. 0 is not at all.
@export_range(0.0, 2.0, 0.05) var quake_amount: float = 0.8
## How far a shot throws the view upward.
@export_range(0.0, 2.0, 0.05) var kick_amount: float = 1.0
@export_group("Aiming")
## Distance behind the character while aiming, in metres.
@export_range(0.8, 5.0, 0.1) var aim_distance: float = 1.9
## How far the view moves over the right shoulder, in metres.
@export_range(0.0, 1.5, 0.05) var aim_aside: float = 0.7
## How much narrower the view gets, in degrees.
@export_range(0.0, 40.0, 0.5) var aim_narrow: float = 14.0

const MIN_PITCH: float = -70.0
const MAX_PITCH: float = 35.0

var target: Player

## How wide the view is meanwhile, in degrees. Narrow flatters people and brings them closer.
const STAGE_VIEW: float = 40.0

## How much a change of form leads the view, from 0 to 1, and where it wants it: turned and tilted (radians), distance, height.
var staged: float = 0.0
var stage := Vector4.ZERO
## A burst of streaks past the edges of the picture, from 0 to 1.
var punch: float = 0.0

var _own_turn := Vector2.ZERO # Where the player left the view, to come back to.
var _was_staged: bool = false
var _mouse_rest: float = 0.0 # Seconds since the mouse last moved.
var _view: float = 0.0 # The normal width of the view.
var _seen: Vehicle
var _rush: float = 0.0
var _quake: float = 0.0
var _shaken: float = 0.0
var _jolt: float = 0.0 # How far the view is thrown up, in radians.
var _jolt_speed: float = 0.0
var _jolt_aside: float = 0.0
var _aim: float = 0.0 # 0 is the usual view, 1 is over the shoulder.
var _aside: float = 0.0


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
	add_to_group(&"feels_quakes")
	rotation_degrees.x = -12.0
	spring_length = distance


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_rest = 0.0
		var motion := (event as InputEventMouseMotion).screen_relative * mouse_sensitivity
		if _was_staged:
			return
		rotation_degrees.y = wrapf(rotation_degrees.y - motion.x, -180.0, 180.0)
		var tilt := motion.y if invert_y else -motion.y
		rotation_degrees.x = clampf(rotation_degrees.x + tilt, MIN_PITCH, MAX_PITCH)
	elif event is InputEventMouseButton and event.is_pressed() and not (target != null and target.is_aiming()): # The wheel picks elements meanwhile.
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance - 0.6, closest_zoom)
		elif button == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance + 0.6, farthest_zoom)


func _physics_process(delta: float) -> void:
	if target == null:
		return
	_lead_view()
	_aim = lerpf(_aim, 1.0 if target.is_aiming() else 0.0, 1.0 - exp(-9.0 * delta))
	global_position = global_position.lerp(_focus_point() + _over_shoulder(), 1.0 - exp(-lerpf(follow_speed, 40.0, _aim) * delta))
	var back := lerpf(distance + _ride_along(delta), minf(aim_distance, distance), _aim)
	spring_length = lerpf(spring_length, lerpf(back, stage.z, staged), 1.0 - exp(-10.0 * delta))
	if _aim > 0.001:
		($Camera as Camera3D).fov = _view - aim_narrow * _aim
	if staged > 0.0:
		($Camera as Camera3D).fov = lerpf(_view, STAGE_VIEW, staged)


## Something heavy happened there: the view shakes, less the farther away it is.
func feel_quake(place: Vector3, strength: float) -> void:
	var near := 1.0 - smoothstep(4.0, 55.0, global_position.distance_to(place))
	_quake = minf(_quake + strength * near * quake_amount, 1.5)


## The gun throws the view upward, and it comes back by itself.
func kick(strength: float) -> void:
	_jolt_speed += strength * 0.42 * kick_amount
	_jolt_aside = randf_range(-1.0, 1.0)


## Only the picture moves. Where the crosshair points stays where the player put it.
func _process(delta: float) -> void:
	if _quake <= 0.0 and _jolt == 0.0 and _jolt_speed == 0.0:
		return
	_quake = maxf(_quake - delta * (1.1 + _quake * 1.6), 0.0)
	_shaken += delta
	_jolt_speed += (-210.0 * _jolt - 21.0 * _jolt_speed) * delta
	_jolt += _jolt_speed * delta
	if absf(_jolt) < 0.00005 and absf(_jolt_speed) < 0.0005:
		_jolt = 0.0
		_jolt_speed = 0.0
	var much := _quake * _quake
	var camera := $Camera as Camera3D
	camera.rotation = Vector3(_jolt + much * 0.022 * _wobble(0.0), _jolt * 0.25 * _jolt_aside + much * 0.018 * _wobble(7.3), much * 0.026 * _wobble(3.1))
	camera.h_offset = much * 0.045 * _wobble(5.7)
	camera.v_offset = much * 0.055 * _wobble(1.9)


func _wobble(own: float) -> float:
	return sin(_shaken * 61.0 + own) * 0.6 + sin(_shaken * 97.0 + own * 2.3) * 0.4


## While someone changes form the view goes around them, and then back to where the player had it.
func _lead_view() -> void:
	if staged > 0.0 and not _was_staged:
		_own_turn = Vector2(rotation.x, rotation.y)
	if staged > 0.0 or _was_staged:
		rotation = Vector3(lerpf(_own_turn.x, stage.y, staged), lerp_angle(_own_turn.y, stage.x, staged), 0.0)
	_was_staged = staged > 0.0


## To the right, but never into a wall.
func _over_shoulder() -> Vector3:
	if _aim < 0.001:
		_aside = 0.0
		return Vector3.ZERO
	var right := global_basis.x * aim_aside * _aim
	var from := _focus_point()
	var hit := _look(from, from + right.normalized() * (right.length() + 0.35))
	var room := 1.0 if hit.is_empty() else clampf(((hit.position as Vector3).distance_to(from) - 0.35) / right.length(), 0.0, 1.0)
	_aside = lerpf(_aside, room, 0.3)
	return right * _aside


func _look(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, collision_mask, [target.get_rid()]))


## What the middle of the screen is on. Call during a physics frame.
func aim_point() -> Vector3:
	var ahead := -global_basis.z
	var from := global_position + ahead * 0.6 # Past the character, so nothing beside them is hit.
	var hit := _look(from, from + ahead * 150.0)
	var far := 150.0 if hit.is_empty() else (hit.position as Vector3).distance_to(from)
	return from + ahead * maxf(far, 2.5)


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
		pace = clampf(absf(_seen.forward_speed) / _seen.fastest(), 0.0, 1.0)
		if _mouse_rest > 1.2 and _seen.forward_speed > 1.5:
			var swing := 1.0 - exp(-riding_swing * delta * smoothstep(1.5, 6.0, _seen.forward_speed))
			rotation.y = lerp_angle(rotation.y, _seen.global_rotation.y, swing)
			rotation.x = lerp_angle(rotation.x, deg_to_rad(-9.0), swing * 0.5)
	_rush = lerpf(_rush, target.rush(), 1.0 - exp(-(4.0 if target.rush() > _rush else 6.0) * delta))
	camera.fov = lerpf(camera.fov, _view + riding_widen * pace, 1.0 - exp(-3.0 * delta)) if _seen != null or _rush < 0.001 else _view + sprint_widen * _rush
	return 0.0 if _seen == null else riding_distance + pace * 1.2


## How strongly the world should streak past, for the final picture.
func rush() -> float:
	return maxf(_rush, punch)


func _focus_point() -> Vector3:
	return target.global_position + Vector3.UP * lerpf(look_height, stage.w, staged)
