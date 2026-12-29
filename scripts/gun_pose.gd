class_name GunPose
extends RiderPose
## Holds a [Gun] in the right hand on top of any animation: low at the side, or raised in both hands and pointed exactly at
## [member aim_point]. The legs keep doing what they were doing. All places are measured in front of the character, who faces -Z.

## Seconds to raise or lower it, and to bring the arm to it.
const RAISE: float = 0.22
const REACH_OUT: float = 0.12
## How far the chest turns to the right behind the gun, so the left hand reaches it.
const BLADE: float = -0.5
## How far the upper body can turn away from the legs.
const MOST_TURN: float = 1.75
## Where the gun is raised, from between the shoulders.
const RAISED := Vector3(0.15, 0.03, -0.33)
## Where it is carried, and how it points there: down, and a little outward.
const CARRIED := Vector3(0.25, 0.92, -0.08)
const CARRIED_DOWN: float = 0.95
const CARRIED_OUT: float = 0.14

var gun: Gun
var shown: bool = false
var wants_aim: bool = false
var aim_point: Vector3 = Vector3.ZERO ## In the world.

var _out: float = 0.0
var _aim: float = 0.0
var _spot: BoneAttachment3D


## Call once the pose is inside a skeleton.
func set_up(model: Node3D) -> void:
	frame = model
	_spot = BoneAttachment3D.new()
	_spot.name = "Gun"
	get_skeleton().add_child(_spot)
	_spot.bone_name = "hand_r"


func take(scene: PackedScene) -> void:
	if gun != null:
		_spot.remove_child(gun)
		gun.queue_free()
	gun = scene.instantiate() as Gun
	_spot.add_child(gun)
	show_gun(true)


func show_gun(out: bool) -> void:
	shown = out
	_spot.visible = out


## 0 is lowered, 1 is fully raised.
func raised() -> float:
	return _aim


func live(delta: float) -> void:
	_out = move_toward(_out, 1.0 if shown else 0.0, delta / REACH_OUT)
	_aim = move_toward(_aim, 1.0 if shown and wants_aim else 0.0, delta / RAISE)


func _process_modification_with_delta(_delta: float) -> void:
	_bones = get_skeleton()
	if _bones == null or gun == null or _out <= 0.0 or not is_instance_valid(frame):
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
	if up > 0.0:
		var ahead := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		var high := Transform3D(ahead, middle + ahead * RAISED)
		if goal.length() > 1.2 and absf(atan2(-goal.x, -goal.z)) < MOST_TURN:
			high.basis = Basis.looking_at(goal + middle - high.origin, Vector3.UP)
		place = low.interpolate_with(high, up)
	_hold(place, _out)
	if up > 0.0:
		_carry(place, up)


## Turns the upper body toward the target, more with every bone, and lets the head look along the gun.
func _twist(yaw: float, pitch: float, share: float) -> void:
	var ways: Array = [["spine_01", (yaw + BLADE) * 0.35, pitch * 0.1], ["spine_02", (yaw + BLADE) * 0.7, pitch * 0.2],
			["spine_03", yaw + BLADE, pitch * 0.3], ["neck_01", yaw + BLADE * 0.4, pitch * 0.55], ["Head", yaw, pitch * 0.85]]
	var was: Array[Basis] = []
	for way: Array in ways:
		was.append(_bones.get_bone_global_pose(_bones.find_bone(way[0])).basis)
	var turned := _place.basis.orthonormalized()
	for index in ways.size():
		var turn := Basis(Vector3.UP, float(ways[index][1]) * share) * Basis(Vector3.RIGHT, float(ways[index][2]) * share)
		_turn(_bones.find_bone(ways[index][0]), turned * turn * turned.inverse() * was[index])


## The right hand closes around the grip. Fingers lie on the trigger and around the front.
func _hold(place: Transform3D, share: float) -> void:
	var tilt := deg_to_rad(gun.hand_tilt)
	var fingers := place.basis * Vector3(0.0, -sin(tilt), -cos(tilt))
	var palm := place.basis * Vector3.LEFT
	_arm(1, place * gun.wrist, fingers, palm, Vector3(0.55, -0.85, 0.25), [[0.55, 0.75, 0.5], [0.85, 1.25, 0.8], [0.9, 1.3, 0.8], [0.95, 1.3, 0.8]], share)
	var hand := _bones.find_bone("hand_r")
	var held := Transform3D(_facing(hand, _swing(Vector3.RIGHT, Vector3.DOWN, fingers, palm)), _place * (place * gun.wrist))
	gun.transform = (held.affine_inverse() * (_place * place)).orthonormalized()


## The left hand carries the barrel from below.
func _carry(place: Transform3D, share: float) -> void:
	var fingers := (place.basis * Vector3(0.80, 0.22, -0.56)).normalized()
	var palm := place.basis * Vector3.UP
	_arm(0, place * gun.support - fingers * 0.075 - palm * 0.03, fingers, palm, Vector3(-0.45, -0.9, 0.0), [[0.35, 0.7, 0.4], [0.4, 0.75, 0.4], [0.4, 0.75, 0.4], [0.4, 0.7, 0.4]], share)


func _arm(side: int, wrist: Vector3, fingers: Vector3, palm: Vector3, elbow: Vector3, curls: Array, share: float) -> void:
	var hand := _bones.find_bone("hand_" + SIDES[side])
	var upper := _bones.find_bone("upperarm_" + SIDES[side])
	var lower := _bones.find_bone("lowerarm_" + SIDES[side])
	var rest := Vector3.LEFT if side == 0 else Vector3.RIGHT
	var moved: Array[int] = [upper, lower, hand]
	var names: Array[String] = ["index", "middle", "ring", "pinky"]
	for finger in names:
		for joint in 3:
			moved.append(_bones.find_bone("%s_%02d_%s" % [finger, joint + 1, SIDES[side]]))
	var was: Array[Quaternion] = []
	for bone in moved:
		was.append(_bones.get_bone_pose_rotation(bone))
	_limb(upper, lower, hand, wrist, elbow, Vector3(0.0, 0.0, -1.0))
	_turn(hand, _facing(hand, _swing(rest, Vector3.DOWN, fingers, palm)))
	var across := fingers.cross(palm).normalized()
	for finger in 4:
		var curl := 0.0
		for joint in 3:
			curl += float(curls[finger][joint])
			var bone := moved[3 + finger * 3 + joint]
			_turn(bone, _facing(bone, Basis(across, curl) * _swing(rest, Vector3.DOWN, fingers, palm)))
	if share < 1.0:
		for index in moved.size():
			_bones.set_bone_pose_rotation(moved[index], was[index].slerp(_bones.get_bone_pose_rotation(moved[index]), share))
