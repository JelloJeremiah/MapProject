class_name Habits
extends SkeletonModifier3D
## Now and then plays one of a character's small habits on top of standing, walking or running: a hand through the hair,
## a yawn, a look around. Which one, when and how fast is random, and none comes back until most others have had a turn.
## Each clip says for itself when it fits: "when" (stand, walk, run, or something to be busy with), "after" (seconds of standing still first),
## "chance" (how likely next to the others), "looks" (expressions) and "holds" (things in the hand: name, from when, until when). tools/save_clip.gd makes them.

## Seconds to ease in and out.
const EASE: float = 0.3
## Seconds to let go when something else happens. Feet must be free sooner than hands.
const LET_GO: float = 0.55
const LET_GO_FEET: float = 0.25
## The share of the fitting habits that must pass before one may return.
const REST_SHARE: float = 0.65

var moves: AnimationLibrary
var gap_standing: float = 20.0
var gap_moving: float = 32.0
## Shows an expression: name, amount, seconds in, held and out.
var expression: Callable
## Puts things in the character's hand, by name, and everything else away.
var grab: Callable

var _clip: Animation
var _bones: Array[int] = [] # One for each track.
var _on_top: Array[bool] = []
var _ways: Array[Quaternion] = [] # From what the body does to what the habit wants.
var _time: float = 0.0
var _rate: float = 1.0
var _weight: float = 0.0
var _letting_go: bool = false
var _legs: Array[bool] = []
var _looks: Array = []
var _holds: Array = []
var _held: Array = []
var _doing: StringName = &""
var _doing_for: float = 0.0
var _wait: float = 7.0
var _lately: Array[StringName] = []


func busy() -> bool:
	return _clip != null


func stop() -> void:
	_clip = null
	_weight = 0.0
	_holds = []
	_take([])


## Call every physics frame with what the character is doing: stand, walk, run, or nothing when no habit fits.
func live(doing: StringName, delta: float) -> void:
	if doing != _doing:
		_doing = doing
		_doing_for = 0.0
		_wait = maxf(_wait, randf_range(2.5, 6.0))
		if _clip != null and not doing in _clip.get_meta(&"when"):
			_letting_go = true
	_doing_for += delta
	if _clip != null:
		_go_on(delta)
	elif doing != &"":
		_wait -= delta
		if _wait <= 0.0:
			var chosen := choose()
			if chosen != &"":
				play(chosen)
			_wait = _next_gap()


## Mostly near the average, sometimes much sooner or later, so it never feels like a clock.
func _next_gap() -> float:
	if not _doing in [&"stand", &"walk", &"run"]: # Busy with something: straight on to the next part of it.
		return randf_range(0.6, 2.2)
	var usual := gap_standing if _doing == &"stand" else (gap_moving if _doing == &"walk" else gap_moving * 2.0)
	return usual * (0.45 + 1.1 * randf() * randf() + 0.55 * randf())


func choose() -> StringName:
	var fitting: Array[StringName] = []
	for habit in moves.get_animation_list():
		var clip := moves.get_animation(habit)
		if _doing in clip.get_meta(&"when") and (_doing != &"stand" or _doing_for >= float(clip.get_meta(&"after", 0.0))):
			fitting.append(habit)
	var resting := _lately.slice(-int(fitting.size() * REST_SHARE)) if fitting.size() > 1 else []
	var chances: PackedFloat32Array = []
	for habit in fitting:
		chances.append(0.0 if habit in resting else float(moves.get_animation(habit).get_meta(&"chance", 1.0)))
	var pick := RandomNumberGenerator.new().rand_weighted(chances)
	return fitting[pick] if pick >= 0 else &""


func play(habit: StringName) -> void:
	_clip = moves.get_animation(habit)
	_time = 0.0
	_weight = 0.0
	_letting_go = false
	_rate = randf_range(0.88, 1.1)
	_looks = (_clip.get_meta(&"looks", []) as Array).duplicate()
	_holds = _clip.get_meta(&"holds", [])
	_take([])
	_lately.erase(habit)
	_lately.append(habit)
	_bones.clear()
	_on_top.clear()
	_ways.clear()
	_legs.clear()
	var added: PackedStringArray = _clip.get_meta(&"added")
	for track in _clip.get_track_count():
		var bone := _clip.track_get_path(track).get_concatenated_subnames()
		_bones.append(get_skeleton().find_bone(bone))
		_on_top.append(bone in added)
		_ways.append(Quaternion.IDENTITY)
		_legs.append(bone.get_slice("_", 0) in ["pelvis", "thigh", "calf", "foot", "ball"])


func _go_on(delta: float) -> void:
	_time += delta * _rate
	var goal := 0.0 if _letting_go else clampf((_clip.length - _time) / EASE, 0.0, 1.0)
	_weight = move_toward(_weight, goal, delta / (LET_GO if _letting_go else EASE))
	while not _letting_go and not _looks.is_empty() and _time >= float(_looks[0][0]):
		var look: Array = _looks.pop_front()
		expression.call(look[1], look[2], look[3], look[4], look[5])
	if not _letting_go: # Interrupted, it keeps what it holds until the hand is down.
		_take(_holds.filter(func(what: Array) -> bool: return _time >= float(what[1]) and _time < float(what[2])).map(
				func(what: Array) -> String: return what[0]))
	if _time >= _clip.length or (_letting_go and _weight <= 0.0):
		stop()


## Only speaks up when something changes, so that it never empties a hand somebody else has filled.
func _take(things: Array) -> void:
	if things == _held:
		return
	_held = things
	if grab.is_valid():
		grab.call(things)


func _process_modification_with_delta(_delta: float) -> void:
	if _clip == null or _weight <= 0.0:
		return
	var skeleton := get_skeleton()
	var arms := smoothstep(0.0, 1.0, _weight)
	var legs := smoothstep(0.0, 1.0, 1.0 - (1.0 - _weight) * LET_GO / LET_GO_FEET) if _letting_go else arms
	for track in _bones.size():
		var bone := _bones[track]
		var share := legs if _legs[track] else arms
		if _clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
			var place := _clip.position_track_interpolate(track, _time) * skeleton.motion_scale
			skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone).lerp(place, share))
			continue
		var turned := _clip.rotation_track_interpolate(track, _time)
		var now := skeleton.get_bone_pose_rotation(bone)
		var way := turned if _on_top[track] else now.inverse() * turned
		# The short way round, but once let go never change direction, or a raised arm could whip about.
		_ways[track] = -way if way.dot(_ways[track] if _letting_go else Quaternion.IDENTITY) < 0.0 else way
		skeleton.set_bone_pose_rotation(bone, (now * _part_of(_ways[track], share)).normalized())


static func _part_of(turn: Quaternion, share: float) -> Quaternion:
	var axis := Vector3(turn.x, turn.y, turn.z)
	var size := axis.length()
	if size < 0.00001:
		return Quaternion.IDENTITY
	return Quaternion(axis / size, 2.0 * atan2(size, turn.w) * share)
