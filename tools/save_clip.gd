extends SceneTree
## Turns an animation written by a Blender script (see art/characters/jericho/walk/make_walk.py) into a clip for one character.
## Usage: <godot> --headless --path . -s res://tools/save_clip.gd -- <clip.json> <character folder name> <clip name>
## The file holds, for every bone and frame, how far it is turned from rest, and where the hips are.

var _shaped: Array[Quaternion] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var folder := "res://characters/%s/" % args[1]
	var body := (load(folder + "body.glb") as PackedScene).instantiate()
	var skeleton := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
	_find_shape(skeleton)
	var path := str(body.get_path_to(skeleton)) + ":"
	var bones: Dictionary = made["bones"]
	var frames: int = (made["hips"] as Array).size()
	var clip := Animation.new()
	clip.resource_name = args[2]
	clip.length = made["length"]
	clip.loop_mode = Animation.LOOP_LINEAR
	clip.set_meta(&"speed", made["speed"]) # The ground speed at which the feet do not slide.
	for bone: String in bones:
		if bone.contains("_leaf"):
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
			if frame > 0 and last.dot(turned) < 0.0:
				turned = -turned
			last = turned
			clip.rotation_track_insert_key(track, clip.length * frame / (frames - 1), turned.normalized())
	# The game stretches hip heights to fit each character, so undo that here.
	var hips := skeleton.find_bone("pelvis")
	var fit := skeleton.get_bone_global_rest(hips).origin.y / InkCharacter.SHARED_HIPS
	var root := skeleton.get_bone_global_rest(skeleton.get_bone_parent(hips)).affine_inverse()
	var moving := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(moving, path + "pelvis")
	for frame in frames:
		var place: Array = made["hips"][frame]
		clip.position_track_insert_key(moving, clip.length * frame / (frames - 1), root * Vector3(place[0], place[2], -place[1]) / fit)
	body.free()
	var error := ResourceSaver.save(clip, folder + args[2].to_snake_case() + ".tres")
	print("Saved " if error == OK else "FAILED ", folder, args[2].to_snake_case(), ".tres")
	quit(error)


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
