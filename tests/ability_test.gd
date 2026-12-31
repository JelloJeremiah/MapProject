extends SceneTree
## What Yuna's battle form can do: sword in both hands, build-up to full speed, running on water, two jumps. Exit code 0 = pass.
## Usage: <godot> --headless --path . --fixed-fps 60 --quit-after 20000 -s res://tests/ability_test.gd -- land
## The parts `land` and `water` can run side by side.
## Pictures (test_output/small/abilities_land.jpg): <godot> --path . --fixed-fps 60 -s res://tests/ability_test.gd -- land pictures

const WHO: String = "Yuna Battle"
const TILE: int = 640

var _failed: int = 0
var _player: Player
var _main: Node
var _eye: Camera3D
var _sheet: Image
var _shots: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var pictures := "pictures" in OS.get_cmdline_user_args()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(30)
	_player = _main.get_node("Player") as Player
	_main.call("change_character", WHO)
	_main.set_physics_process(false) # This test holds the reins, not the keyboard.
	if pictures:
		_start_pictures()
	await _frames(60)
	if not "water" in OS.get_cmdline_user_args():
		await _test_sword("standing")
		await _test_sprint()
		await _test_jumps()
	if not "land" in OS.get_cmdline_user_args():
		await _main.call("change_map", "Tarnholm")
		await _frames(60)
		await _test_water()
	if pictures:
		DirAccess.make_dir_recursive_absolute("res://test_output/small")
		_sheet.save_jpg("res://test_output/small/abilities_%s.jpg" % ("water" if "water" in OS.get_cmdline_user_args() else "land"), 0.9)
	print("PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))


func _check(what: String, fine: bool) -> void:
	print("PASS  " if fine else "FAIL  ", what)
	if not fine:
		_failed += 1


## Both palms must lie on the line of the grip.
func _test_sword(doing: String) -> void:
	var bones := _player.model().bones()
	var worst := 0.0
	for frame in 40:
		await bones.skeleton_updated
		var right := _palm(bones, "r")
		var left := _palm(bones, "l")
		worst = maxf(worst, absf(right.distance_to(left) - BladePose.APART))
	_check("both hands hold the sword when %s (off by %.1f cm)" % [doing, worst * 100.0], worst < 0.03)
	await _picture(Vector3(0.9, 0.2, -2.4))
	await _picture(Vector3(1.4, 0.3, 2.0))


func _palm(bones: Skeleton3D, side: String) -> Vector3:
	var hand := bones.get_bone_global_pose(bones.find_bone("hand_" + side))
	var rest := bones.get_bone_global_rest(bones.find_bone("hand_" + side))
	var out := 1.0 if side == "l" else -1.0
	return hand * (rest.basis.inverse() * Vector3(out * BladePose.IN_HAND.x, -BladePose.IN_HAND.y, 0.0))


func _pace() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _test_sprint() -> void:
	var full := _player.running_speed()
	_player.place_at(_player.spawn_position)
	await _frames(20)
	_player.wants_run = true
	_player.move_direction = Vector3.FORWARD
	var took := 0
	while _pace() < full * 0.97 and took < 200:
		await physics_frame
		took += 1
		if took == 25:
			await _picture(Vector3(3.0, 0.2, 0.0))
	_check("full speed of %.1f m/s after %.2f s" % [full, took / 60.0], took > 48 and took < 72)
	var bones := _player.model().bones()
	await _frames(3)
	await _picture(Vector3(1.8, 0.5, 2.6))
	await _frames(8)
	await _picture(Vector3(3.2, 0.2, 0.0))
	await _frames(9)
	await _picture(Vector3(1.0, 0.1, -3.0))
	await bones.skeleton_updated # Only then does it hold the finished pose.
	var hips := _player.model().global_transform.affine_inverse() * bones.global_transform * bones.get_bone_global_pose(bones.find_bone("pelvis")).origin
	var neck := _player.model().global_transform.affine_inverse() * bones.global_transform * bones.get_bone_global_pose(bones.find_bone("neck_01")).origin
	var lean := rad_to_deg(atan2(hips.z - neck.z, neck.y - hips.y))
	_check("she leans forward (%.0f degrees)" % lean, lean > 25.0 and lean < 60.0)
	await _test_sword("running")
	_stop()
	await _frames(60)


func _stop() -> void:
	_player.wants_run = false
	_player.move_direction = Vector3.ZERO


func _test_jumps() -> void:
	_player.place_at(_player.spawn_position)
	await _frames(40)
	var model := _player.model()
	var top := await _jump(false)
	_check("first jump is low (%.2f m)" % top, absf(top - model.own_jump_height) < 0.2)
	top = await _jump(true)
	_check("the second goes on from there, and there is no third (%.2f m)" % top, top > model.own_jump_height + 0.8 and top < model.own_jump_height + model.air_jump_height + 0.15)


func _jump(twice: bool) -> float:
	var ground := _player.global_position.y
	var top := ground
	_player.request_jump()
	for frame in 110:
		await physics_frame
		top = maxf(top, _player.global_position.y)
		if twice and frame in [18, 34]: # The last must do nothing.
			_player.request_jump()
		if twice and frame == 22:
			_check("the second jump has a move of its own", _player.model().current_state() == &"jump_again")
		if twice and frame in [26, 40]:
			await _picture(Vector3(2.2, 0.3, 2.6))
	_check("she lands", _player.is_on_floor())
	return top - ground


## From the shore straight out, a jump on the way, then letting go.
func _test_water() -> void:
	var land := _player.land
	var lake := land.lake
	var from := Vector2.INF
	var out := Vector2.ZERO
	for tries in 4000: # A shore with 45 m of open water in front of it.
		var spot := Vector2.from_angle(tries * 2.4) * sqrt(tries / 4000.0) * land.size_x * 0.5
		var away := lake.from_shore(spot.x, spot.y)
		if away < 3.0 or away > 6.0 or not land.can_stand(spot.x, spot.y):
			continue
		for turn in 16:
			var way := Vector2.from_angle(turn * TAU / 16.0)
			if range(9, 50, 2).all(func(far: int) -> bool:
					var there := spot + way * far
					return lake.from_shore(there.x, there.y) < 3.0 - far * 0.55 and land.edge_distance(there.x, there.y) < 0.85) and _is_free(land.ground(spot), way):
				from = spot
				out = way
				break
		if from != Vector2.INF:
			break
	_check("there is a shore to start from", from != Vector2.INF)
	if from == Vector2.INF:
		return
	_player.place_at(land.ground(from) + Vector3.UP * 0.3)
	await _frames(30)
	_player.wants_run = true
	_player.move_direction = Vector3(out.x, 0.0, out.y)
	await _frames(100)
	var lowest := INF
	var highest := -INF
	for frame in 60:
		await physics_frame
		lowest = minf(lowest, _player.global_position.y - lake.level)
		highest = maxf(highest, _player.global_position.y - lake.level)
		if frame in [20, 45]:
			await _picture(Vector3(2.6, 0.6, 2.4) if frame == 20 else Vector3(3.4, 0.2, -0.6))
	var deep := lake.level - land.height_at(_player.global_position.x, _player.global_position.z)
	_check("she runs on deep water (%.1f m deep, feet from %.2f to %.2f m)" % [deep, lowest, highest], deep > 1.4 and lowest > -0.15 and highest < 0.1 and _player.is_grounded())
	_player.request_jump()
	await _frames(20)
	_check("she can jump off it", _player.global_position.y > lake.level + 0.5)
	for frame in 40:
		await physics_frame
		if _player.get_slide_collision_count() > 0:
			print("  met ", _player.get_slide_collision(0).get_collider(), " ", _player.global_position - Vector3.UP * lake.level)
	_check("and lands on it again (%.2f m, %.1f m/s)" % [_player.global_position.y - lake.level, _pace()], absf(_player.global_position.y - lake.level) < 0.2 and not _player.swimming)
	_stop()
	await _frames(150)
	_check("she sinks in when she stops, and swims", _player.swimming)


func _is_free(ground: Vector3, way: Vector2) -> bool:
	var ahead := Vector3(way.x, 0.0, way.y) * 48.0
	for up: float in [0.9, 1.6]:
		if not _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ground + Vector3.UP * up, ground + Vector3.UP * up + ahead, 1)).is_empty():
			return false
	return true


func _start_pictures() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(900, 900)
	(_main.get_node("Hud") as CanvasLayer).hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var air := _main.get_node("Atmosphere") as Atmosphere
	air.set_quality(2)
	air.set_weather(0, true)
	air.set_mood(1, true)
	_eye = Camera3D.new()
	_eye.fov = 42.0
	root.add_child(_eye)
	_eye.make_current()
	_sheet = Image.create(TILE * 4, TILE * 4, false, Image.FORMAT_RGB8)


## From a place seen from the character, who faces -Z.
func _picture(from: Vector3) -> void:
	if _eye == null or _shots >= 16:
		return
	paused = true
	var middle := _player.global_position + Vector3.UP * 0.95
	_eye.global_position = middle + _player.model().global_basis.orthonormalized() * from
	_eye.look_at(middle)
	for wait in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(TILE, TILE, Image.INTERPOLATE_LANCZOS)
	_sheet.blit_rect(picture, Rect2i(0, 0, TILE, TILE), Vector2i(_shots % 4, _shots / 4) * TILE)
	_shots += 1
	paused = false


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
