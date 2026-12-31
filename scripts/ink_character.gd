class_name InkCharacter
extends CharacterModel
## A character built with tools/character_kit: a painted model on the shared skeleton, drawn in watercolor
## and pencil. Everything is read from the scene's own folder: body.glb, paint.png and the face pictures.
## Bones named like scarf_1, scarf_2 or coat0_1 swing by themselves. Settings here can differ per character.

const PARTS: Dictionary[String, String] = {
	"Face_skin": "skin", "Face_mouth": "mouth", "Face_white": "white", "Face_iris": "iris",
	"Face_brow": "brow", "Face_line": "line"}
## Painted features and light for every built face (made by tools/character_kit/face_maps.py).
const FACE_FORM: Texture2D = preload("res://art/face_form.png")
const FACE_LIGHT: Texture2D = preload("res://art/face_light.png")
const EYE_PARTS: Array[String] = ["Face_iris", "Face_white", "Face_brow", "Face_line"]
## Hip height in the shared animations.
const SHARED_HIPS: float = 0.917

@export_group("Look")
## Brightens him so he reads clearly in the painted world.
@export_range(0.5, 3.0, 0.05) var brightness: float = 0.95
## How dark the pencil lines in the shade are. 0 turns them off.
@export_range(0.0, 1.0, 0.05) var pencil: float = 0.0
@export_group("Cel shading")
## 1 is crisp cel shading with rich shadow colors. 0 is the softer watercolor look.
@export_range(0.0, 1.0, 0.05) var cel: float = 1.0
## How much light ignores small bumps and sees clean, simple shapes instead.
@export_range(0.0, 1.0, 0.05) var clean_light: float = 1.0
## Color strength. 1 is as painted.
@export_range(0.5, 1.8, 0.05) var vividness: float = 1.2
## What shadows on clothes and hair lean toward.
@export var shadow_hue: Color = Color(0.80, 0.72, 0.94)
## What shadows on skin lean toward.
@export var skin_shadow_hue: Color = Color(1.0, 0.70, 0.68)
## How bright shadows are.
@export_range(0.0, 1.0, 0.02) var shadow_light: float = 0.42
## How much purer colors get in the shade.
@export_range(0.0, 1.0, 0.05) var shadow_richness: float = 0.6
## Width of the colored outlines in pixels. 0 turns them off.
@export_range(0.0, 4.0, 0.1) var line_width: float = 1.6
## How bright the crisp light along the edge of the hair is. Less suits strong hair colors, which it turns pale.
@export_range(0.0, 1.5) var hair_rim: float = 1.0
@export_group("Look")
## Where to find pictures this character does not have, for a second version of somebody.
@export_dir var pictures_from: String = ""
## How strongly metal parts mirror the sky and catch the light.
@export_range(0.0, 1.5, 0.05) var metal_shine: float = 1.0
## Small lamps on characters that have them.
@export var glow_color: Color = Color("5fd8f5")
@export_range(0.0, 6.0, 0.1) var glow_energy: float = 1.6
## How deep cut lines, screws and woven parts look on metal, for characters with a bumps.png.
@export_range(0.0, 2.0, 0.05) var bump_depth: float = 1.0
## The tint of visors.
@export var glass_color: Color = Color("1f090d")
@export_group("Fabric")
## How clearly the threads of clothes show, and how much light runs along them. 0 is plain color.
@export_range(0.0, 1.5, 0.05) var weave: float = 1.0
## What the red, green and blue places of fabric.png are woven as. See tools/character_kit/fabric.py.
@export var red_fabric: PaintKit.Fabric = PaintKit.Fabric.TWILL
@export var green_fabric: PaintKit.Fabric = PaintKit.Fabric.KNIT
@export var blue_fabric: PaintKit.Fabric = PaintKit.Fabric.CANVAS
## How thick the threads of each of the three are. 1 is fine clothing, 2 a chunky scarf.
@export var thread_size: Vector3 = Vector3.ONE
@export_group("Hands")
## How open his hands hang. 0 follows the animation exactly, which often means tight fists.
@export_range(0.0, 1.0, 0.05) var open_hands: float = 0.5
@export_group("Cloth")
## Above 0, a jacket or coat hangs loose and swings this many times a second. 0 uses the firmer springs set by Coat Stiffness.
@export_range(0.0, 3.0, 0.05) var coat_pace: float = 0.0
## How far a loose jacket streams back while moving.
@export_range(0.0, 0.2, 0.005) var coat_stream: float = 0.045
## For long skirts: how far the cloth always stays from the middle of thighs and shins, in metres. 0 only pushes softly, which suits jackets.
@export_range(0.0, 0.2, 0.005) var skirt_off_legs: float = 0.0
## How firmly the coat keeps its shape. Lower swings more.
@export_range(0.2, 6.0, 0.1) var coat_stiffness: float = 1.8
## How firmly scarves, capes and long hair keep their shape. Lower swings more.
@export_range(0.1, 6.0, 0.1) var tail_stiffness: float = 0.7
## How quickly long hair swings: swings a second. Lower is slower and heavier.
@export_range(0.4, 2.5, 0.05) var hair_pace: float = 1.0
## How far long hair streams out behind while moving.
@export_range(0.0, 0.15, 0.005) var hair_stream: float = 0.07
## Hangs every hair_ chain from its own bone and lets it swing its own way out, for flaps and sash tails instead of one head of hair.
@export var loose_ends: bool = false
@export_group("Face")
## How strongly the nose, lips, eyelids and cheeks are painted and shaded. 0 is the old flat face.
@export_range(0.0, 1.0, 0.05) var face_depth: float = 1.0
## How dark the lashes are drawn. 1 is black.
@export_range(0.0, 1.0, 0.05) var dark_lashes: float = 0.5
## How deep the irises seem to lie behind the front of the eye. They drift a little as you walk around. 0 is a flat picture.
@export_range(0.0, 0.8, 0.05) var iris_depth: float = 0.35
## How far the lights in the eyes glide and flare as you walk around. 0 keeps them still.
@export_range(0.0, 1.5, 0.05) var eye_shine: float = 1.0
## Average seconds between blinks.
@export_range(1.0, 15.0, 0.5) var blink_every: float = 4.0
## What crosses the face now and then while standing still: smirk, smile, joy, wink or brows_up.
@export var idle_look: String = "smirk"
## Average seconds between them.
@export_range(5.0, 120.0, 1.0) var smirk_every: float = 22.0
## How much running shows on the face: a set brow, open-mouthed breathing, now and then clenched teeth. 0 turns it off.
@export_range(0.0, 1.0, 0.05) var effort: float = 0.8

var _face: MeshInstance3D
var _folder: String
var _face_skin: ShaderMaterial
var _follows_head: Array[ShaderMaterial] = [] # Everything drawn differently depending on where the face looks.
var _finished: bool = false # Whether tools/character_kit/finish_head.py has given this body a skull and clean normals.
var _skeleton_now: Skeleton3D
var _head_bone: int = -1
var _head_bind: Transform3D
var _open_hands: OpenHands
var _in_hand: Dictionary[String, Node3D] = {}
var _worn: Dictionary[String, Node3D] = {} # What hangs on the body, so that a thing taken in hand is gone from there.
var _next_blink: float = 2.0
var _next_smirk: float = 9.0
var _asked: Dictionary[String, float] = {} # Expressions shown for a moment, by blinks, smirks and habits.
var _shown: Dictionary[String, float] = {}
var _tired: float = 0.0 # 0 is rested, 1 is well out of breath.
var _strain: float = 0.0 # How hard he is running right now.
var _breath: float = 0.0
var _next_strain: float = 6.0


func _ready() -> void:
	super()
	if _habits != null:
		_habits.grab = hold
	if _habits != null and skirt_off_legs > 0.0:
		_habits.get_parent().move_child(_habits, 0) # Before the skirt, which must make way for a kick.


func _make_body() -> Node3D:
	_folder = scene_file_path.get_base_dir() + "/"
	var body := (load(_folder + "body.glb") as PackedScene).instantiate() as Node3D
	var skeleton := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
	skeleton.motion_scale = skeleton.get_bone_global_rest(skeleton.find_bone("pelvis")).origin.y / SHARED_HIPS
	_finished = skeleton.has_node("Skull")
	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if part.name in [&"Face", &"Neck"]:
			# Small features and the chin would throw blotchy shadows over the face.
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.name == &"Face":
			_face = part
		for surface in part.mesh.get_surface_count():
			part.set_surface_override_material(surface, _ink(part.mesh.surface_get_material(surface) as BaseMaterial3D))
	_follow_head(skeleton)
	_wear_gear(skeleton)
	var hands := OpenHands.new()
	_open_hands = hands
	hands.name = "OpenHands"
	hands.influence = open_hands
	skeleton.add_child(hands)
	_hang_cloth(skeleton)
	return body


## The face's light needs to know which way the head is turned, after every move has been applied.
func _follow_head(skeleton: Skeleton3D) -> void:
	if _face == null or _face_skin == null or _face.skin == null:
		return
	_head_bone = skeleton.find_bone("Head")
	for bind in _face.skin.get_bind_count():
		var bone := _face.skin.get_bind_bone(bind)
		if (_face.skin.get_bind_name(bind) == &"Head") if bone < 0 else (bone == _head_bone):
			_head_bind = _face.skin.get_bind_pose(bind)
	_skeleton_now = skeleton
	skeleton.skeleton_updated.connect(_turn_light)


func _turn_light() -> void:
	if not _skeleton_now.is_inside_tree():
		return
	var turn := (_skeleton_now.global_transform * _skeleton_now.get_bone_global_pose(_head_bone) * _head_bind).basis
	for ink in _follows_head:
		ink.set_shader_parameter(&"face_ahead", turn.z.normalized())
		ink.set_shader_parameter(&"face_left", turn.x.normalized())


## Stiff things worn or carried: every mesh in gear.glb is named after the bone it hangs from, such as thigh_r__spanner.
## Things for the hands stay out of sight until [method hold].
func _wear_gear(skeleton: Skeleton3D) -> void:
	if not ResourceLoader.exists(_folder + "gear.glb"):
		return
	var shaped: Dictionary[String, Transform3D] = {} # The gear was modeled around the pose the body was shaped in.
	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for bind in (part.skin.get_bind_count() if part.skin != null else 0):
			var bone := part.skin.get_bind_bone(bind)
			var title := part.skin.get_bind_name(bind) if bone < 0 else StringName(skeleton.get_bone_name(bone))
			shaped[String(title)] = part.skin.get_bind_pose(bind)
	var gear := (load(_folder + "gear.glb") as PackedScene).instantiate()
	for piece: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
		var names := String(piece.name).split("__")
		if names.size() != 2 or not shaped.has(names[0]):
			push_error("Gear %s does not name a bone" % piece.name)
			continue
		var spot := BoneAttachment3D.new()
		spot.name = "Gear_" + names[1]
		skeleton.add_child(spot)
		spot.bone_name = names[0]
		var copy := MeshInstance3D.new()
		copy.mesh = piece.mesh
		copy.transform = shaped[names[0]] * piece.transform
		for surface in copy.mesh.get_surface_count():
			copy.set_surface_override_material(surface, _shade_cel(PaintKit.material(PaintKit.INK, {
				&"base_color": (copy.mesh.surface_get_material(surface) as BaseMaterial3D).albedo_color,
				&"picture_brightness": brightness, &"picture_lift": 0.85, &"hatch_amount": pencil}), "", 0.0))
		spot.add_child(copy)
		if names[0].begins_with("hand_"):
			_in_hand[names[1]] = spot
			spot.hide()
		else:
			_worn[names[1]] = spot
	gear.free()


## Takes things from the gear in hand, such as ["spanner"], and puts away the rest.
func hold(things: Array = []) -> void:
	for title in _in_hand:
		_in_hand[title].visible = title in things
		if _worn.has(title):
			_worn[title].visible = not title in things
	_open_hands.influence = open_hands if things.is_empty() else 0.0


func _process(delta: float) -> void:
	_next_blink -= delta
	if _next_blink <= 0.0:
		_next_blink = randf_range(0.5, 1.5) * blink_every
		_show_look("blink", 1.0, 0.07, 0.05, 0.11)
	_next_smirk -= delta
	if _next_smirk <= 0.0:
		_next_smirk = randf_range(0.6, 1.4) * smirk_every
		if _pace < 0.3 and (_habits == null or not _habits.busy()):
			_show_look(idle_look, 1.0, 0.5, 2.6, 0.7)
	if _face != null:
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
	var mouth_busy := 0.0
	for expression: String in ["smirk", "grit", "talk", "smile", "joy", "surprise"]:
		mouth_busy = maxf(mouth_busy, _asked.get(expression, 0.0))
	var brow_busy: float = _asked.get("brows_up", 0.0)
	var faces: Dictionary[String, float] = {
		"talk": panting * effort * (1.0 - mouth_busy), "focus": _strain * lerpf(0.65, 1.0, _tired) * effort * (1.0 - brow_busy)}
	for expression in _asked:
		faces[expression] = maxf(faces.get(expression, 0.0), _asked[expression])
	for expression in faces:
		if _shown.get(expression, 0.0) != faces[expression]:
			_shown[expression] = faces[expression]
			_face.set("blend_shapes/" + expression, faces[expression]) # Faces made before an expression existed ignore it.


## A character with a face unlike the others can have its own painted features and light.
func _own_or(shared: Texture2D, title: String) -> Texture2D:
	return _picture(title) if ResourceLoader.exists(_folder + title + ".png") else shared


func _has_picture(title: String) -> bool:
	return ResourceLoader.exists(_folder + title + ".png") or (not pictures_from.is_empty() and ResourceLoader.exists("%s/%s.png" % [pictures_from, title]))


func _picture(title: String) -> Texture2D:
	var own := _folder + title + ".png"
	return load(own if ResourceLoader.exists(own) or pictures_from.is_empty() else "%s/%s.png" % [pictures_from, title]) as Texture2D


func _ink(made: BaseMaterial3D) -> Material:
	var result := _surface_look(made)
	var ink := result as ShaderMaterial
	var part := made.resource_name
	if ink == null or part in ["Glow", "Gloom"]:
		return result
	return _shade_cel(ink, part, clean_light if _finished else 0.0)


## Crisp shadows in rich colors, and a colored line around it. [param clean] is how much light follows its own normals.
func _shade_cel(ink: ShaderMaterial, part: String, clean: float) -> ShaderMaterial:
	var is_skin := part in ["Face_skin", "NeckSkin", "BodySkin", "Face_mouth"]
	var settings: Dictionary[StringName, Variant] = {
		&"cel": cel, &"cel_normals": clean, &"vividness": vividness, &"shadow_light": shadow_light * (1.25 if is_skin else 1.0),
		&"shadow_richness": shadow_richness, &"shadow_hue": skin_shadow_hue if is_skin else shadow_hue,
		&"shadow_step": cel * (0.09 if part == "Hair" else 0.03)}
	for setting in settings:
		ink.set_shader_parameter(setting, settings[setting])
	if line_width > 0.0 and cel > 0.0 and (not PARTS.has(part) or part == "Face_skin"):
		# Hair keeps its real shape here: its light sees one big form.
		var line: Dictionary[StringName, Variant] = {&"line_width": line_width, &"cel_normals": 0.0 if part == "Hair" else ceilf(clean)}
		for setting: StringName in [&"base_color", &"picture"]:
			if ink.get_shader_parameter(setting) != null:
				line[setting] = ink.get_shader_parameter(setting)
		ink.next_pass = PaintKit.bare_material(PaintKit.INK_OUTLINE, line)
		if part == "Face_skin":
			_follows_head.append(ink.next_pass as ShaderMaterial)
	return ink


func _surface_look(made: BaseMaterial3D) -> Material:
	var part := made.resource_name
	var settings: Dictionary[StringName, Variant] = {
		&"picture_brightness": brightness, &"picture_lift": 0.85, &"hatch_amount": pencil}
	if part in ["NeckSkin", "Scalp"]:
		settings[&"base_color"] = made.albedo_color
	elif part == "Hair":
		settings[&"picture"] = _picture("hair")
		settings[&"rim_amount"] = hair_rim
		return PaintKit.material(PaintKit.INK_HAIR, settings)
	elif part.begins_with("Metal_"): # A piece taken over from another character, in that one's paint.
		settings[&"picture"] = load("res://characters/%s/metal.png" % part.trim_prefix("Metal_"))
		settings[&"metal_shine"] = metal_shine
		return PaintKit.material(PaintKit.INK_METAL, settings)
	elif part == "Metal": # Polished plates: metal.png holds the color, and in its alpha how shiny each spot is.
		settings[&"picture"] = _picture("metal")
		settings[&"metal_shine"] = metal_shine
		if _has_picture("bumps"):
			settings.merge({&"bumps": _picture("bumps"), &"bump_amount": bump_depth})
		return PaintKit.material(PaintKit.INK_METAL, settings)
	elif part == "Glass": # A dark visor.
		settings[&"base_color"] = glass_color
		settings[&"picture_lift"] = 1.0
		return PaintKit.material(PaintKit.INK_GLASS, settings)
	elif part == "Glow":
		return PaintKit.glowing(glow_color, glow_energy)
	elif part == "Gloom": # Deep shadow no light reaches, such as inside a helmet.
		return PaintKit.material(PaintKit.INK, {&"base_color": Color(0.01, 0.009, 0.008), &"rim_amount": 0.0, &"hatch_amount": 0.0})
	elif part == "BodySkin": # Bare skin below the neck, painted in body.png.
		settings[&"picture"] = _picture("body")
		settings[&"picture_lift"] = 1.0
	elif part.begins_with("Extra_"): # Things with a picture of their own.
		settings[&"picture"] = _picture(part.trim_prefix("Extra_"))
	elif PARTS.has(part):
		settings[&"picture"] = _picture(PARTS[part])
		settings[&"hatch_amount"] = pencil * 0.7
		settings[&"picture_brightness"] = brightness * 0.92
		settings[&"rim_amount"] = 0.4
		if part == "Face_line":
			settings[&"base_color"] = Color.WHITE.lerp(Color(0.12, 0.08, 0.08), dark_lashes)
		if part in EYE_PARTS:
			settings[&"rim_amount"] = 0.0 # Or lashes and brows turn pale gray when they are seen from the side.
			if part == "Face_iris":
				settings.merge({&"iris_depth": iris_depth, &"eye_shine": eye_shine})
			var eye := PaintKit.material(PaintKit.INK_EYE, settings)
			_follows_head.append(eye)
			return eye
		if part == "Face_skin":
			settings.merge({&"face_form": _own_or(FACE_FORM, "face_form"), &"face_light": _own_or(FACE_LIGHT, "face_light"), &"face_depth": face_depth})
			if ResourceLoader.exists(_folder + "shade.png"):
				settings[&"hair_shade"] = _picture("shade")
			_face_skin = PaintKit.material(PaintKit.INK_FACE, settings)
			_follows_head.append(_face_skin)
			return _face_skin
	else:
		settings[&"picture"] = _picture("paint")
		if _has_picture("fabric"):
			settings.merge({&"fabric_map": _picture("fabric"), &"weave_amount": weave, &"weave_size": thread_size,
				&"weaves": Vector3i(red_fabric, green_fabric, blue_fabric)})
	return PaintKit.material(PaintKit.INK, settings)


## Coats, scarves and long hair hang from extra bones that swing and stay out of the legs.
func _hang_cloth(skeleton: Skeleton3D) -> void:
	var chains: Array[PackedStringArray] = []
	var hair := HairSway.new()
	hair.name = "HairSway"
	hair.each_its_own = loose_ends
	hair.solid_legs = skirt_off_legs + 0.04 if skirt_off_legs > 0.0 else 0.0 # A sash lies on top of the skirt.
	var coat := HairSway.new()
	coat.name = "CoatSway"
	coat.solid_legs = skirt_off_legs
	for bone in skeleton.get_bone_count():
		var first := skeleton.get_bone_name(bone)
		if not first.ends_with("_1"):
			continue
		if first.begins_with("hair_"): # Locks of hair swing more softly than cloth.
			hair.add_lock(skeleton, first)
			continue
		if coat_pace > 0.0 and first.begins_with("coat"):
			coat.add_cloth(skeleton, first)
			continue
		var last := first
		var count := 1
		while skeleton.find_bone(first.trim_suffix("1") + str(count + 1)) >= 0:
			count += 1
			last = first.trim_suffix("1") + str(count)
		chains.append(PackedStringArray([first, last]))
	if hair.has_locks():
		hair.pace = hair_pace
		hair.stream = hair_stream
		skeleton.add_child(hair)
	else:
		hair.free()
	if coat.has_locks():
		coat.pace = coat_pace
		coat.stream = coat_stream
		coat.calm = 0.38
		coat.hang = 0.5
		skeleton.add_child(coat)
		if loose_ends and hair.get_parent() == skeleton:
			skeleton.move_child(coat, hair.get_index()) # A sash that hangs on a skirt follows it.
	else:
		coat.free()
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
