extends SceneTree
## Checks a people-shaped monster (scripts/dm/ink_creature.gd): feet that stay put, legs that stay under the skirt, and moves that play.
## Usage: --headless --fixed-fps 60 -s res://tests/ink_creature_test.gd -- sandveil. Exit code 0 is a pass. Takes a few seconds.

## Cloth nearer than this to the middle of a leg would show the leg, in metres. A thigh is 0.07 thick, and cloth bulges
## about 0.015 beyond the straight line between two strips that is measured here.
const LEG := 0.055

var _model: InkCreature
var _skeleton: Skeleton3D
var _failed: int = 0
var _nearest: float = 1.0
var _where: String = ""


func _initialize() -> void:
	_run()


func _run() -> void:
	var who := OS.get_cmdline_user_args()[0]
	await process_frame
	_model = (load("res://creatures/%s/%s.tscn" % [who, who]) as PackedScene).instantiate() as InkCreature
	root.add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton.skeleton_updated.connect(_measure_cloth) # Only then do the bones lie where they are drawn.
	await _go(0.0, 1.0)
	_check("legs stay under the cloth standing", _nearest > LEG, _nearest)
	for gait: Array in [["walking", _model.walking_speed], ["running", _model.running_speed]]:
		await _go(gait[1], 1.5)
		_nearest = 1.0
		var slid := await _go(gait[1], 3.0)
		_check("feet do not slide " + gait[0], slid < 0.15, slid)
		_check("legs stay under the cloth " + gait[0], _nearest > LEG, _nearest)
	for move: String in ["enter", "strike"]:
		_model.call(move) # Asked while still slowing down, as a DM would.
		_nearest = 1.0
		await _go(0.0, 0.9)
		_check("%s plays" % move, _playing(), 0.0)
		await _go(0.0, 4.0)
		_check("%s ends" % move, not _playing(), 0.0)
		_check("legs stay under the cloth during %s" % move, _nearest > LEG, _nearest)
	_model.strike()
	await _go(0.0, 0.5)
	await _go(_model.walking_speed, 1.0)
	_check("walking off ends an attack", not _playing(), 0.0)
	print("All passed" if _failed == 0 else "%d failed" % _failed)
	quit(_failed)


func _playing() -> bool:
	return (_model.find_children("Habits", "", true, false)[0] as Habits).busy()


## Moves it along for a while. Returns how fast a foot on the ground slides, as a share of the speed.
func _go(speed: float, seconds: float) -> float:
	var delta := 1.0 / 60.0
	var tracks: Array[Array] = [[], []]
	for frame in int(seconds * 60.0):
		await physics_frame
		_model.global_position += Vector3.FORWARD * speed * delta
		_model.animate(speed, true, delta)
		await process_frame
		for side in 2:
			var ball := _skeleton.global_transform * _bone(["ball_l", "ball_r"][side])
			tracks[side].append(ball)
	if speed <= 0.0:
		return 0.0
	var speeds: Array[float] = []
	for track in tracks:
		var low: float = (track as Array).map(func(at: Vector3) -> float: return at.y).min()
		for i in range(2, track.size() - 2):
			if track[i - 2].y < low + 0.012 and track[i].y < low + 0.012 and track[i + 2].y < low + 0.012:
				speeds.append(Vector2(track[i + 1].x - track[i - 1].x, track[i + 1].z - track[i - 1].z).length() / (2.0 * delta) / speed)
	speeds.sort()
	return speeds[speeds.size() / 2] if not speeds.is_empty() else 1.0


func _bone(title: String) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(title)).origin


## The cloth between two neighboring strips, against both thighs and shins.
func _measure_cloth() -> void:
	var strips := 0
	while _skeleton.find_bone("coat%d_1" % strips) >= 0:
		strips += 1
	for strip in strips:
		for joint: int in [2, 3]:
			var here := _bone("coat%d_%d" % [strip, joint])
			var next := _bone("coat%d_%d" % [(strip + 1) % strips, joint])
			for spot: Vector3 in [here, here.lerp(next, 0.5)]:
				for side: String in ["_l", "_r"]:
					for part: Array in [["thigh", "calf"], ["calf", "foot"]]:
						var near := Geometry3D.get_closest_point_to_segment(spot, _bone(part[0] + side), _bone(part[1] + side))
						if spot.distance_to(near) < _nearest:
							_nearest = spot.distance_to(near)
							_where = "strip %d joint %d %s%s, %s, at %s near %s" % [strip, joint, part[0], side, "on it" if spot == here else "between", spot, near]


func _check(what: String, passed: bool, value: float) -> void:
	print("%s  %s (%.3f%s)" % ["ok    " if passed else "FAILED", what, value, "" if passed else ", " + _where])
	_failed += 0 if passed else 1
