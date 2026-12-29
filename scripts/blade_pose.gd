class_name BladePose
extends RiderPose
## Carries a drawn sword in the right hand on top of any animation: low and ready beside the leg, trailing out behind at a run.
## The arm keeps some of the animation's own swing. All directions are seen from the character, who faces -Z.

## Which way the upper arm and forearm hang, standing or walking, and at a run.
const HANG_UPPER := Vector3(0.34, -1.0, 0.10)
const HANG_LOWER := Vector3(0.26, -1.0, -0.30)
const RUN_UPPER := Vector3(0.55, -0.85, 0.50)
const RUN_LOWER := Vector3(0.70, -0.80, 0.25)
## How much of the animation's swing the arm keeps, at a walk, at a run and in the air.
const WALK_SWING: float = 0.30
const RUN_SWING: float = 0.18
const AIR_SWING: float = 0.35
## Where the blade points. It lags a little behind the arm, because it is heavy.
const BLADE_STAND := Vector3(0.30, -0.52, -0.80)
const BLADE_WALK := Vector3(0.42, -0.50, -0.62)
const BLADE_RUN := Vector3(0.74, -0.16, 0.66)
const BLADE_AIR := Vector3(0.92, 0.10, 0.40)
## How quickly it follows. Lower is heavier.
const FOLLOW: float = 7.0
## How far the blade leans from straight across the fingers toward them. It is built that way (form.py, sword).
const LEAN: float = 0.22
const CURLS: Array[float] = [0.95, 1.25, 0.75]
## Where each part of the thumb points: along the fingers, out of the palm, and toward the blade.
const THUMB: Array[Vector3] = [Vector3(0.72, 0.62, 0.30), Vector3(0.90, 0.34, 0.10), Vector3(0.80, -0.60, 0.05)]

## 1 holds the sword, 0 leaves the arm to the animation.
var firm: float = 1.0
var _walking: float = 0.0
var _running: float = 0.0
var _flying: float = 0.0
var _blade := BLADE_STAND.normalized()


func live(delta: float, walking: float, running: float, in_air: bool) -> void:
	_walking = walking
	_running = running
	_flying = move_toward(_flying, 1.0 if in_air else 0.0, delta / 0.22)
	var goal := BLADE_STAND.lerp(BLADE_WALK, walking).normalized().slerp(BLADE_RUN.normalized(), running).slerp(BLADE_AIR.normalized(), smoothstep(0.0, 1.0, _flying) * 0.8)
	_blade = _blade.slerp(goal, 1.0 - exp(-FOLLOW * delta)).normalized()


func _process_modification_with_delta(_delta: float) -> void:
	_bones = get_skeleton()
	if _bones == null or firm <= 0.0 or not is_instance_valid(frame):
		return
	_place = _bones.global_transform.affine_inverse() * frame.global_transform
	var shoulder := _bones.find_bone("upperarm_r")
	var middle := _bones.find_bone("lowerarm_r")
	var hand := _bones.find_bone("hand_r")
	var start := _at(shoulder)
	var bend := _at(middle)
	var swing := lerpf(lerpf(WALK_SWING, RUN_SWING, _running), AIR_SWING, smoothstep(0.0, 1.0, _flying))
	var upper := HANG_UPPER.normalized().slerp(RUN_UPPER.normalized(), _running).slerp((bend - start).normalized(), swing)
	var lower := HANG_LOWER.normalized().slerp(RUN_LOWER.normalized(), _running).slerp((_at(hand) - bend).normalized(), swing)
	var wrist := start + upper * _length(shoulder, middle) + lower * _length(middle, hand)
	_limb(shoulder, middle, hand, wrist, upper - lower + Vector3(0.05, 0.0, 0.12), Vector3(0.0, 0.0, -1.0))
	# The hand turns so the blade points where it should, with the fingers as near the forearm's line as they can be.
	var fingers := (lower - _blade * lower.dot(_blade)).normalized()
	var ahead := (_blade - fingers * LEAN).normalized()
	fingers = (fingers - ahead * fingers.dot(ahead)).normalized()
	var palm := ahead.cross(fingers)
	_turn(hand, _facing(hand, _swing(Vector3.RIGHT, Vector3.DOWN, fingers, palm)))
	for finger: String in ["index", "middle", "ring", "pinky"]:
		var curl := 0.0
		for joint in 3:
			curl += CURLS[joint]
			var bone := _bones.find_bone("%s_%02d_r" % [finger, joint + 1])
			_turn(bone, _facing(bone, Basis(ahead, curl) * _swing(Vector3.RIGHT, Vector3.DOWN, fingers, palm)))
	# The thumb comes round from the other side and lies across the grip, over the fingers.
	var bent := _swing(Vector3.RIGHT, Vector3.DOWN, fingers, palm)
	var thumb: Array[int] = [_bones.find_bone("thumb_01_r"), _bones.find_bone("thumb_02_r"), _bones.find_bone("thumb_03_r")]
	for joint in 3:
		var was := bent * _rest_way(thumb[mini(joint, 1)], thumb[mini(joint, 1) + 1])
		var aim := THUMB[joint]
		var way := (fingers * aim.x + palm * aim.y + ahead * aim.z).normalized()
		_turn(thumb[joint], _facing(thumb[joint], Basis(Quaternion(was, way)) * bent))
