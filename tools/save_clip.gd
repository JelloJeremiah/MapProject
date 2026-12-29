extends SceneTree
## Turns the moves written by a Blender script (see art/characters/jericho/moves/make_moves.py) into clips for one character.
## Usage: <godot> --headless --path . -s res://tools/save_clip.gd -- <moves.json> <character folder name>
## Add the word creatures for somebody in creatures/ instead.
## The file holds, for every clip, bone and frame, how far the bone is turned from rest, and where the hips are.
## Jumps go together into jumps.tres.
## A single move of its own ("move") becomes <name>.tres.
## Loops become walk.tres, stand.tres and run.tres. Habits go together into habits.tres (see scripts/habits.gd).

var _shaped: Array[Quaternion] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := "res://%s/%s/" % [args[2] if args.size() > 2 else "characters", args[1]]
	var body := (load(folder + "body.glb") as PackedScene).instantiate()
	var skeleton := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
	_find_shape(skeleton)
	var path := str(body.get_path_to(skeleton)) + ":"
	var habits := AnimationLibrary.new()
	var jumps := AnimationLibrary.new()
	var failed := 0
	for made: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(args[0])):
		var clip := _make(made, skeleton, path)
		if made["loop"] or made.get("move", false):
			failed += ResourceSaver.save(clip, folder + str(made["name"]).to_snake_case() + ".tres")
		elif made.get("jump", false):
			jumps.add_animation(made["name"], clip)
		else:
			habits.add_animation(made["name"], clip)
	if not habits.get_animation_list().is_empty():
		failed += ResourceSaver.save(habits, folder + "habits.tres")
	if not jumps.get_animation_list().is_empty():
		failed += ResourceSaver.save(jumps, folder + "jumps.tres")
	print("Saved with %d errors: %d habits" % [failed, habits.get_animation_list().size()])
	body.free()
	quit(failed)


func _make(made: Dictionary, skeleton: Skeleton3D, path: String) -> Animation:
	var bones: Dictionary = made["bones"]
	var frames: int = (made["hips"] as Array).size()
	var clip := Animation.new()
	clip.resource_name = made["name"]
	clip.length = made["length"]
	if made["loop"]:
		clip.loop_mode = Animation.LOOP_LINEAR
		clip.set_meta(&"speed", made["speed"]) # The ground speed at which the feet do not slide.
	else:
		clip.set_meta(&"added", PackedStringArray(made["added"])) # These bones turn on top of what they were doing.
		for setting: String in made["settings"]:
			clip.set_meta(setting, made["settings"][setting])
	for bone: String in bones:
		var added: bool = not made["loop"] and bone in made["added"]
		if not made["loop"] and not added and not bone in made["whole"]:
			continue
		var index := skeleton.find_bone(bone)
		var parent := skeleton.get_bone_parent(index)
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, path + bone)
		var last := Quaternion.IDENTITY
		for frame in frames:
			var turned := _turned(bones[bone][frame]) * _shaped[index]
			if parent >= 0:
				turned = (_turned(bones[skeleton.get_bone_name(parent)][frame]) * _shaped[parent]).inverse() * turned
			if added:
				turned = _local(made["base"], bone, skeleton).inverse() * turned
			if frame > 0 and last.dot(turned) < 0.0:
				turned = -turned
			last = turned
			clip.rotation_track_insert_key(track, clip.length * frame / (frames - 1), turned.normalized())
	if not made["loop"] and not made["hips_too"]:
		clip.optimize(0.002, 0.004)
		return clip
	# The game stretches hip heights to fit each character, so undo that here.
	var hips := skeleton.find_bone("pelvis")
	var fit := skeleton.get_bone_global_rest(hips).origin.y / InkCharacter.SHARED_HIPS
	var root := skeleton.get_bone_global_rest(skeleton.get_bone_parent(hips)).affine_inverse()
	var moving := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(moving, path + "pelvis")
	for frame in frames:
		var place: Array = made["hips"][frame]
		clip.position_track_insert_key(moving, clip.length * frame / (frames - 1), root * Vector3(place[0], place[2], -place[1]) / fit)
	if not made["loop"] and not made.get("jump", false):
		clip.optimize(0.002, 0.004)
	return clip


## How a bone is turned from its parent, given how far both are turned from rest.
func _local(pose: Dictionary, bone: String, skeleton: Skeleton3D) -> Quaternion:
	var index := skeleton.find_bone(bone)
	var parent := skeleton.get_bone_parent(index)
	return ((_turned(pose[skeleton.get_bone_name(parent)]) * _shaped[parent]).inverse() * _turned(pose[bone]) * _shaped[index]).normalized()


## Blender's up is Z and Godot's is Y.
func _turned(from: Array) -> Quaternion:
	return Quaternion(from[1], from[3], -from[2], from[0]).normalized()


## The pose the body was shaped in, which is what Blender shows as its rest. The game's own rest has the arms straight out.
func _find_shape(skeleton: Skeleton3D) -> void:
	for bone in skeleton.get_bone_count():
		_shaped.append(skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion())
	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if part.skin == null:
			continue
		for bind in part.skin.get_bind_count():
			var bone := part.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(part.skin.get_bind_name(bind))
			_shaped[bone] = part.skin.get_bind_pose(bind).affine_inverse().basis.get_rotation_quaternion()
