class_name DmCamera
extends Camera3D
## The DM's own view: it flies anywhere, or looks straight down on the table. It does not read the keyboard itself.

## Metres per second near the ground. Higher up it goes faster, so crossing a map takes about as long.
@export_range(1.0, 40.0, 0.5) var speed: float = 7.0
## How much faster it goes with Shift held.
@export_range(1.0, 8.0, 0.1) var fast: float = 2.8
## How gently it starts, stops and turns. Lower is more like floating.
@export_range(1.0, 30.0, 0.5) var response: float = 7.0
@export_range(0.02, 1.0, 0.01) var mouse_sensitivity: float = 0.16
## Height above the ground when looking straight down, at first.
@export_range(5.0, 100.0, 1.0) var table_height: float = 24.0

const LOWEST: float = 0.6
const HIGHEST: float = 130.0
const STEEPEST: float = -89.9

## Looking straight down.
var top_down: bool = false
## Looking straight down, everything above this height is left out, so a fight under a roof can be seen.
var cut: float = INF

var _map: GameMap
var _place := Vector3.ZERO
var _turn := Vector2.ZERO # Tilt and heading being eased toward, in degrees.
var _seen := Vector2.ZERO
var _velocity := Vector3.ZERO
var _tilt_before: float = -35.0
var _open_air := Vector3.ZERO # The last place that was not inside a cave's rock.


func _ready() -> void:
	far = 7000.0
	fov = 55.0
	cull_mask &= ~WaterMirror.ONLY_REFLECTED


func enter(map: GameMap) -> void:
	_map = map


## Jumps to a view, then drifts on to one a little higher and farther back.
func start_from(view: Transform3D, rise: Vector3) -> void:
	global_transform = view
	_seen = Vector2(view.basis.get_euler().x, view.basis.get_euler().y) * 180.0 / PI
	top_down = false
	_velocity = Vector3.ZERO
	_turn = Vector2(-32.0, _seen.y)
	_open_air = view.origin
	_place = view.origin + rise.rotated(Vector3.UP, view.basis.get_euler().y)
	_keep_inside()


## `wish` is sideways, up and back, each from -1 to 1.
func fly(wish: Vector3, hurry: bool, delta: float) -> void:
	var pace := speed * clampf(_height() / 9.0, 0.7, 5.0) * (fast if hurry else 1.0)
	var goal := Vector3(wish.x, 0.0, wish.z).limit_length(1.0).rotated(Vector3.UP, deg_to_rad(_turn.y)) + Vector3.UP * wish.y * 0.8
	_velocity = _velocity.lerp(goal * pace, 1.0 - exp(-response * delta))
	_place += _velocity * delta
	_keep_inside()
	var ease_in := 1.0 - exp(-response * delta)
	global_position = global_position.lerp(_place, ease_in)
	_seen = Vector2(lerpf(_seen.x, _turn.x, ease_in), rad_to_deg(lerp_angle(deg_to_rad(_seen.y), deg_to_rad(_turn.y), ease_in)))
	rotation = Vector3(deg_to_rad(_seen.x), deg_to_rad(_seen.y), 0.0)
	near = maxf(global_position.y - cut, 0.05) if top_down and _seen.x < -89.0 else 0.05


func look_around(motion: Vector2) -> void:
	_turn.y = wrapf(_turn.y - motion.x * mouse_sensitivity, -180.0, 180.0)
	if not top_down:
		_turn.x = clampf(_turn.x - motion.y * mouse_sensitivity, -88.0, 60.0)


## Moves nearer (1) or farther (-1).
func zoom(way: float) -> void:
	var step := _height() * 0.16 * way
	_place += Vector3.DOWN * step if top_down else -global_basis.z * maxf(absf(step), 0.6) * way
	_keep_inside()


## Changes between flying and looking straight down, keeping the same spot in the middle.
func look_down(straight: bool) -> void:
	if straight == top_down:
		return
	var middle := focus()
	top_down = straight
	if straight:
		_tilt_before = _turn.x
		_turn.x = STEEPEST
		_place = middle + Vector3.UP * table_height
	else:
		_turn.x = minf(_tilt_before, -20.0)
		_place = middle + Vector3(0.0, 0.55, 0.83).rotated(Vector3.UP, deg_to_rad(_turn.y)) * minf(_height(), 14.0)
	_keep_inside()


## Drifts to a view straight down on a round area. `squarely` also turns it the least bit needed for a grid to lie level.
func show_area(middle: Vector3, radius: float, squarely: bool = false) -> void:
	look_down(true)
	if squarely:
		_turn.y = snappedf(_turn.y, 90.0)
	_place = middle + Vector3.UP * clampf(radius / tan(deg_to_rad(fov * 0.5)), 12.0, 80.0)
	_keep_inside()


## The spot on the ground in the middle of the view, never very far off.
func focus() -> Vector3:
	var ahead := -(Basis.from_euler(Vector3(deg_to_rad(_turn.x), deg_to_rad(_turn.y), 0.0)).z)
	var reach := 25.0 if ahead.y > -0.2 else minf(_height() / -ahead.y, 60.0)
	var spot := _place + ahead * reach
	return Vector3(spot.x, _map.terrain.height_at(spot.x, spot.z), spot.z)


func _height() -> float:
	return maxf(_place.y - _map.terrain.height_at(_place.x, _place.z), LOWEST)


func _keep_inside() -> void:
	var land := _map.terrain
	_place.x = clampf(_place.x, -land.size_x * 0.5 - 40.0, land.size_x * 0.5 + 40.0)
	_place.z = clampf(_place.z, -land.size_z * 0.5 - 40.0, land.size_z * 0.5 + 40.0)
	if not top_down and land.ceiling_at(_place.x, _place.z) != INF:
		if land.edge_distance(_place.x, _place.z) > 0.85 and land.edge_distance(_place.x, _place.z) > land.edge_distance(_open_air.x, _open_air.z):
			_place = Vector3(_open_air.x, _place.y, _open_air.z) # Rock on every side, so it stops at the wall.
		_open_air = _place
	var ground := land.height_at(_place.x, _place.z)
	# A cave's roof only opens up for the view from above.
	var roof := HIGHEST + ground if top_down else minf(HIGHEST + ground, land.ceiling_at(_place.x, _place.z) - 0.5)
	_place.y = clampf(_place.y, ground + LOWEST, maxf(roof, ground + LOWEST))
