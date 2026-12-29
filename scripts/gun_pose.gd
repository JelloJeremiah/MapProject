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
## Where it is carried, and how it points there: down, and a little outward.
const CARRIED := Vector3(0.25, 0.92, -0.08)
const CARRIED_DOWN: float = 0.95
const CARRIED_OUT: float = 0.14
## The summoning reach is a recording of a real person (summon_move of the character). Seconds into it where the arm is stretched furthest,
## and where it has relaxed and waits for the gun.
const STRETCHED: float = 0.68
const RELAXED: float = 0.94
## How much faster than the recording he draws, and lowers his arm again.
const DRAW: float = 2.5
const LOWER: float = 1.1
## How much of the recording's turning of back and head he does along with it.
const JOIN_IN: float = 0.6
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


func live(delta: float) -> void:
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
	var swinging := _at(_bones.find_bone("hand_r"))
	var chest := _at(_bones.find_bone("spine_03"))
	var middle := Vector3(chest.x * 0.5, chest.y + 0.10, chest.z)
	var goal := frame.global_transform.affine_inverse() * aim_point - middle
	var yaw := clampf(atan2(-goal.x, -goal.z), -MOST_TURN, MOST_TURN)
	var pitch := clampf(atan2(goal.y, Vector2(goal.x, goal.z).length()), -1.2, 1.1)
	if up > 0.0:
		_twist(yaw, pitch, up)
	# Bobbing along with the arm it hangs from.
	var bob := ((swinging - Vector3(0.27, 0.85, 0.0)) * 0.3).limit_length(0.09)
	var low := Transform3D(Basis(Vector3.UP, -CARRIED_OUT) * Basis(Vector3.RIGHT, -CARRIED_DOWN), CARRIED + bob)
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
		place = place.interpolate_with(high, up)
	_hold(place, _out)
	if showing > 0.0:
		_offer(showing)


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
func _hold(place: Transform3D, share: float) -> void:
	var tilt := deg_to_rad(gun.hand_tilt)
	var fingers := place.basis * Vector3(0.0, -sin(tilt), -cos(tilt))
	var palm := place.basis * Vector3.LEFT
	_arm(place * gun.wrist, fingers, palm, Vector3(0.55, -0.85, 0.25), [[0.55, 0.75, 0.5], [0.85, 1.25, 0.8], [0.9, 1.3, 0.8], [0.95, 1.3, 0.8]], lerpf(0.22, 1.0, smoothstep(0.09, 0.135, gun.built)), share)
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
