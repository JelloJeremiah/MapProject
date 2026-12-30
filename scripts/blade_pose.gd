class_name BladePose
extends RiderPose
## Carries a drawn sword in both hands on top of any animation: a middle guard when standing, the point low at a walk,
## and trailing out behind her right hip at a run. The right hand sits by the guard, the left near the end of the grip.
## Everything hangs from the shoulders and turns with the chest, so it also holds in the middle of a flip.
## All directions are seen from the character, who faces -Z.

## Where the right hand holds the grip, from the middle between the shoulders, in metres.
const GRIP_STAND := Vector3(0.03, -0.30, -0.27)
const GRIP_WALK := Vector3(0.06, -0.33, -0.23)
const GRIP_RUN := Vector3(0.20, -0.30, -0.08)
const GRIP_AIR := Vector3(0.14, -0.27, -0.20)
## Where the blade points.
const BLADE_STAND := Vector3(-0.10, 0.42, -0.90)
const BLADE_WALK := Vector3(0.12, -0.34, -0.93)
const BLADE_RUN := Vector3(0.50, -0.66, 0.74)
const BLADE_AIR := Vector3(0.80, 0.22, 0.55)
## How far behind the right hand the left one holds, along the grip.
const APART: float = 0.165
## How much of the chest's turning the arms follow on the ground. In the air it is all of it.
const FOLLOWS_CHEST: float = 0.7
## Which way the elbows point, for the right arm. The left is its mirror image.
const ELBOW := Vector3(0.62, -0.75, 0.30)
## How quickly the sword follows. Lower is heavier.
const FOLLOW: float = 7.0
## How far the blade leans from straight across the fingers toward them. It is built that way (form.py, sword).
const LEAN: float = 0.22
## The middle of the grip, from the wrist: along the fingers and out of the palm.
const IN_HAND := Vector2(0.057, 0.030)
const CURLS: Array[float] = [0.95, 1.25, 0.75]
## Where each part of the thumb points: along the fingers, out of the palm, and toward the blade.
const THUMB: Array[Vector3] = [Vector3(0.72, 0.62, 0.30), Vector3(0.90, 0.34, 0.10), Vector3(0.80, -0.60, 0.05)]

## 1 holds the sword, 0 leaves the arms to the animation.
var firm: float = 1.0
var _flying: float = 0.0
var _blade := BLADE_STAND.normalized()
var _grip := GRIP_STAND


func live(delta: float, walking: float, running: float, in_air: bool) -> void:
	_flying = move_toward(_flying, 1.0 if in_air else 0.0, delta / 0.22)
	var up := smoothstep(0.0, 1.0, _flying)
	var share := 1.0 - exp(-FOLLOW * delta)
	# From low in front to behind the hip, the point swings around the right side.
	var goal := BLADE_STAND.lerp(BLADE_WALK, walking).normalized().slerp(BLADE_RUN.normalized(), running).slerp(BLADE_AIR.normalized(), up)
	_blade = _blade.slerp(goal, share).normalized()
	_grip = _grip.lerp(GRIP_STAND.lerp(GRIP_WALK, walking).lerp(GRIP_RUN, running).lerp(GRIP_AIR, up), share)


func _process_modification_with_delta(_delta: float) -> void:
	_bones = get_skeleton()
	if _bones == null or firm <= 0.0 or not is_instance_valid(frame):
		return
	_place = _bones.global_transform.affine_inverse() * frame.global_transform
	var chest := _bones.find_bone("spine_03")
	var turned := _place.basis.orthonormalized().inverse() * _bones.get_bone_global_pose(chest).basis.orthonormalized() \
			* _bones.get_bone_global_rest(chest).basis.orthonormalized().inverse() * ABOUT.inverse()
	var turn := Basis(Quaternion.IDENTITY.slerp(turned.get_rotation_quaternion(), lerpf(FOLLOWS_CHEST, 1.0, smoothstep(0.0, 1.0, _flying))))
	var middle := (_at(_bones.find_bone("upperarm_l")) + _at(_bones.find_bone("upperarm_r"))) * 0.5
	var blade := (turn * _blade).normalized()
	var grip := middle + turn * _grip
	_hold(1, grip, blade, turn)
	_hold(0, grip - blade * APART, blade, turn)


## One arm reaches for a point on the grip, and its hand closes around it.
func _hold(side: int, grip: Vector3, blade: Vector3, turn: Basis) -> void:
	var out := -1.0 if side == 0 else 1.0
	var end: String = SIDES[side]
	var shoulder := _bones.find_bone("upperarm_" + end)
	var middle := _bones.find_bone("lowerarm_" + end)
	var hand := _bones.find_bone("hand_" + end)
	var start := _at(shoulder)
	var elbow := turn * Vector3(ELBOW.x * out, ELBOW.y, ELBOW.z)
	var wrist := grip
	var fingers := Vector3.ZERO
	var ahead := Vector3.ZERO
	var palm := Vector3.ZERO
	# The fingers lie as near the forearm's line as the grip allows, and the forearm ends where the hand begins: a few rounds settle it.
	for step in 4:
		var bend := _joint(start, wrist, _length(shoulder, middle), _length(middle, hand), elbow)
		var lower := (wrist - bend).normalized() if step > 0 else (grip - start).normalized()
		fingers = (lower - blade * lower.dot(blade)).normalized()
		ahead = (blade - fingers * LEAN).normalized()
		fingers = (fingers - ahead * fingers.dot(ahead)).normalized()
		palm = ahead.cross(fingers) * out
		wrist = grip - fingers * IN_HAND.x - palm * IN_HAND.y
	_limb(shoulder, middle, hand, wrist, elbow, Vector3(0.0, 0.0, -1.0))
	var rest := Vector3(out, 0.0, 0.0)
	var bent := _swing(rest, Vector3.DOWN, fingers, palm)
	_turn(hand, _facing(hand, bent))
	for finger: String in ["index", "middle", "ring", "pinky"]:
		var curl := 0.0
		for joint in 3:
			curl += CURLS[joint]
			var bone := _bones.find_bone("%s_%02d_%s" % [finger, joint + 1, end])
			_turn(bone, _facing(bone, Basis(ahead, curl * out) * bent))
	# The thumb comes round from the other side and lies across the grip, over the fingers.
	for joint in 3:
		var bone := _bones.find_bone("thumb_%02d_%s" % [joint + 1, end])
		var first := mini(joint, 1) + 1
		var was := bent * _rest_way(_bones.find_bone("thumb_%02d_%s" % [first, end]), _bones.find_bone("thumb_%02d_%s" % [first + 1, end]))
		var aim := THUMB[joint]
		var way := (fingers * aim.x + palm * aim.y + ahead * aim.z).normalized()
		_turn(bone, _facing(bone, Basis(Quaternion(was, way)) * bent))
