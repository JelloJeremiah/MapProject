class_name WaterRipples
extends Node3D
## Makes water answer to characters: rings when they stand, a wave pushed ahead of them
## when they move, and a splash when they run or land in it. Anyone in the group "wades" is noticed.

const SPLASH: Shader = preload("res://shaders/splash.gdshader")
const RINGS: int = 32 # Same as in river.gdshader.
const WAKES: int = 6 # Characters that can have a wake at once. Same as in river.gdshader.
const TRAIL: int = 16 # Points in each wake. Same as in river.gdshader.
const TRAIL_GAP: float = 0.15 # Seconds between points.
const DROPS: int = 60
const DROP_LIFE: float = 0.5
const DRY: float = -INF

## Seconds between rings when standing still.
@export_range(0.3, 5.0, 0.1) var ring_gap: float = 1.1
## Strength of the wake and splashes. 0 turns them off.
@export_range(0.0, 3.0, 0.1) var strength: float = 1.0

## What each character was doing a moment ago: place, wet or not, time until the next ring and splash.
class Wader:
	var place: Vector3
	var wet: bool = false
	var moving: bool = false
	var slot: int = -1 # Which wake is theirs. -1 is none.
	var ring_in: float = 0.0
	var splash_in: float = 0.0

var rings_made: int = 0

var _look: ShaderMaterial
var _surface_at: Callable
var _rings := PackedVector4Array()
var _trails := PackedVector4Array() # WAKES groups of TRAIL points, newest first.
var _drops: MultiMeshInstance3D
var _drop_look: ShaderMaterial
var _next_drop: int = 0
var _clock: float = 0.0
var _waders: Dictionary[Node3D, Wader] = {}


## `surface_at` takes x and z and returns the water height there, or DRY.
func watch(look: ShaderMaterial, surface_at: Callable) -> void:
	_look = look
	_surface_at = surface_at
	_rings.resize(RINGS)
	_trails.resize(WAKES * TRAIL)
	_drop_look = PaintKit.bare_material(SPLASH, {&"life": DROP_LIFE, &"sheen_tint": 1.7, &"tint": Vector3.ZERO, &"strength": 0.8})
	_drops = WeatherEffects.make_swarm(self, QuadMesh.new(), DROPS, _drop_look)
	_drops.layers = WaterMirror.UNREFLECTED
	for index in DROPS:
		_drops.multimesh.set_instance_custom_data(index, Color(-10.0, 0.0, 0.0, 0.0))


func _process(delta: float) -> void:
	_clock += delta
	_look.set_shader_parameter(&"now", _clock)
	_drop_look.set_shader_parameter(&"now", _clock)


func _physics_process(delta: float) -> void:
	if _waders.keys().any(func(known: Variant) -> bool: return not is_instance_valid(known)):
		var left: Dictionary[Node3D, Wader] = {}
		for known: Variant in _waders.keys():
			if is_instance_valid(known):
				left[known] = _waders[known]
		_waders = left
	for node in get_tree().get_nodes_in_group(&"wades"):
		var body := node as Node3D
		if not _waders.has(body):
			_waders[body] = Wader.new()
			_waders[body].place = body.global_position
			_waders[body].slot = _free_slot(_waders[body])
		_wade(_waders[body], body.global_position, delta)


func _wade(wader: Wader, place: Vector3, delta: float) -> void:
	var moved := (place - wader.place) / delta
	wader.place = place
	var level: float = _surface_at.call(place.x, place.z)
	var wet := place.y < level - 0.04 and place.y > level - 2.0
	var pace := Vector2(moved.x, moved.z).length()
	if pace > 20.0: # Moved there by the game, not on foot.
		pace = 0.0
		moved = Vector3.ZERO
	var spot := Vector3(place.x, level, place.z)
	if wet and not wader.wet and moved.y < -1.5:
		_ring(spot, 2.2)
		for drop in 9:
			var way := Vector2.from_angle(drop * TAU / 9.0) * randf_range(0.15, 0.45)
			_splash(spot + Vector3(way.x, 0.0, way.y), randf_range(1.5, 3.0))
	wader.wet = wet
	var moving := wet and pace > 0.3
	_push_water(wader, spot, clampf(pace / 4.8, 0.3, 1.0) * strength if moving else 0.0)
	if wader.moving and not moving:
		wader.ring_in = 0.0
	wader.moving = moving
	if not wet:
		wader.ring_in = 0.0
		return
	wader.ring_in -= delta
	wader.splash_in -= delta
	if wader.ring_in <= 0.0 and not moving:
		_ring(spot, 0.6)
		wader.ring_in = ring_gap
	if pace > 1.0 and wader.splash_in <= 0.0:
		var ahead := Vector3(moved.x, 0.0, moved.z) / pace
		for drop in 2:
			var aside := ahead.cross(Vector3.UP) * randf_range(-0.4, 0.4)
			_splash(spot + ahead * (0.3 + pace * 0.15) + aside, pace * randf_range(0.2, 0.45))
		wader.splash_in = 0.9 / pace


## Points on the current wakes, for tests.
func wake_points() -> int:
	var count := 0
	for point in _trails:
		if point.w > 0.0 and _clock - point.z < 2.0:
			count += 1
	return count


func _free_slot(newcomer: Wader) -> int:
	var taken: Array[int] = []
	for wader: Wader in _waders.values():
		if wader != newcomer:
			taken.append(wader.slot)
	for slot in WAKES:
		if not taken.has(slot):
			return slot
	return -1


## Records where the character is pushing through the water. A `push` of 0 ends the wake,
## and what is already there rolls on by itself.
func _push_water(wader: Wader, spot: Vector3, push: float) -> void:
	if wader.slot < 0 or (push <= 0.0 and not wader.moving):
		return
	var head := wader.slot * TRAIL
	var here := Vector4(spot.x, spot.z, _clock, push)
	if push > 0.0 and not wader.moving:
		_shift_trail(head)
		_trails[head] = here
	if push <= 0.0 or not wader.moving or _clock - _trails[head + 1].z >= TRAIL_GAP:
		_shift_trail(head)
	_trails[head] = here
	_look.set_shader_parameter(&"trails", _trails)


func _shift_trail(head: int) -> void:
	for point in range(head + TRAIL - 1, head, -1):
		_trails[point] = _trails[point - 1]


func _ring(spot: Vector3, power: float) -> void:
	_rings[rings_made % RINGS] = Vector4(spot.x, spot.z, _clock, power * strength)
	rings_made += 1
	_look.set_shader_parameter(&"rings", _rings)


## `growth` 0 is the size of a raindrop's splash.
func _splash(spot: Vector3, growth: float) -> void:
	if strength <= 0.0:
		return
	_drops.multimesh.set_instance_transform(_next_drop, Transform3D(Basis(), spot))
	_drops.multimesh.set_instance_custom_data(_next_drop, Color(_clock, randf(), growth * strength, 0.0))
	_next_drop = (_next_drop + 1) % DROPS
