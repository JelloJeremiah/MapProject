class_name GunPose
extends RiderPose
## Holds a [Gun] in the right hand on top of any animation: low at the side, or raised with an outstretched arm and pointed exactly at
## [member aim_point]. The legs keep doing what they were doing. All places are measured in front of the character, who faces -Z.

## Seconds to raise or lower it, and to bring the arm to it.
const RAISE: float = 0.22
const REACH_OUT: float = 0.15
## How far the chest turns to the left, which brings the right shoulder forward behind the gun.
const BLADE: float = 0.6
## How far the chest can turn in all.
const MOST_TWIST: float = 1.3
## How far the upper body can turn away from the legs.
const MOST_TURN: float = 1.75
## Where the gun is raised, from between the shoulders.
const RAISED := Vector3(0.15, 0.04, -0.58)
## Lowered, the arm hangs loosely and swings along with every step, as in the animation, but calmer: the gun is heavy.
## Which way the upper arm and forearm hang when carrying it, standing or walking, and at a run.
const HANG_UPPER := Vector3(0.20, -1.0, 0.10)
const HANG_LOWER := Vector3(0.08, -1.0, -0.22)
const RUN_UPPER := Vector3(0.22, -1.0, 0.32)
const RUN_LOWER := Vector3(0.08, -0.75, -1.0)
## How much of the animation's own swing the arm keeps, at a walk and at a run.
const WALK_SWING: float = 0.45
const RUN_SWING: float = 0.55
## The same in the middle of a jump, where the arm flies out for balance.
const AIR_SWING: float = 0.85
## How far the relaxed wrist lets the barrel sink toward the line of the forearm, in radians. The gun is fixed in the hand and never swings by itself.
const DROOP: float = 0.35
## The summoning reach is a recording of a real person (summon_move of the character). Seconds into it where the arm is stretched furthest,
## and where it has relaxed and waits for the gun.
const STRETCHED: float = 0.68
const RELAXED: float = 0.94
## How much faster than the recording he draws, and lowers his arm again.
const DRAW: float = 2.5
const LOWER: float = 1.1
## How much of the recording's turning of back and head he does along with it.
const JOIN_IN: float = 0.6
## A shot throws the gun up (radians) and back (metres), and takes shoulder and chest along. The arm then brings it down again.
const KICK_UP: float = 0.50
const KICK_BACK: float = 0.10
const KICK_BODY: float = 0.16
## How stiffly the arm pulls it down again, and how much it is damped.
const ARM_STIFF: float = 150.0
const ARM_DAMP: float = 17.0
## Where the barrel points in the outstretched hand, above level.
const SHOWN_UP: float = 0.14

var gun: Gun
var shown: bool = false
var wants_aim: bool = false
var aim_point: Vector3 = Vector3.ZERO ## In the world.

var _out: float = 0.0
var _aim: float = 0.0
var _show: float = 0.0
var _move: Animation
var _time: float = -1.0 # Into the summoning reach, or below 0 when he is not doing it.
var _clock: float = 0.0
var _shown_at: float = 0.0
var _spot: BoneAttachment3D
var _running: float = 0.0 # 0 at a walk or slower, 1 at a run.
var _flying: float = 0.0 # 1 in the middle of a jump.
var _elbow := Vector3(0.2, -0.5, 1.0)
var _thrown: float = 0.0 # How far a shot has thrown the gun up: 1 is all the way.
var _throw_speed: float = 0.0
var _throw_aside: float = 0.0


## Call once the pose is inside a skeleton.
func set_up(model: Node3D, summon_move: Animation) -> void:
	frame = model
	_move = summon_move
	_spot = BoneAttachment3D.new()
	_spot.name = "Gun"
	get_skeleton().add_child(_spot)
	_spot.bone_name = "hand_r"


func take(scene: PackedScene) -> void:
	if is_instance_valid(gun):
		gun.leave()
	gun = scene.instantiate() as Gun
	_spot.add_child(gun)
	shown = true
	if _move != null and not wants_aim:
		_time = 0.0


## The gun falls apart into dust.
func drop() -> void:
	shown = false
	_time = -1.0
	if is_instance_valid(gun):
		gun.leave()


## 0 is lowered, 1 is fully raised.
func raised() -> float:
	return _aim


## A shot goes off.
func kick(strength: float) -> void:
	_throw_speed += strength * 24.0
	_throw_aside = randf_range(-0.35, 0.6)


func live(delta: float, running: float = 0.0, in_air: bool = false) -> void:
	_running = running
	_flying = move_toward(_flying, 1.0 if in_air else 0.0, delta / 0.2)
	_throw_speed += (-ARM_STIFF * _thrown - ARM_DAMP * _throw_speed) * delta
	_thrown += _throw_speed * delta
	var there := is_instance_valid(gun)
	_out = move_toward(_out, 1.0 if shown or there and gun.built > 0.13 else 0.0, delta / REACH_OUT)
	_reach_out(delta, there)
	_aim = move_toward(_aim, 1.0 if shown and wants_aim else 0.0, delta / RAISE)


## Moves through the recorded reach: out at its own pace, waiting with a loose arm while the gun comes together, then down again.
func _reach_out(delta: float, there: bool) -> void:
	_clock += delta
	if wants_aim or not there:
		_time = -1.0
	if _time >= 0.0:
		if _time < STRETCHED:
			_time += delta * DRAW
		elif gun.built < 0.985:
			_time = lerpf(_time, RELAXED + 0.02 * sin(_clock * 1.6), 1.0 - exp(-2.6 * delta))
		else:
			_time += delta * LOWER
		if _time > _move.length:
			_time = -1.0
	var showing := _time >= 0.0 and _time < _move.length - 0.42
	_show = move_toward(_show, 1.0 if showing else 0.0, delta / (0.14 if showing else 0.35))
	if _time >= 0.0:
		_shown_at = _time


func _process_modification_with_delta(_delta: float) -> void:
	_bones = get_skeleton()
	if _bones == null or not is_instance_valid(gun) or _out <= 0.0 or not is_instance_valid(frame):
		return
	_place = _bones.global_transform.affine_inverse() * frame.global_transform
	var up := smoothstep(0.0, 1.0, _aim)
	var chest := _at(_bones.find_bone("spine_03"))
	var middle := Vector3(chest.x * 0.5, chest.y + 0.10, chest.z)
	var goal := frame.global_transform.affine_inverse() * aim_point - middle
	var yaw := clampf(atan2(-goal.x, -goal.z), -MOST_TURN, MOST_TURN)
	var pitch := clampf(atan2(goal.y, Vector2(goal.x, goal.z).length()), -1.2, 1.1)
	if up > 0.0:
		_twist(yaw - _thrown * KICK_BODY * 1.4, pitch + _thrown * KICK_BODY, up)
	var low := _carried()
	var place := low
	var showing := smoothstep(0.0, 1.0, _show)
	showing *= 1.0 - up
	if showing > 0.0:
		_join_in(showing)
	if up > 0.0:
		var ahead := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		var high := Transform3D(ahead, middle + ahead * RAISED)
		if goal.length() > 1.2 and absf(atan2(-goal.x, -goal.z)) < MOST_TURN:
			high.basis = Basis.looking_at(goal + middle - high.origin, Vector3.UP)
		if _thrown != 0.0:
			high.origin += high.basis * Vector3(0.0, _thrown * KICK_BACK * 0.75, _thrown * KICK_BACK)
			high.basis = high.basis * Basis(Vector3.UP, _thrown * KICK_UP * 0.3 * _throw_aside) * Basis(Vector3.RIGHT, _thrown * KICK_UP) * Basis(Vector3.BACK, _thrown * 0.12 * _throw_aside)
		place = place.interpolate_with(high, up)
	_hold(place, _out, _elbow.lerp(Vector3(0.55, -0.85, 0.25), up))
	if showing > 0.0:
		_offer(showing)


## Where the gun is while lowered: in the hand of an arm that swings with the steps, with the barrel fixed in line with the forearm.
func _carried() -> Transform3D:
	var shoulder := _bones.find_bone("upperarm_r")
	var middle := _bones.find_bone("lowerarm_r")
	var hand := _bones.find_bone("hand_r")
	var start := _at(shoulder)
	var bend := _at(middle)
	var swing := lerpf(lerpf(WALK_SWING, RUN_SWING, _running), AIR_SWING, smoothstep(0.0, 1.0, _flying))
	var upper := HANG_UPPER.lerp(RUN_UPPER, _running).normalized().slerp((bend - start).normalized(), swing)
	var lower := HANG_LOWER.lerp(RUN_LOWER, _running).normalized().slerp((_at(hand) - bend).normalized(), swing)
	_elbow = upper - lower # The elbow lies exactly where these two put it.
	# As if the whole arm turned from hanging straight down, so the wrist never bends or wrings.
	var turn := Basis(Quaternion(Vector3.DOWN, lower))
	var basis := turn * Basis(Vector3.RIGHT, -PI / 2.0 + deg_to_rad(gun.hand_tilt) - DROOP)
	var wrist := start + upper * _length(shoulder, middle) + lower * _length(middle, hand)
	return Transform3D(basis, wrist - basis * gun.wrist)


## Turns the upper body toward the target, more with every bone, and lets the head look along the gun.
func _twist(yaw: float, pitch: float, share: float) -> void:
	var chest := clampf(yaw + BLADE, -MOST_TWIST, MOST_TWIST)
	var ways: Array = [["spine_01", chest * 0.35, pitch * 0.1], ["spine_02", chest * 0.7, pitch * 0.2],
			["spine_03", chest, pitch * 0.3], ["neck_01", lerpf(yaw, chest, 0.4), pitch * 0.55], ["Head", yaw, pitch * 0.85]]
	var was: Array[Basis] = []
	for way: Array in ways:
		was.append(_bones.get_bone_global_pose(_bones.find_bone(way[0])).basis)
	var turned := _place.basis.orthonormalized()
	for index in ways.size():
		var turn := Basis(Vector3.UP, float(ways[index][1]) * share) * Basis(Vector3.RIGHT, float(ways[index][2]) * share)
		_turn(_bones.find_bone(ways[index][0]), turned * turn * turned.inverse() * was[index])


## His back and head turn along with the reaching arm, on top of what they were doing.
func _join_in(share: float) -> void:
	var added: PackedStringArray = _move.get_meta(&"added")
	for track in _move.get_track_count():
		var bone := String(_move.track_get_path(track).get_concatenated_subnames())
		if bone in added:
			var index := _bones.find_bone(bone)
			var turn := Quaternion.IDENTITY.slerp(_move.rotation_track_interpolate(track, _shown_at), share * JOIN_IN)
			_bones.set_bone_pose_rotation(index, _bones.get_bone_pose_rotation(index) * turn)


## Holds the gun out with the recorded arm: upright, and straight ahead of the forearm, so the wrist never twists.
func _offer(share: float) -> void:
	var hand := _bones.find_bone("hand_r")
	var was := _bones.get_bone_global_pose(hand).basis.get_rotation_quaternion()
	for track in _move.get_track_count():
		var bone := String(_move.track_get_path(track).get_concatenated_subnames())
		if bone in ["clavicle_r", "upperarm_r", "lowerarm_r"]:
			var index := _bones.find_bone(bone)
			_bones.set_bone_pose_rotation(index, _bones.get_bone_pose_rotation(index).slerp(_move.rotation_track_interpolate(track, _shown_at), share))
	var ahead := _at(hand) - _at(_bones.find_bone("lowerarm_r"))
	var level := Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)) * Basis(Vector3.RIGHT, SHOWN_UP + 0.5 * atan2(ahead.y, Vector2(ahead.x, ahead.z).length()))
	var tilt := deg_to_rad(gun.hand_tilt)
	var wanted := _facing(hand, _swing(Vector3.RIGHT, Vector3.DOWN, level * Vector3(0.0, -sin(tilt), -cos(tilt)), level * Vector3.LEFT))
	_turn(hand, Basis(was.slerp(wanted.get_rotation_quaternion(), share)))


## The right hand closes around the grip. Fingers lie on the trigger and around the front. The hand is open until there is a grip to hold.
func _hold(place: Transform3D, share: float, elbow: Vector3) -> void:
	var tilt := deg_to_rad(gun.hand_tilt)
	var fingers := place.basis * Vector3(0.0, -sin(tilt), -cos(tilt))
	var palm := place.basis * Vector3.LEFT
	_arm(place * gun.wrist, fingers, palm, elbow, [[0.55, 0.75, 0.5], [0.85, 1.25, 0.8], [0.9, 1.3, 0.8], [0.95, 1.3, 0.8]], lerpf(0.22, 1.0, smoothstep(0.09, 0.135, gun.built)), share)
	var hand := _bones.find_bone("hand_r")
	var held := Transform3D(_facing(hand, _swing(Vector3.RIGHT, Vector3.DOWN, fingers, palm)), _place * (place * gun.wrist))
	gun.transform = (held.affine_inverse() * (_place * place)).orthonormalized()


func _arm(wrist: Vector3, fingers: Vector3, palm: Vector3, elbow: Vector3, curls: Array, closed: float, share: float) -> void:
	var hand := _bones.find_bone("hand_r")
	var upper := _bones.find_bone("upperarm_r")
	var lower := _bones.find_bone("lowerarm_r")
	var moved: Array[int] = [upper, lower, hand]
	var names: Array[String] = ["index", "middle", "ring", "pinky"]
	for finger in names:
		for joint in 3:
			moved.append(_bones.find_bone("%s_%02d_r" % [finger, joint + 1]))
	var was: Array[Quaternion] = []
	for bone in moved:
		was.append(_bones.get_bone_pose_rotation(bone))
	_limb(upper, lower, hand, wrist, elbow, Vector3(0.0, 0.0, -1.0))
	_turn(hand, _facing(hand, _swing(Vector3.RIGHT, Vector3.DOWN, fingers, palm)))
	var across := fingers.cross(palm).normalized()
	for finger in 4:
		var curl := 0.0
		for joint in 3:
			curl += float(curls[finger][joint]) * closed
			var bone := moved[3 + finger * 3 + joint]
			_turn(bone, _facing(bone, Basis(across, curl) * _swing(Vector3.RIGHT, Vector3.DOWN, fingers, palm)))
	if share < 1.0:
		for index in moved.size():
			_bones.set_bone_pose_rotation(moved[index], was[index].slerp(_bones.get_bone_pose_rotation(moved[index]), share))
