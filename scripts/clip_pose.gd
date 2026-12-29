class_name ClipPose
extends SkeletonModifier3D
## Lays one clip for the whole body over whatever a character is doing. Whoever owns it sets the time and the weight,
## so a clip can also run backward, or on two bodies at once. The clips come from tools/save_clip.gd.

var clip: Animation
var time: float = 0.0
var weight: float = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	if clip == null or weight <= 0.0:
		return
	var skeleton := get_skeleton()
	for track in clip.get_track_count():
		var bone := skeleton.find_bone(clip.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		if clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
			var place := clip.position_track_interpolate(track, time) * skeleton.motion_scale
			skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone).lerp(place, weight))
		else:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(clip.rotation_track_interpolate(track, time), weight))
