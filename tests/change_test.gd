extends SceneTree
## Changing form and back, also hurried, interrupted and in odd moments. Exit code 0 = pass.
## Usage: <godot> --headless --path . --fixed-fps 60 --quit-after 9000 -s res://tests/change_test.gd

const Places := preload("res://tests/places.gd")
var _failed: int = 0


func _initialize() -> void:
	_run()


func _check(fine: bool, what: String) -> void:
	if not fine:
		_failed += 1
		print("FAILED: ", what)


func _run() -> void:
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Places.open(main)
	await _frames(60)
	var player := main.get_node("Player") as Player
	var camera := main.get_node("FollowCamera") as FollowCamera
	main.call("change_character", "Yuna")
	await _frames(60)
	var turned := camera.rotation
	player.change_form()
	_check(player.suit() != null, "Yuna can change")
	var start := player.global_position
	player.move_direction = Vector3.FORWARD
	await _frames(200)
	player.move_direction = Vector3.ZERO
	_check(player.global_position.distance_to(start) < 0.1, "she stays put meanwhile")
	await _until_done(player)
	_whole(player, main, "yuna", "Yuna Battle")
	await _frames(5)
	_check(camera.rotation.distance_to(turned) < 0.02, "the view comes back")
	_check((player.model().bones().get_node("Sword") as Node3D).transform.is_equal_approx(Transform3D.IDENTITY), "the sword is in her hand")
	player.change_form()
	await _frames(20)
	player.change_form() # Hurried.
	var waited := await _until_done(player)
	_check(waited < 170, "pressing again hurries (%d frames)" % waited)
	_whole(player, main, "yuna_battle", "Yuna")
	player.change_form()
	await _frames(150)
	main.call("change_character", "Ranger") # In the middle of it.
	await _frames(10)
	_whole(player, main, "", "Ranger")
	_check(camera.staged == 0.0, "the view is free after an interruption")
	player.change_form()
	_check(player.suit() == null, "the ranger has no second form")
	main.call("change_character", "Yuna")
	await _frames(30)
	player.request_jump()
	await _frames(12)
	player.change_form()
	_check(player.suit() == null, "not in the air")
	await _frames(90)
	player.change_form()
	await _frames(100)
	await main.call("change_map", "Open Land") # Another place, halfway.
	await _until_done(player)
	_whole(player, main, "yuna", "Yuna Battle")
	print("PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))


func _whole(player: Player, main: Node, other: String, title: String) -> void:
	_check(player.suit() == null and player.model().other_form == other, "now %s" % title)
	_check(main.get("_character") == title, "the menu says %s, not %s" % [title, main.get("_character")])
	_check(player.find_children("*", "Skeleton3D", true, false).size() == 1, "one body as %s" % title)
	_check(player.model().visible and player.model().find_child("ClipPose", true, false) == null, "%s moves freely" % title)


func _until_done(player: Player) -> int:
	var frames := 0
	while player.suit() != null and frames < 900:
		await process_frame
		frames += 1
	_check(frames < 900, "it ends")
	return frames


func _frames(count: int) -> void:
	for step in count:
		await process_frame
