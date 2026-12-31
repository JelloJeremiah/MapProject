extends SceneTree
## Rows, sails and swims on a map with a lake, without a window. Exit code 0 = pass. About 20 seconds.
## Usage: <godot> --headless --path . --fixed-fps 60 --quit-after 20000 -s res://tests/boat_test.gd -- tarnholm

var _failed: int = 0
var _main: Node
var _player: Player


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	var title: String = given[0] if not given.is_empty() else "tarnholm"
	await process_frame
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var first := _main.get_node("Map")
	var place := first.get_index()
	_main.remove_child(first) # The game would build the valley first, which takes a while.
	first.free()
	var map := (load("res://maps/%s/%s.tscn" % [title, title]) as PackedScene).instantiate() as GameMap
	map.name = "Map"
	_main.add_child(map)
	_main.move_child(map, place)
	root.add_child(_main)
	await _frames(20)
	_player = _main.get_node("Player") as Player
	_main.set_physics_process(false) # So that nothing reads the keyboard.
	var level := map.terrain.lake.level
	var boats: Array[Boat] = []
	for one in map.find_children("*", "CharacterBody3D", true, false):
		if one is Boat:
			boats.append(one)
	_check("there are boats", not boats.is_empty())
	for rig: Boat.Rig in [Boat.Rig.OARS, Boat.Rig.SAIL]:
		var able := boats.filter(func(one: Boat) -> bool: return one.rig == rig)
		if able.is_empty():
			continue
		var what: String = ["rowboat", "sailboat"][rig]
		var run_aground := 0
		var pace := 0.0
		for boat: Boat in able.slice(0, 3):
			await _board(boat)
			_check("%s: somebody can get in" % what, boat.state == Boat.State.UNDER_WAY and _player.vehicle == boat)
			# From open water, so that the way is free.
			boat.global_position = Vector3(-150.0, level, -70.0)
			boat.rotation.y = 0.4
			_player.drive_input = Vector2(0.0, 1.0)
			_player.wants_run = true
			await _frames(480)
			pace = maxf(pace, boat.forward_speed)
			_player.drive_input = Vector2(0.5, 1.0)
			for turn in 6: # Wherever it goes, it never leaves the water or the map.
				await _frames(150)
				var at := boat.global_position
				if map.terrain.height_at(at.x, at.z) > level - 0.1 or map.terrain.edge_distance(at.x, at.z) > 1.0:
					run_aground += 1
			_player.wants_run = false
			_player.drive_input = Vector2.ZERO
			await _leave(boat)
			var out := _player.global_position
			_check("%s: getting out means swimming, or standing where there is ground (%.0f, %.0f)" % [what, out.x, out.z],
				_player.vehicle == null and (_player.swimming or (_player.is_on_floor() and level - out.y < Player.SWIM_FROM)))
		_check("%s: keeps a good pace (%.1f m/s)" % [what, pace], pace > (3.0 if rig == Boat.Rig.OARS else 6.0))
		_check("%s: never runs onto land" % what, run_aground == 0)
	# Beside a pier, people step out onto it.
	var pier := map.find_children("Pier*", "MapPier", true, false)[0] as MapPier
	var boat := boats[0]
	await _board(boat)
	boat.global_position = pier.global_transform * Vector3(-3.0, 0.0, -38.0)
	boat.global_position.y = level
	boat.rotation.y = pier.rotation.y
	await _frames(30)
	await _leave(boat)
	await _frames(30)
	_check("getting out beside a pier (%.2f m above the water)" % (_player.global_position.y - level), not _player.swimming and _player.is_on_floor() and _player.global_position.y > level + 0.5)
	# Off the pier, into the water, and up again.
	_player.place_at(pier.global_transform * Vector3(4.6, 1.0, -44.0))
	await _frames(150)
	_check("deep water makes people swim", _player.swimming)
	var wave := level + MapLake.swell_under(map.terrain, _player.global_position) # Swimmers ride the waves.
	_check("a swimmer floats (%.2f m deep)" % (wave - _player.global_position.y), absf(wave - _player.global_position.y - Player.FLOAT_DEPTH) < 0.15)
	_player.move_direction = -pier.global_basis.x
	await _frames(160)
	_player.request_jump()
	await _frames(70)
	_player.move_direction = Vector3.ZERO
	await _frames(30)
	_check("a swimmer can climb onto a pier (%s)" % (pier.global_transform.affine_inverse() * _player.global_position), _player.is_on_floor() and _player.global_position.y > level + 0.5)
	# Toward the shore.
	_player.place_at(Vector3(pier.global_position.x + 14.0, level - 1.0, 10.0))
	_player.move_direction = Vector3.BACK
	_player.wants_run = true
	await _frames(720)
	_check("a swimmer can walk ashore", not _player.swimming and _player.global_position.y > level)
	print("Boats and swimming: %s" % ("all good" if _failed == 0 else "%d failed" % _failed))
	await _mirror()
	quit(mini(_failed, 1))


func _board(boat: Boat) -> void:
	_player.place_at(boat.global_position + Vector3.UP)
	boat.interact(_player)
	await _frames(80)


func _leave(boat: Boat) -> void:
	for wait in 60:
		if absf(boat.forward_speed) < 2.0:
			break
		_player.wants_brake = true
		await _frames(10)
	_player.wants_brake = false
	boat.interact(_player)
	await _frames(100)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(what: String, passed: bool) -> void:
	print("PASS  " if passed else "FAIL  ", what)
	if not passed:
		_failed += 1


## The mirror must be awake whenever water is in the picture, or reflections snap on and off as one looks around.
func _mirror() -> void:
	var mirror := root.find_children("Mirror", "WaterMirror", true, false)[0] as WaterMirror
	mirror.set_mirror(0.4, 1.0)
	var lake := SoundKit.stage.map.terrain.lake
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.make_current()
	var asleep := 0
	var looked := 0
	for place: Vector2 in [Vector2(20.0, 20.0), Vector2(96.0, -20.0), Vector2(-60.0, -90.0)]:
		for turn in 12:
			for tilt: float in [-85.0, -60.0, -40.0, -20.0, -8.0]:
				eye.global_position = Vector3(place.x, lake.level + 4.0, place.y)
				eye.rotation_degrees = Vector3(tilt, turn * 30.0, 0.0)
				await process_frame
				await process_frame
				var way := -eye.global_basis.z
				var hit := eye.global_position + way * (4.0 / -way.y)
				if lake.from_shore(hit.x, hit.z) < 0.0:
					looked += 1
					asleep += int(mirror.render_target_update_mode != SubViewport.UPDATE_ALWAYS)
	_check("the mirror is awake in all %d views of water (asleep in %d)" % [looked, asleep], looked > 40 and asleep == 0)
	eye.queue_free()
