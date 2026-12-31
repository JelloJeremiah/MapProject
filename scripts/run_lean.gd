class_name RunLean
extends RiderPose
## Leans a runner forward on top of any run. The feet stay exactly where the run puts them, so nothing slides:
## hips, back and shoulders tip, the legs reach back to their own feet, and the head keeps looking ahead.

## How the lean is shared out. The hips carry everything above them, so these add up to 1.
const SHARES: Dictionary[String, float] = {"pelvis": 0.5, "spine_01": 0.2, "spine_02": 0.2, "spine_03": 0.1}
## How much of it neck and head take back.
const LOOKS_UP: Dictionary[String, float] = {"neck_01": 0.35, "Head": 0.4}
## How far the hips sink for each radian, in metres.
const SINKS: float = 0.10

## In radians.
var amount: float = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	if amount < 0.002 or not is_instance_valid(frame):
		return
	_bones = get_skeleton()
	_place = _bones.global_transform.affine_inverse() * frame.global_transform
	var legs: Array[Array] = []
	for side in SIDES:
		var leg: Array[Transform3D] = []
		for part: String in ["thigh_", "calf_", "foot_"]:
			leg.append(_bones.get_bone_global_pose(_bones.find_bone(part + side)))
		legs.append(leg)
	for bone in SHARES:
		_tip(bone, amount * SHARES[bone], SINKS * amount if bone == "pelvis" else 0.0)
	for bone in LOOKS_UP:
		_tip(bone, -amount * LOOKS_UP[bone])
	for side in 2:
		_reach_foot(SIDES[side], legs[side])


func _tip(title: String, angle: float, sink: float = 0.0) -> void:
	var bone := _bones.find_bone(title)
	var pose := _bones.get_bone_global_pose(bone)
	var to_bones := _place.basis.orthonormalized()
	pose.basis = to_bones * Basis(Vector3.RIGHT, -angle) * to_bones.inverse() * pose.basis
	pose.origin += to_bones * Vector3.DOWN * sink
	_bones.set_bone_global_pose(bone, pose)


## Bends the knee so the foot ends up back where it was, with the knee toward the same side.
func _reach_foot(side: String, was: Array) -> void:
	var thigh := _bones.find_bone("thigh_" + side)
	var calf := _bones.find_bone("calf_" + side)
	var hip := _bones.get_bone_global_pose(thigh).origin
	var knee: Vector3 = was[1].origin
	var ankle: Vector3 = was[2].origin
	var bend := _joint(hip, ankle, _length(thigh, calf), _length(calf, _bones.find_bone("foot_" + side)),
			knee - (was[0].origin + ankle) * 0.5 - _place.basis.z * 0.02)
	_bones.set_bone_global_pose(thigh, Transform3D(Basis(Quaternion((knee - was[0].origin).normalized(), (bend - hip).normalized())) * was[0].basis, hip))
	_bones.set_bone_global_pose(calf, Transform3D(Basis(Quaternion((ankle - knee).normalized(), (ankle - bend).normalized())) * was[1].basis, bend))
	_bones.set_bone_global_pose(_bones.find_bone("foot_" + side), was[2])
