extends SceneTree
## Checks the guns: summon, switch, aim, walk while aiming, put away. Exit code 0 = pass.
## Usage: --headless --fixed-fps 60 -s res://tests/gun_test.gd
## In a window and with `-- pictures`, it also saves test_output/small/guns.jpg. Add `moving` for only walking, running and jumping (guns_moving.jpg).

var _failed: int = 0
var _main: Node
var _player: Player
var _skeleton: Skeleton3D
var _shots: Array[Image] = []
var _camera: Camera3D
var _pictures: bool = "pictures" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run()


func _check(what: String, good: bool) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	_failed += int(not good)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
	await process_frame


func _run() -> void:
	await process_frame
	if _pictures:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 800)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player = _main.get_node("Player")
	var follow := _main.get_node("FollowCamera") as FollowCamera
	_main.get_node("Atmosphere").call("set_quality", 2)
	_main.get_node("Atmosphere").call("set_weather", 0, true)
	_main.get_node("Atmosphere").call("set_mood", 1, true)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	root.add_child(_camera)
	await _frames(30)
	Input.action_press(&"summon_gun")
	await _frames(3)
	Input.action_release(&"summon_gun")
	Input.action_press(&"aim")
	await _frames(20)
	_check("someone without guns cannot aim", not _player.is_aiming() and not _player.model().gun_out())
	Input.action_release(&"aim")
	_main.call("change_character", "Jericho")
	var model := _player.model()
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for bone: String in ["hand_l", "hand_r", "upperarm_r", "spine_03"]:
		var spot := BoneAttachment3D.new()
		spot.name = "Test_" + bone
		_skeleton.add_child(spot)
		spot.bone_name = bone
	await _frames(40)
	_check("nothing in the hand at first", not model.gun_out())
	await _tap(&"summon_gun")
	if "moving" in OS.get_cmdline_user_args():
		await _frames(225)
		await _moving()
		if _pictures:
			_save("guns_moving")
		quit(1 if _failed > 0 else 0)
		return
	_check("it starts as dust", model.gun_out() and _gun().built < 0.1)
	for part: float in [0.11, 0.17, 0.30, 0.40, 0.48, 0.55, 0.65, 0.75]:
		while _gun().built < part:
			await _frames(1)
		await _shoot(Vector3(-0.75, 0.15, -1.0), 1.35, "hand_r")
		if part == 0.55:
			await _shoot(Vector3(-1.0, 0.1, -0.15), 1.9, "spine_03")
	await _frames(110)
	var barrel := _player.model().global_basis.orthonormalized().inverse() * -_gun().global_basis.z.normalized()
	_check("it points ahead (%.2f)" % barrel.z, barrel.z < -0.3)
	_check("it comes together", _gun().built == 1.0)
	_check("F summons the gun", model.gun_out() and _gun() != null and _gun().is_visible_in_tree())
	var first := _gun().model.resource_path
	var muzzle := _gun().global_transform * Vector3(0.0, 0.05, -0.62)
	_check("the barrel stays off the ground (%.2f m)" % (muzzle.y - _player.global_position.y), muzzle.y - _player.global_position.y > 0.15)
	await _shoot(Vector3(0.7, 0.05, -1.0), 2.6, "spine_02")
	await _shoot(Vector3(1.0, 0.2, -0.35), 0.85, "hand_r")
	await _tap(&"switch_gun")
	await _frames(225)
	_check("Q switches guns", model.gun_out() and _gun().model.resource_path != first)
	await _shoot(Vector3(1.0, 0.05, -0.5), 2.6, "spine_02")
	await _walk(&"move_forward", 70)
	await _shoot(Vector3(1.0, 0.1, -0.3), 2.8, "spine_02")
	Input.action_release(&"move_forward")
	await _tap(&"switch_gun")
	for tilt: float in [-8.0, 25.0, -40.0]:
		follow.rotation_degrees.x = tilt
		Input.action_press(&"aim")
		await _frames(70)
		_check_aim("aiming at %.0f degrees" % tilt)
		if tilt == -8.0:
			await _shoot(Vector3.ZERO, 0.0, "")
			await _shoot(Vector3(0.9, 0.05, -1.0), 2.3, "spine_03")
			await _shoot(Vector3(-1.0, 0.15, -0.5), 0.9, "hand_l")
			await _shoot(Vector3(1.0, 0.25, 0.1), 0.8, "hand_r")
			await _tap(&"switch_gun")
			await _frames(225)
			_check_aim("aiming the other gun")
			await _shoot(Vector3(1.0, 0.05, 0.0), 2.3, "spine_03")
			await _shoot(Vector3(-1.0, -0.1, -0.5), 1.2, "hand_l")
			await _tap(&"switch_gun")
		else:
			await _shoot(Vector3(1.0, 0.05, -0.2), 2.6, "spine_03")
	follow.rotation_degrees.x = -8.0
	for way: StringName in [&"move_forward", &"move_right", &"move_left", &"move_back"]:
		await _walk(way, 80)
		var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
		_check_aim("aiming while walking, %s (%.1f m/s)" % [way, speed])
		if way != &"move_forward":
			await _shoot(Vector3(0.7, 0.1, -1.0), 3.2, "spine_01")
		Input.action_release(way)
		await _frames(20)
	Input.action_release(&"aim")
	await _frames(40)
	_check("letting go lowers it again", model.gun_out() and model.aimed() == 0.0)
	await _moving()
	await _tap(&"summon_gun")
	await _frames(18)
	await _shoot(Vector3(-0.1, 0.12, -1.0), 1.9, "spine_03")
	await _frames(60)
	_check("F puts it away", not model.gun_out() and _gun() == null)
	_main.call("change_character", "Ranger")
	await _frames(10)
	_check("changing character is fine", not _player.model().gun_out())
	if _pictures:
		_save("guns")
	quit(1 if _failed > 0 else 0)


## Running, jumping and walking with the gun lowered.
func _moving() -> void:
	await _walk(&"move_forward", 10)
	Input.action_press(&"run")
	await _frames(80)
	_check("the arm swings with the steps (%.0f cm)" % (100.0 * await _arm_swing()), _swung > 0.08)
	for step in 6:
		await _shoot(Vector3(1.0, 0.1, -0.25) if step < 3 else Vector3(0.5, 0.1, -1.0), 2.9, "spine_02")
		await _frames(7)
	_player.request_jump()
	for step in 6:
		await _frames(7)
		await _shoot(Vector3(1.0, 0.05, -0.3), 3.6, "spine_01")
	await _frames(30)
	Input.action_release(&"run")
	await _frames(60)
	for step in 6:
		await _shoot(Vector3(1.0, 0.1, -0.25) if step < 3 else Vector3(-0.3, 0.1, 1.0), 2.9, "spine_02")
		await _frames(10)
	Input.action_release(&"move_forward")


var _swung: float = 0.0


## How far the hand travels forward and back beside the body, in metres.
func _arm_swing() -> float:
	var least := INF
	var most := -INF
	for frame in 60:
		await _frames(1)
		var ahead := (_player.model().global_transform.affine_inverse() * _place_of("hand_r")).z
		least = minf(least, ahead)
		most = maxf(most, ahead)
	_swung = most - least
	return _swung


func _gun() -> Gun:
	var found := _player.model().find_children("*", "Gun", true, false)
	return found[-1] if not found.is_empty() else null


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _walk(action: StringName, count: int) -> void:
	Input.action_press(action)
	await _frames(count)


func _check_aim(what: String) -> void:
	var gun := _gun().global_transform
	var toward := (_player.aim_point - gun.origin).normalized()
	var off := rad_to_deg((-gun.basis.z.normalized()).angle_to(toward))
	var reach := _place_of("hand_r").distance_to(_place_of("upperarm_r"))
	_check("%s: points %.1f degrees off, arm stretched %.0f cm" % [what, off, reach * 100.0], off < 4.0 and reach > 0.36)


## Where a bone is with every pose applied: the skeleton itself only shows that while it is being posed.
func _place_of(bone: String) -> Vector3:
	var spot := _skeleton.get_node_or_null("Test_" + bone) as BoneAttachment3D
	return spot.global_position if spot != null else (_skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))).origin


## Looks at a bone from a direction in the character's own space. No distance means the view the player has.
func _shoot(way: Vector3, far: float, bone: String) -> void:
	if not _pictures:
		return
	if far > 0.0:
		var at := _place_of(bone)
		_camera.global_position = at + _player.model().global_basis.orthonormalized() * way.normalized() * far
		_camera.look_at(at)
		_camera.make_current()
	else:
		(_main.get_node("FollowCamera/Camera") as Camera3D).make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.save_jpg("res://test_output/gun_%02d.jpg" % _shots.size(), 0.92)
	picture.resize(640, 400, Image.INTERPOLATE_LANCZOS)
	_shots.append(picture)


func _save(title: String) -> void:
	var sheet := Image.create(1920, 400 * ceili(_shots.size() / 3.0), false, Image.FORMAT_RGB8)
	for index in _shots.size():
		sheet.blit_rect(_shots[index], Rect2i(0, 0, 640, 400), Vector2i(index % 3 * 640, index / 3 * 400))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/%s.jpg" % title, 0.9)
