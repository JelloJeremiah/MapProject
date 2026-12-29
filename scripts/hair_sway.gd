class_name HairSway
extends SkeletonModifier3D
## Swings long hair softly. It follows the character's smoothed speed, not each small step of their movement, so it never
## trembles, and it looks the same at any number of pictures a second. Bones are named "hair_<lock>_1", "hair_<lock>_2" and so on.
## It also swings loose jackets, whose chains "coat0_1", "coat0_2" go around the body and rest softly against the legs (add_cloth).

const STEP := 1.0 / 240.0
const LEG := 0.105 ## How thick a leg is to the cloth on it, in metres.
const WIDER := 2.5 ## Cloth beside a leg makes way too, this many times as far to the side, or the leg comes out between two strips.
const HANGS := 0.5 ## How much the next piece of such cloth follows the one above. 1 is stiff.
const ROUNDS := 16 ## The most tries to get cloth out of the legs, for each picture.
const FASTEST := 8.0 ## Speeds above this, in metres a second, are somebody being moved to another place.

## How quickly hair swings back: swings a second.
var pace := 1.0
## How far each part streams back for every metre a second, in radians.
var stream := 0.07
## How soon the swinging dies down. 1 stops without swinging past.
var calm := 0.55
## How far hair keeps hanging down when the head tilts: 0 turns with the head, 1 always hangs.
var hang := 0.35

## Lets every lock hang from its own bone and swing its own way out, for flaps and sash tails all around somebody.
var each_its_own := false

## Above 0, cloth never enters the legs: this is how far it stays from the middle of thighs and shins, in metres. For long skirts.
var solid_legs := 0.0

var _locks: Array[Lock] = []
var _head := -1
var _back := Vector3.BACK
var _was_at := Vector3.ZERO
var _was_facing := Quaternion.IDENTITY
var _speed := Vector3.ZERO
var _speed_soft := Vector3.ZERO
var _turn := Vector3.ZERO
var _turn_soft := Vector3.ZERO
var _bob := Vector3.ZERO
var _head_was := Vector3.ZERO
var _clock := 0.0
var _started := false
var _feet := PackedInt32Array()
var _legs := PackedInt32Array() ## Thigh and calf of each side, for cloth to rest on.


## One chain of bones.
class Lock:
	var bones := PackedInt32Array()
	var ways: Array[Vector3] = [] ## Where each bone points at rest, in its own space.
	var points: Array[Vector3] = [] ## Where each points now, in the skeleton's space.
	var speeds: Array[Vector3] = []
	var lengths := PackedFloat32Array()
	var is_tail := true
	var is_cloth := false
	var meets_legs := false
	var out := Vector3.BACK ## Away from the body, for cloth and for locks that go their own way.
	var root := -1 ## The bone it hangs from.
	var own := 1.0
	var phase := 0.0


func add_lock(skeleton: Skeleton3D, first: String) -> void:
	var lock := Lock.new()
	lock.is_tail = first.begins_with("hair_tail")
	lock.own = lerpf(0.9, 1.12, fmod(_locks.size() * 0.618, 1.0))
	lock.phase = _locks.size() * 2.4
	var count := 1
	while skeleton.find_bone(first.trim_suffix("1") + str(count)) >= 0:
		lock.bones.append(skeleton.find_bone(first.trim_suffix("1") + str(count)))
		count += 1
	for i in lock.bones.size():
		# The last bone carries on the way it was already going.
		var way := skeleton.get_bone_rest(lock.bones[i + 1]).origin.normalized() if i + 1 < lock.bones.size() else Vector3.UP
		lock.ways.append(way)
		lock.lengths.append(skeleton.get_bone_rest(lock.bones[i + 1]).origin.length() if i + 1 < lock.bones.size() else (lock.lengths[-1] if i > 0 else 0.1))
		lock.points.append(Vector3.ZERO)
		lock.speeds.append(Vector3.ZERO)
	_head = skeleton.get_bone_parent(lock.bones[0])
	lock.root = _head
	if lock.is_tail:
		var out := skeleton.get_bone_global_rest(lock.bones[mini(1, lock.bones.size() - 1)]).origin - skeleton.get_bone_global_rest(_head).origin
		_back = Vector3(out.x, 0.0, out.z).normalized()
		var at := skeleton.get_bone_global_rest(lock.bones[-1]).origin
		lock.out = Vector3(at.x, 0.0, at.z).normalized()
		lock.meets_legs = each_its_own and solid_legs > 0.0
		if lock.meets_legs:
			_find_legs(skeleton)
	_locks.append(lock)


## One strip of a jacket. Neighbours move nearly alike, so the hem stays one piece of cloth.
func add_cloth(skeleton: Skeleton3D, first: String) -> void:
	add_lock(skeleton, first)
	var lock := _locks[-1]
	var at := skeleton.get_bone_global_rest(lock.bones[-1]).origin
	lock.is_tail = true
	lock.is_cloth = true
	lock.out = Vector3(at.x, 0.0, at.z).normalized()
	lock.own = 1.0 + 0.05 * lock.out.x
	lock.phase = (_locks.size() - 1) * 0.6
	lock.meets_legs = solid_legs > 0.0
	_find_legs(skeleton)


func _find_legs(skeleton: Skeleton3D) -> void:
	if _legs.is_empty():
		for side: String in ["_l", "_r"]:
			_legs.append(skeleton.find_bone("thigh" + side))
			_legs.append(skeleton.find_bone("calf" + side))
			_feet.append(skeleton.find_bone("foot" + side))


func has_locks() -> bool:
	return not _locks.is_empty()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if delta <= 0.0 or _locks.is_empty():
		delta = 0.0
	_feel_movement(skeleton, delta)
	_clock += delta
	for lock in _locks:
		# Hair hangs, so it only partly follows a nodding or tilting head.
		var root := lock.root if each_its_own else _head
		var turned := skeleton.get_bone_global_pose(root).basis.get_rotation_quaternion()
		if lock.is_tail:
			turned = turned.slerp(skeleton.get_bone_global_rest(root).basis.get_rotation_quaternion(), hang)
		_swing(skeleton, lock, turned, delta)
	_started = true


## The character's speed and turning, made smooth: they move in small jumps, and a spring would feel each one.
func _feel_movement(skeleton: Skeleton3D, delta: float) -> void:
	var at := skeleton.global_position
	var facing := skeleton.global_basis.get_rotation_quaternion()
	var head_at := skeleton.get_bone_global_pose(_head).origin
	if _started and delta > 0.0:
		var moved := (at - _was_at) / delta
		if moved.length() > FASTEST * 6.0:
			moved = Vector3.ZERO
		var turned := facing * _was_facing.inverse()
		if turned.w < 0.0:
			turned = -turned
		var turning := turned.get_axis() * turned.get_angle() / delta if turned.get_angle() > 0.0001 else Vector3.ZERO
		var ease := 1.0 - exp(-delta / 0.09)
		_speed = _speed.lerp(moved, ease)
		_speed_soft = _speed_soft.lerp(_speed, ease)
		_turn = _turn.lerp(turning.limit_length(8.0), ease)
		_turn_soft = _turn_soft.lerp(_turn, ease)
		_bob = _bob.lerp((head_at - _head_was) / delta, 1.0 - exp(-delta / 0.05))
	_was_at = at
	_was_facing = facing
	_head_was = head_at


func _swing(skeleton: Skeleton3D, lock: Lock, root_turn: Quaternion, delta: float) -> void:
	var into := skeleton.global_basis.get_rotation_quaternion().inverse()
	var swing := TAU * pace * lock.own * (1.0 if lock.is_tail else 2.2)
	var parent_turn := root_turn
	var steps := maxi(1, ceili(delta / STEP))
	var step := delta / steps
	var out := lock.out
	if lock.meets_legs: # A kick turns the hips to the side, and what is in front turns with them.
		var hips := skeleton.get_bone_global_pose(lock.root).basis * skeleton.get_bone_global_rest(lock.root).basis.inverse()
		var ahead := hips * Vector3.BACK
		out = out.rotated(Vector3.UP, atan2(ahead.x, ahead.z))
	var back := out if lock.is_cloth or each_its_own else _back
	for i in lock.bones.size():
		var bone := lock.bones[i]
		var rest_turn := parent_turn * skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		var target := rest_turn * lock.ways[i]
		if not _started:
			lock.points[i] = target
		# The air a moving head goes through, with a little life in it.
		var place := skeleton.get_bone_global_pose(bone).origin
		var air := -(into * _speed_soft).limit_length(FASTEST) - (into * _turn_soft).cross(place - skeleton.get_bone_global_pose(_head).origin + back * 0.25) - _bob * 3.0
		var gust := sin(_clock * 2.3 + lock.phase - i * 0.7) * 0.6 + sin(_clock * 3.7 + lock.phase * 1.7 - i * 0.9) * 0.4
		air += (back if lock.is_cloth else back.cross(Vector3.UP)) * gust * (0.2 + minf(_speed_soft.length(), 5.0) * 0.24)
		var push := air * stream * (1.0 if lock.is_tail else 0.35) * swing * swing
		var off_legs := _off_legs(skeleton, place, lock.points[i]) * swing * swing if lock.is_cloth else Vector3.ZERO
		var point := lock.points[i]
		var speed := lock.speeds[i]
		for n in steps:
			var pull := (target - point) * swing * swing - speed * 2.0 * calm * swing + push + off_legs
			# Softly kept from swinging forward into the back.
			var inside := (target - point).dot(back) - 0.06
			if lock.is_tail and inside > 0.0:
				pull += back * inside * swing * swing * 4.0
			speed += pull * step
			speed -= point * speed.dot(point)
			point = (point + speed * step).normalized()
		if lock.meets_legs:
			var clear := _clear_of_legs(skeleton, place, point, lock.lengths[i], out)
			if not clear.is_equal_approx(point):
				var away := (clear - point).normalized()
				speed -= away * minf(speed.dot(away), 0.0) # It rests on the leg instead of pressing into it.
				speed -= clear * speed.dot(clear)
				point = clear
		lock.points[i] = point
		lock.speeds[i] = speed
		var turn := Quaternion(target, point) * rest_turn if target.dot(point) > -0.99 else rest_turn
		var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(bone, parent.inverse() * turn)
		# Cloth pushed out by a leg hangs down again below it, instead of standing out like a plate.
		parent_turn = rest_turn.slerp(turn, HANGS) if lock.meets_legs else turn


## A soft push away from a thigh that comes up under the cloth. Soft, so the cloth is lifted and never knocked.
func _off_legs(skeleton: Skeleton3D, place: Vector3, point: Vector3) -> Vector3:
	var push := Vector3.ZERO
	for side: int in [0, 2]:
		var hip := skeleton.get_bone_global_pose(_legs[side]).origin
		var knee := skeleton.get_bone_global_pose(_legs[side + 1]).origin
		for reach: float in [0.08, 0.16]:
			var spot := place + point * reach
			var away := spot - Geometry3D.get_closest_point_to_segment(spot, hip, knee)
			push += away.normalized() * maxf(0.0, LEG - away.length()) * 14.0
	return push


## Turns a piece of cloth until it lies outside both legs. Cloth in front goes over a raised thigh, cloth behind stays behind.
func _clear_of_legs(skeleton: Skeleton3D, place: Vector3, point: Vector3, length: float, out: Vector3) -> Vector3:
	# Several rounds, because each only turns the cloth part of the way, and may lead into the other leg. Mostly one is enough.
	var before := Vector3.ZERO
	for turn in ROUNDS * 2:
		var side := turn % 2
		if side == 0:
			if point.distance_squared_to(before) < 0.0001:
				break
			before = point
		var hip := skeleton.get_bone_global_pose(_legs[side * 2]).origin
		var knee := skeleton.get_bone_global_pose(_legs[side * 2 + 1]).origin
		var foot := skeleton.get_bone_global_pose(_feet[side]).origin
		var over_thigh := Vector3.ZERO
		for part in 2:
			var top := hip if part == 0 else knee
			var end := knee if part == 0 else foot
			var along := (end - top).normalized()
			# The side of the leg this strip lies on turns with the leg: what is in front of a hanging thigh is on top of a raised one.
			var way := Quaternion(Vector3.DOWN, along) * out if along.y < 0.999 else -out
			if part == 0:
				over_thigh = way
			elif way.dot(over_thigh) < 0.0:
				continue # The shin is folded back under the thigh. Cloth over the knee stays above, instead of being pushed under it.
			for reach: float in [0.35, 0.7, 1.0]:
				var spot := place + point * length * reach
				var from := spot - Geometry3D.get_closest_point_to_segment(spot, top, end)
				var beside := (from - way * from.dot(way)).length() / (solid_legs * WIDER)
				if beside < 1.0:
					var short := solid_legs * sqrt(1.0 - pow(beside, 4.0)) - from.dot(way)
					if short > 0.0:
						point = (spot + way * short * (1.0 - smoothstep(0.8, 1.0, beside)) - place).normalized()
	return point
