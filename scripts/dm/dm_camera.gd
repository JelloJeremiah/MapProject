class_name DmCamera
extends Camera3D
## The DM's own view: it flies anywhere, looks straight down on the table, or watches a fight from an angle, flattened
## as in old tactics games and turning by quarters. It does not read the keyboard itself.

## Metres per second near the ground. Higher up it goes faster, so crossing a map takes about as long.
@export_range(1.0, 40.0, 0.5) var speed: float = 7.0
## How much faster it goes with Shift held.
@export_range(1.0, 8.0, 0.1) var fast: float = 2.8
## How gently it starts, stops and turns. Lower is more like floating.
@export_range(1.0, 30.0, 0.5) var response: float = 7.0
@export_range(0.02, 1.0, 0.01) var mouse_sensitivity: float = 0.16
## Height above the ground when looking straight down, at first.
@export_range(5.0, 100.0, 1.0) var table_height: float = 24.0

## How steeply the tactics view looks down, in degrees. 90 is straight down.
@export_range(20.0, 70.0, 1.0) var tactics_tilt: float = 36.0
## How wide the tactics view's lens is. Lower is flatter, more like a drawing without perspective.
@export_range(10.0, 55.0, 1.0) var tactics_lens: float = 28.0

const FREE_LENS: float = 55.0
## Metres that somebody glanced at stands below the middle, clear of the result of the dice.
const GLANCE_BELOW: float = 4.0
## Share of the way to the fight that is left out, so hills and houses right in front of the lens do not fill the view.
const TACTICS_NEAR: float = 0.6
const LOWEST: float = 0.6
const HIGHEST: float = 130.0
const STEEPEST: float = -89.9

## Looking straight down.
var top_down: bool = false
## Watching a fight from an angle.
var tactical: bool = false

var _map: GameMap
var _place := Vector3.ZERO
var _turn := Vector2.ZERO # Tilt and heading being eased toward, in degrees.
var _seen := Vector2.ZERO
var _velocity := Vector3.ZERO
var _aim := Vector3.ZERO # The spot the tactics view turns around, being eased toward.
var _aim_seen := Vector3.ZERO
var _away: float = 40.0 # How far the tactics view stands from it.
var _away_seen: float = 40.0
var _tilt_before: float = -35.0
var _open_air := Vector3.ZERO # The last place that was not inside a cave's rock.


func _ready() -> void:
	far = 7000.0
	fov = FREE_LENS
	cull_mask &= ~WaterMirror.ONLY_REFLECTED


func enter(map: GameMap) -> void:
	_map = map


## Jumps to a view, then drifts on to one a little higher and farther back.
func start_from(view: Transform3D, rise: Vector3) -> void:
	global_transform = view
	_seen = Vector2(view.basis.get_euler().x, view.basis.get_euler().y) * 180.0 / PI
	top_down = false
	tactical = false
	fov = FREE_LENS
	near = 0.05
	_velocity = Vector3.ZERO
	_turn = Vector2(-32.0, _seen.y)
	_open_air = view.origin
	_place = view.origin + rise.rotated(Vector3.UP, view.basis.get_euler().y)
	_keep_inside()


## `wish` is sideways, up and back, each from -1 to 1.
func fly(wish: Vector3, hurry: bool, delta: float) -> void:
	fov = lerpf(fov, tactics_lens if tactical else FREE_LENS, 1.0 - exp(-response * delta))
	if tactical:
		_circle(wish, hurry, delta)
		return
	var pace := speed * clampf(_height() / 9.0, 0.7, 5.0) * (fast if hurry else 1.0)
	var goal := Vector3(wish.x, 0.0, wish.z).limit_length(1.0).rotated(Vector3.UP, deg_to_rad(_turn.y)) + Vector3.UP * wish.y * 0.8
	_velocity = _velocity.lerp(goal * pace, 1.0 - exp(-response * delta))
	_place += _velocity * delta
	_keep_inside()
	var ease_in := 1.0 - exp(-response * delta)
	global_position = global_position.lerp(_place, ease_in)
	_seen = Vector2(lerpf(_seen.x, _turn.x, ease_in), rad_to_deg(lerp_angle(deg_to_rad(_seen.y), deg_to_rad(_turn.y), ease_in)))
	rotation = Vector3(deg_to_rad(_seen.x), deg_to_rad(_seen.y), 0.0)
	near = 0.05


## The same for the tactics view, which slides over the ground and swings around the spot it looks at.
func _circle(wish: Vector3, hurry: bool, delta: float) -> void:
	var ease_in := 1.0 - exp(-response * delta)
	var goal := Vector3(wish.x, 0.0, wish.z).limit_length(1.0).rotated(Vector3.UP, deg_to_rad(_turn.y))
	_velocity = _velocity.lerp(goal * speed * clampf(_away / 40.0, 0.5, 3.0) * (fast if hurry else 1.0), ease_in)
	_aim += _velocity * delta
	_aim.x = clampf(_aim.x, -_map.terrain.size_x * 0.5, _map.terrain.size_x * 0.5)
	_aim.z = clampf(_aim.z, -_map.terrain.size_z * 0.5, _map.terrain.size_z * 0.5)
	_aim_seen = _aim_seen.lerp(_aim, ease_in)
	_away_seen = lerpf(_away_seen, _away, ease_in)
	var turning := 1.0 - exp(-response * 0.7 * delta)
	_seen = Vector2(lerpf(_seen.x, _turn.x, turning), rad_to_deg(lerp_angle(deg_to_rad(_seen.y), deg_to_rad(_turn.y), turning)))
	rotation = Vector3(deg_to_rad(_seen.x), deg_to_rad(_seen.y), 0.0)
	global_position = _aim_seen + global_basis.z * _away_seen
	near = maxf(_away_seen * TACTICS_NEAR, 0.05) if absf(fov - tactics_lens) < 1.5 else 0.05


## Swings around to a fight, seen from `heading` in degrees. Without a place it stays where it looks now.
func watch_fight(middle: Vector3 = Vector3.INF, radius: float = 11.0, heading: float = NAN) -> void:
	if tactical and middle == Vector3.INF:
		return
	var before := focus()
	_aim = before if middle == Vector3.INF else middle
	if not tactical: # Start from the very same view.
		_away_seen = clampf(global_position.distance_to(before), 5.0, 60.0)
		_aim_seen = global_position - global_basis.z * _away_seen
	tactical = true
	top_down = false
	_velocity = Vector3.ZERO
	_away = clampf(radius / tan(deg_to_rad(tactics_lens * 0.5)), 16.0, 120.0)
	_turn = Vector2(-tactics_tilt, heading)
	if is_nan(heading):
		_turn.y = snappedf(_seen.y - 45.0, 90.0) + 45.0


## Lets the tactics view glide over to somebody.
func glance(place: Vector3) -> void:
	if tactical:
		_aim = place + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_turn.y)) * GLANCE_BELOW
		_velocity = Vector3.ZERO


## Goes back to flying, near what the tactics view showed.
func stop_watching() -> void:
	if not tactical:
		return
	tactical = false
	_velocity = Vector3.ZERO
	_turn = Vector2(-34.0, _turn.y)
	_place = _aim + Vector3(0.0, 0.55, 0.83).rotated(Vector3.UP, deg_to_rad(_turn.y)) * 15.0
	_open_air = _aim
	_keep_inside()


## Turns the tactics view on to the next corner: 1 or -1.
func turn_quarter(way: int) -> void:
	var corner := (_turn.y - 45.0) / 90.0
	corner = floorf(corner + 0.01) + 1.0 if way > 0 else ceilf(corner - 0.01) - 1.0
	_turn.y = wrapf(corner * 90.0 + 45.0, -180.0, 180.0)


func look_around(motion: Vector2) -> void:
	_turn.y = wrapf(_turn.y - motion.x * mouse_sensitivity, -180.0, 180.0)
	if tactical:
		_turn.x = clampf(_turn.x - motion.y * mouse_sensitivity, -75.0, -20.0)
	elif not top_down:
		_turn.x = clampf(_turn.x - motion.y * mouse_sensitivity, -88.0, 60.0)


## Moves nearer (1) or farther (-1).
func zoom(way: float) -> void:
	if tactical:
		_away = clampf(_away * pow(0.87, way), 14.0, 140.0)
		return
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


## Drifts to a view straight down on a round area.
func show_area(middle: Vector3, radius: float) -> void:
	look_down(true)
	_place = middle + Vector3.UP * clampf(radius / tan(deg_to_rad(fov * 0.5)), 12.0, 80.0)
	_keep_inside()


## The spot on the ground in the middle of the view, never very far off.
func focus() -> Vector3:
	if tactical:
		return _aim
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
