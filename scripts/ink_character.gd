class_name InkCharacter
extends CharacterModel
## A character built with tools/character_kit: a painted model on the shared skeleton, drawn in watercolor
## and pencil. Everything is read from the scene's own folder: body.glb, paint.png and the face pictures.
## Bones named like scarf_1, scarf_2 or coat0_1 swing by themselves. Settings here can differ per character.

const PARTS: Dictionary[String, String] = {
	"Face_skin": "skin", "Face_mouth": "mouth", "Face_white": "white", "Face_iris": "iris",
	"Face_brow": "brow", "Face_line": "line"}
const SEE_THROUGH: Array[String] = ["Face_iris", "Face_brow", "Face_line"]
## Hip height in the shared animations.
const SHARED_HIPS: float = 0.917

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
## How firmly scarves, capes and long hair keep their shape. Lower swings more.
@export_range(0.1, 6.0, 0.1) var tail_stiffness: float = 0.7
@export_group("Face")
## Average seconds between blinks.
@export_range(1.0, 15.0, 0.5) var blink_every: float = 4.0
## Average seconds between smirks while standing still.
@export_range(5.0, 120.0, 1.0) var smirk_every: float = 22.0
## How much running shows on the face: a set brow, open-mouthed breathing, now and then clenched teeth. 0 turns it off.
@export_range(0.0, 1.0, 0.05) var effort: float = 0.8

var _face: MeshInstance3D
var _folder: String
var _next_blink: float = 2.0
var _next_smirk: float = 9.0
var _asked: Dictionary[String, float] = {} # Expressions shown for a moment, by blinks, smirks and habits.
var _shown: Dictionary[String, float] = {}
var _tired: float = 0.0 # 0 is rested, 1 is well out of breath.
var _strain: float = 0.0 # How hard he is running right now.
var _breath: float = 0.0
var _next_strain: float = 6.0


func _make_body() -> Node3D:
	_folder = scene_file_path.get_base_dir() + "/"
	var body := (load(_folder + "body.glb") as PackedScene).instantiate() as Node3D
	var skeleton := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
	skeleton.motion_scale = skeleton.get_bone_global_rest(skeleton.find_bone("pelvis")).origin.y / SHARED_HIPS
	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if part.name in [&"Face", &"Neck"]:
			# Small features and the chin would throw blotchy shadows over the face.
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.name == &"Face":
			_face = part
		for surface in part.mesh.get_surface_count():
			part.set_surface_override_material(surface, _ink(part.mesh.surface_get_material(surface) as BaseMaterial3D))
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
		if _pace < 0.3 and (_habits == null or not _habits.busy()):
			_show_look("smirk", 1.0, 0.5, 2.6, 0.7)
	_show_effort(delta)


## Eases one expression in, holds it, and lets it go.
func _show_look(expression: String, amount: float, ease_in: float, hold: float, ease_out: float) -> void:
	var change := create_tween().set_trans(Tween.TRANS_SINE)
	var ask := func(now: float) -> void: _asked[expression] = now
	change.tween_method(ask, _asked.get(expression, 0.0), amount, ease_in)
	change.tween_interval(hold)
	change.tween_method(ask, amount, 0.0, ease_out)


## Running shows on the face, and it takes a moment to catch one's breath afterward.
func _show_effort(delta: float) -> void:
	var running := _pace > _paces[1] + 1.0
	_strain = move_toward(_strain, 1.0 if running else 0.0, delta / (0.7 if running else 1.6))
	_tired = move_toward(_tired, 1.0 if running else 0.0, delta / (14.0 if running else 7.0))
	_breath = fmod(_breath + delta / lerpf(1.7, 1.15, _tired), 1.0)
	if running:
		_next_strain -= delta
		if _next_strain <= 0.0:
			_next_strain = randf_range(5.0, 14.0)
			match randi() % 4:
				0: _show_look("smirk", 0.9, 0.35, 1.6, 0.5)
				1: _show_look("brows_up", 0.8, 0.25, 0.7, 0.4)
				_: _show_look("grit", 0.9, 0.25, randf_range(0.8, 1.8), 0.35)
	# In quickly, out slowly, and never quite shut while running hard.
	var open := smoothstep(0.0, 0.3, _breath) * (1.0 - smoothstep(0.38, 1.0, _breath))
	var panting := maxf(_strain * 0.45, _tired) * lerpf(0.12, 0.62, open)
	var mouth_busy := maxf(maxf(_asked.get("smirk", 0.0), _asked.get("grit", 0.0)), _asked.get("talk", 0.0))
	var brow_busy: float = _asked.get("brows_up", 0.0)
	var faces: Dictionary[String, float] = {
		"talk": panting * effort * (1.0 - mouth_busy), "focus": _strain * lerpf(0.65, 1.0, _tired) * effort * (1.0 - brow_busy)}
	for expression in _asked:
		faces[expression] = maxf(faces.get(expression, 0.0), _asked[expression])
	for expression in faces:
		if _shown.get(expression, 0.0) != faces[expression]:
			_shown[expression] = faces[expression]
			_face.set("blend_shapes/" + expression, faces[expression]) # Faces made before an expression existed ignore it.


func _ink(made: BaseMaterial3D) -> ShaderMaterial:
	var part := made.resource_name
	var settings: Dictionary[StringName, Variant] = {
		&"picture_brightness": brightness, &"picture_lift": 0.85, &"hatch_amount": pencil}
	if part == "NeckSkin":
		settings[&"base_color"] = made.albedo_color
	elif PARTS.has(part):
		settings[&"picture"] = load(_folder + PARTS[part] + ".png")
		settings[&"hatch_amount"] = pencil * 0.7
		settings[&"picture_brightness"] = brightness * 0.92
		settings[&"rim_amount"] = 0.4
	else:
		settings[&"picture"] = load(_folder + "paint.png")
	return PaintKit.material(PaintKit.INK_CUT if part in SEE_THROUGH else PaintKit.INK, settings)


## Coats, scarves and long hair hang from extra bones that swing and stay out of the legs.
func _hang_cloth(skeleton: Skeleton3D) -> void:
	var chains: Array[PackedStringArray] = []
	for bone in skeleton.get_bone_count():
		var first := skeleton.get_bone_name(bone)
		if not first.ends_with("_1"):
			continue
		var last := first
		var count := 1
		while skeleton.find_bone(first.trim_suffix("1") + str(count + 1)) >= 0:
			count += 1
			last = first.trim_suffix("1") + str(count)
		chains.append(PackedStringArray([first, last]))
	if chains.is_empty():
		return
	var cloth := SpringBoneSimulator3D.new()
	cloth.name = "Cloth"
	skeleton.add_child(cloth)
	cloth.setting_count = chains.size()
	for chain in chains.size():
		var is_coat := chains[chain][0].begins_with("coat")
		_hang(cloth, chain, chains[chain][0], chains[chain][1], 0.19 if is_coat else 0.12,
				coat_stiffness if is_coat else tail_stiffness, 0.45 if is_coat else 0.35, 0.35 if is_coat else 0.3)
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
