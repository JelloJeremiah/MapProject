extends SceneTree
## Measures how smoothly a character's hair swings while walking and running: how far it sways, and how much it trembles.
## Usage: <godot> --headless --path . --fixed-fps 144 -s res://tests/sway_test.gd -- Beatrice
## Try --fixed-fps 60 and 144: she moves 60 times a second, and a fast monitor draws more often than that.
## Exit code 0 = smooth.
const MOST_TREMBLE := 1.0 ## In millimetres.

var _places: Array[PackedVector3Array] = []
var _tips := PackedInt32Array()
var _skeleton: Skeleton3D
var _recording := false


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var words := OS.get_cmdline_user_args()
	main.call("change_character", words[0])
	await create_timer(1.0).timeout
	_skeleton = main.get_node("Player/Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var swinger: SkeletonModifier3D = _skeleton.get_node("HairSway")
	for bone in _skeleton.get_bone_count():
		if _skeleton.get_bone_name(bone).begins_with("hair_tail") and _skeleton.get_bone_name(bone).ends_with("_4"):
			_tips.append(bone)
			_places.append(PackedVector3Array())
	swinger.modification_processed.connect(_record)
	var smooth := true
	for run: bool in [false, true]:
		Input.action_press(&"move_forward")
		if run:
			Input.action_press(&"run")
		await create_timer(1.5).timeout
		for places in _places:
			places.clear()
		_recording = true
		var frames := Engine.get_process_frames()
		await create_timer(3.0).timeout
		_recording = false
		frames = Engine.get_process_frames() - frames
		var worst := 0.0
		var sway := 0.0
		for places in _places:
			var reach := maxi(1, roundi(frames / 3.0 * 0.05)) # Anything faster than about a tenth of a second is trembling.
			var sum := 0.0
			var box := AABB(places[0], Vector3.ZERO)
			for i in range(reach, places.size() - reach):
				var middle := Vector3.ZERO
				for k in range(-reach, reach + 1):
					middle += places[i + k]
				sum += (places[i] - middle / (reach * 2 + 1)).length_squared()
				box = box.expand(places[i])
			worst = maxf(worst, sqrt(sum / (places.size() - reach * 2)) * 1000.0)
			sway = maxf(sway, box.size.length() * 100.0)
		print("%s: sways %.1f cm, trembles %.2f mm" % ["running" if run else "walking", sway, worst])
		smooth = smooth and worst < MOST_TREMBLE
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	quit(0 if smooth else 1)


func _record() -> void:
	if _recording:
		var head := _skeleton.get_bone_global_pose(_skeleton.find_bone("Head")).affine_inverse()
		for i in _tips.size():
			_places[i].append(head * _skeleton.get_bone_global_pose(_tips[i]).origin)
