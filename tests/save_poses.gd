extends SceneTree
## Saves how a character's bones really stand in the game, so an outfit can be tried in those poses in Blender (make.py poses).
## Usage: --headless --path . --fixed-fps 60 -s res://tests/save_poses.gd -- Beatrice. Writes art/characters/<name>/poses.json.
func _initialize() -> void: _run()

func _run() -> void:
	var who := " ".join(OS.get_cmdline_user_args())
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.call("change_character", who)
	if main.get("_character") != who:
		print("No character called '%s'" % who)
		quit(1)
		return
	for i in 90: await process_frame
	var model: Node = main.get_node("Player/Model")
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var skin: Skin = null
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin != null and (skin == null or mesh.skin.get_bind_count() > skin.get_bind_count()): skin = mesh.skin
	var poses := {}
	# Name, keys held, and how many frames after which to look.
	for want: Array in [["stand", [], [1]], ["walk", [&"move_forward"], [90, 16]], ["run", [&"move_forward", &"run"], [100, 9, 9, 9]]]:
		for key: StringName in want[1]: Input.action_press(key)
		for i in (want[2] as Array).size():
			for f: int in want[2][i]: await process_frame
			var bones := {}
			for b in skin.get_bind_count():
				var bone := skin.get_bind_bone(b)
				if bone < 0: bone = skeleton.find_bone(skin.get_bind_name(b))
				var t := skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(b)
				bones[skeleton.get_bone_name(bone)] = [t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z]
			poses["%s_%d" % [want[0], i]] = bones
		for key: StringName in want[1]: Input.action_release(key)
	var file := FileAccess.open("res://art/characters/%s/poses.json" % who.to_snake_case(), FileAccess.WRITE)
	file.store_string(JSON.stringify(poses))
	print("saved ", poses.keys())
	quit()
