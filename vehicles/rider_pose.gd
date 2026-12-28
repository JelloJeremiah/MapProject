class_name RiderPose
extends SkeletonModifier3D
## Poses the shared skeleton for riding: hips on the seat, hands on the grips and boots on the pegs.
## All places are measured in [member frame], which leans with the vehicle and faces -Z. It works for
## every character, whatever the length of their arms and legs.

## Rest poses face +Z, the frame faces -Z.
const ABOUT := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0))
const SIDES: Array[String] = ["l", "r"]

var frame: Node3D
var hips := Vector3(0.0, 0.96, 0.25)
var lean: float = 0.3 ## How far the back bends forward, in radians.
var tilt: float = 0.0 ## Sideways bend, positive to the left.
var level: float = 0.0 ## Extra sideways tilt of the head alone, positive to the left.
var look: float = 0.0 ## Where the head turns, positive to the left.
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## Left and right palms.
var hold: Array[float] = [1.0, 1.0] ## How firmly each hand grips.
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## Left and right ankles.
var toes: Array[float] = [0.0, 0.0] ## How far each foot points down.

var _bones: Skeleton3D
var _place: Transform3D # From the frame to the skeleton.


func _process_modification_with_delta(_delta: float) -> void:
	_bones = get_skeleton()
	if _bones == null or not is_instance_valid(frame):
		return
	_place = _bones.global_transform.affine_inverse() * frame.global_transform
	var pelvis := _bones.find_bone("pelvis")
	_bones.set_bone_global_pose(pelvis, Transform3D(_facing(pelvis, _bend(lean * 0.45, tilt * 0.3)), _place * hips))
	var share := 0.45
	for part: Array in [["spine_01", 0.75, 0.55], ["spine_02", 1.0, 0.8], ["spine_03", 1.15, 1.0], ["neck_01", 0.6, 0.6], ["Head", 0.12, 0.25]]:
		share = part[1]
		var bone := _bones.find_bone(part[0])
		var turn := Basis(Vector3.UP, look * (1.0 if part[0] == "Head" else (0.5 if part[0] == "neck_01" else 0.12)))
		_turn(bone, _facing(bone, turn * _bend(lean * share, tilt * float(part[2]) + level * (1.0 if part[0] == "Head" else (0.5 if part[0] == "neck_01" else 0.0)))))
	for side in 2:
		_reach(side)
		_step(side)


func _bend(forward: float, sideways: float) -> Basis:
	return Basis(Vector3.BACK, sideways) * Basis(Vector3.RIGHT, -forward)


## How a bone sits in the skeleton when its rest pose is turned by `turn` in the frame.
func _facing(bone: int, turn: Basis) -> Basis:
	return (_place.basis.orthonormalized() * turn * ABOUT * _bones.get_bone_global_rest(bone).basis.orthonormalized()).orthonormalized()


func _turn(bone: int, facing: Basis) -> void:
	_bones.set_bone_global_pose(bone, Transform3D(facing, _bones.get_bone_global_pose(bone).origin))


## Where a bone is now, seen from the frame.
func _at(bone: int) -> Vector3:
	return _place.affine_inverse() * _bones.get_bone_global_pose(bone).origin


func _length(from: int, to: int) -> float:
	return _bones.get_bone_global_rest(from).origin.distance_to(_bones.get_bone_global_rest(to).origin)


## Which way a limb points at rest, in the frame.
func _rest_way(from: int, to: int) -> Vector3:
	return ABOUT * (_bones.get_bone_global_rest(to).origin - _bones.get_bone_global_rest(from).origin).normalized()


## Turns one pair of directions into another: along the limb, and around its joint.
func _swing(way_was: Vector3, hinge_was: Vector3, way: Vector3, hinge: Vector3) -> Basis:
	return _square(way, hinge) * _square(way_was, hinge_was).transposed()


func _square(way: Vector3, hinge: Vector3) -> Basis:
	var along := way.normalized()
	var across := (hinge - along * hinge.dot(along)).normalized()
	return Basis(along, across, along.cross(across))


## The middle joint of a limb that reaches from `start` to `goal`.
func _joint(start: Vector3, goal: Vector3, upper: float, lower: float, toward: Vector3) -> Vector3:
	var way := goal - start
	var far := clampf(way.length(), absf(upper - lower) + 0.02, upper + lower - 0.004)
	way = way.normalized()
	var along := (upper * upper - lower * lower + far * far) / (2.0 * far)
	var out := (toward - way * toward.dot(way)).normalized()
	return start + way * along + out * sqrt(maxf(upper * upper - along * along, 0.0))


func _limb(first: int, second: int, end: int, goal: Vector3, toward: Vector3, folds: Vector3) -> void:
	var start := _at(first)
	var upper := _length(first, second)
	var lower := _length(second, end)
	var reach := start + (goal - start).limit_length(upper + lower - 0.004)
	var middle := _joint(start, reach, upper, lower, toward)
	var one := (middle - start).normalized()
	var two := (reach - middle).normalized()
	var hinge := one.cross(two)
	if hinge.length() < 0.001:
		hinge = one.cross(-toward)
	var rest_one := _rest_way(first, second)
	var rest_two := _rest_way(second, end)
	var rest_hinge := rest_one.cross(folds)
	_turn(first, _facing(first, _swing(rest_one, rest_hinge, one, hinge)))
	_turn(second, _facing(second, _swing(rest_two, rest_hinge, two, hinge)))


func _reach(side: int) -> void:
	var out := -1.0 if side == 0 else 1.0
	var hand := _bones.find_bone("hand_" + SIDES[side])
	var firm := hold[side]
	# Fingers lie over the grip, pointing ahead and a little down.
	var fingers := Vector3(out * 0.42, -0.42, -0.85).normalized().slerp(Vector3(out * 0.05, -1.0, -0.1).normalized(), 1.0 - firm)
	var palm := Vector3(0.0, -1.0, 0.42).normalized().slerp(Vector3(-out, 0.0, 0.0), 1.0 - firm)
	var wrist := hands[side] - fingers * 0.082 - palm * 0.028
	_limb(_bones.find_bone("upperarm_" + SIDES[side]), _bones.find_bone("lowerarm_" + SIDES[side]), hand, wrist, Vector3(out * 0.75, -0.6, 0.35), Vector3(0.0, 0.0, -1.0))
	var rest := Vector3(out, 0.0, 0.0)
	_turn(hand, _facing(hand, _swing(rest, Vector3.DOWN, fingers, palm)))
	if firm <= 0.0:
		return
	# Curl each finger around the bar, joint by joint.
	var across := fingers.cross(palm).normalized()
	for finger: String in ["index", "middle", "ring", "pinky"]:
		var curl := 0.0
		for joint in 3:
			var bone := _bones.find_bone("%s_%02d_%s" % [finger, joint + 1, SIDES[side]])
			if bone < 0:
				continue
			curl += [0.75, 1.15, 0.85][joint] * firm
			_turn(bone, _facing(bone, Basis(across, curl) * _swing(rest, Vector3.DOWN, fingers, palm)))


func _step(side: int) -> void:
	var out := -1.0 if side == 0 else 1.0
	var foot := _bones.find_bone("foot_" + SIDES[side])
	_limb(_bones.find_bone("thigh_" + SIDES[side]), _bones.find_bone("calf_" + SIDES[side]), foot, feet[side], Vector3(out * 0.28, 0.35, -1.0), Vector3(0.0, 0.0, 1.0))
	_turn(foot, _facing(foot, Basis(Vector3.UP, -out * 0.12) * Basis(Vector3.RIGHT, -toes[side])))
