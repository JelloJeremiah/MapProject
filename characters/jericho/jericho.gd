extends CharacterModel
## Jericho: a built and painted model on the shared skeleton, drawn in watercolor and pencil.
## His coat and scarf swing by themselves, and he blinks and sometimes smirks.

const FOLDER: String = "res://characters/jericho/"
const BODY: PackedScene = preload(FOLDER + "jericho.glb")
const PAINT: Texture2D = preload(FOLDER + "paint.png")
const FACE: Dictionary[String, Texture2D] = {
	"Face_skin": preload(FOLDER + "skin.png"), "Face_mouth": preload(FOLDER + "mouth.png"),
	"Face_white": preload(FOLDER + "white.png"), "Face_iris": preload(FOLDER + "iris.png"),
	"Face_brow": preload(FOLDER + "brow.png"),
	"Face_line": preload(FOLDER + "line.png")}
const SEE_THROUGH: Array[String] = ["Face_iris", "Face_brow", "Face_line"]
const COAT_CHAINS: int = 8
## His hips sit this much higher than the ones the animations were made for.
const HIP_RATIO: float = 0.924 / 0.917

@export_group("Look")
## Brightens him so he reads clearly in the painted world.
@export_range(0.5, 3.0, 0.05) var brightness: float = 0.95
## How dark the pencil lines in the shade are. 0 turns them off.
@export_range(0.0, 1.0, 0.05) var pencil: float = 0.3
@export_group("Hands")
## How open his hands hang. 0 follows the animation exactly, which often means tight fists.
@export_range(0.0, 1.0, 0.05) var open_hands: float = 0.5
@export_group("Cloth")
## How firmly the coat keeps its shape. Lower swings more.
@export_range(0.2, 6.0, 0.1) var coat_stiffness: float = 1.8
## How firmly the scarf keeps its shape. Lower swings more.
@export_range(0.1, 6.0, 0.1) var scarf_stiffness: float = 0.7
@export_group("Face")
## Average seconds between blinks.
@export_range(1.0, 15.0, 0.5) var blink_every: float = 4.0
## Average seconds between smirks while standing still.
@export_range(5.0, 120.0, 1.0) var smirk_every: float = 22.0

var _face: MeshInstance3D
var _next_blink: float = 2.0
var _next_smirk: float = 9.0


func _make_body() -> Node3D:
	var body := BODY.instantiate() as Node3D
	var skeleton := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
	skeleton.motion_scale = HIP_RATIO
	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if part.name in [&"Face", &"Neck"]:
			# Small features and the chin would throw blotchy shadows over the face.
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.name == &"Face":
			_face = part
		for surface in part.mesh.get_surface_count():
			part.set_surface_override_material(surface, _ink(part.mesh.surface_get_material(surface).resource_name))
	var hands := OpenHands.new()
	hands.name = "OpenHands"
	hands.influence = open_hands
	skeleton.add_child(hands)
	_hang_cloth(skeleton)
	return body


func _process(delta: float) -> void:
	_next_blink -= delta
	if _next_blink <= 0.0:
		_next_blink = randf_range(0.5, 1.5) * blink_every
		_show_look("blink", 1.0, 0.07, 0.05, 0.11)
	_next_smirk -= delta
	if _next_smirk <= 0.0:
		_next_smirk = randf_range(0.6, 1.4) * smirk_every
		if _pace < 0.3:
			_show_look("smirk", 1.0, 0.5, 2.6, 0.7)


## Eases one expression in, holds it, and lets it go.
func _show_look(expression: String, amount: float, ease_in: float, hold: float, ease_out: float) -> void:
	var setting := "blend_shapes/" + expression
	var change := create_tween().set_trans(Tween.TRANS_SINE)
	change.tween_property(_face, setting, amount, ease_in)
	change.tween_interval(hold)
	change.tween_property(_face, setting, 0.0, ease_out)


func _ink(part: String) -> ShaderMaterial:
	var settings: Dictionary[StringName, Variant] = {
		&"picture_brightness": brightness, &"picture_lift": 0.85, &"hatch_amount": pencil}
	if part == "NeckSkin":
		settings[&"base_color"] = Color8(238, 204, 178)
	elif FACE.has(part):
		settings[&"picture"] = FACE[part]
		settings[&"hatch_amount"] = pencil * 0.7
		settings[&"picture_brightness"] = brightness * 0.92
		settings[&"rim_amount"] = 0.4
	else:
		settings[&"picture"] = PAINT
	return PaintKit.material(PaintKit.INK_CUT if part in SEE_THROUGH else PaintKit.INK, settings)


## The coat's skirt and the scarf's tail hang from extra bones that swing and stay out of the legs.
func _hang_cloth(skeleton: Skeleton3D) -> void:
	var cloth := SpringBoneSimulator3D.new()
	cloth.name = "Cloth"
	skeleton.add_child(cloth)
	cloth.setting_count = COAT_CHAINS + 1
	for chain in COAT_CHAINS:
		_hang(cloth, chain, "coat%d_1" % chain, "coat%d_2" % chain, 0.19, coat_stiffness, 0.45, 0.35)
	_hang(cloth, COAT_CHAINS, "scarf_1", "scarf_4", 0.12, scarf_stiffness, 0.35, 0.3)
	for bone: String in ["thigh_l", "thigh_r"]:
		_add_bump(cloth, bone, 0.095, 0.46, 0.2)
	_add_bump(cloth, "spine_02", 0.13, 0.5, -0.06)


func _hang(cloth: SpringBoneSimulator3D, index: int, first: String, last: String, tip: float, stiffness: float, drag: float, gravity: float) -> void:
	cloth.set_root_bone_name(index, first)
	cloth.set_end_bone_name(index, last)
	cloth.set_extend_end_bone(index, true)
	cloth.set_end_bone_length(index, tip)
	cloth.set_radius(index, 0.02)
	cloth.set_stiffness(index, stiffness)
	cloth.set_drag(index, drag)
	cloth.set_gravity(index, gravity)


func _add_bump(cloth: SpringBoneSimulator3D, bone: String, radius: float, height: float, along: float) -> void:
	var bump := SpringBoneCollisionCapsule3D.new()
	cloth.add_child(bump)
	bump.bone_name = bone
	bump.radius = radius
	bump.height = height
	bump.position_offset = Vector3(0.0, along, 0.0)


## Eases the fingers part of the way back to straight, after the animation has moved them.
class OpenHands extends SkeletonModifier3D:
	const FINGERS: Array[String] = ["index", "middle", "ring", "pinky"]
	## The little finger curls most and the first finger least, as in a resting hand.
	const EASE: Array[float] = [1.0, 0.9, 0.8, 0.7]

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		for finger in FINGERS.size():
			for joint: int in [1, 2, 3]:
				for side: String in ["l", "r"]:
					var bone := skeleton.find_bone("%s_%02d_%s" % [FINGERS[finger], joint, side])
					var straight := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
					skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(straight, EASE[finger]))
