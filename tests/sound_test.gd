extends SceneTree
## Checks the sound. Nobody has to listen: it counts steps, looks for repeats and measures what comes out.
## Usage: <godot> --headless --path . -s res://tests/sound_test.gd -- steps      (exit code 0 = passed)
## Parts: steps, maps, things, mix. They can run side by side. Leave out --fixed-fps: sound needs real time.
## `mix` prints how loud each kind of place is, in decibels, and `-- mix save` keeps recordings in test_output/sound.

const Places := preload("res://tests/places.gd")
const ErrorWatch := preload("res://tests/error_watch.gd")

var _failures: int = 0
var _errors := ErrorWatch.new()
var _main: Node
var _player: Player
var _sound: Soundscape
var _air: Atmosphere


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	Places.open(_main)
	await _wait(1.0)
	_player = _main.get_node("Player")
	_sound = _main.get_node("Soundscape")
	_air = _main.get_node("Atmosphere")
	_main.set_physics_process(false) # Nobody's keyboard.
	_air.set_weather(0, true)
	_air.set_mood(1, true)
	for part: String in ["steps", "maps", "things", "mix"]:
		if words.is_empty() or words.has(part):
			print("--- ", part)
			await call("_test_" + part)
	var found := _errors.take()
	_check("no errors along the way" + ("" if found.is_empty() else ": " + "; ".join(found.slice(0, 5))), found.is_empty())
	print("RESULT: ", "all passed" if _failures == 0 else "%d failed" % _failures)
	_main.queue_free()
	await process_frame
	OS.remove_logger(_errors)
	quit(mini(_failures, 1))


func _test_steps() -> void:
	for title: String in _main.call("find_characters"):
		_main.call("change_character", title)
		var model := _player.model()
		var steps := model.get_node("Sounds") as BodySounds
		for run: bool in [false, true]:
			_player.place_at((_main.get("_map") as GameMap).get_node("SpawnPoint").global_position)
			_player.wants_run = run
			_player.move_direction = Vector3.FORWARD
			await _wait(1.0)
			var before := steps.steps
			var from := _player.global_position
			await _wait(4.0)
			var count := steps.steps - before
			var length := _player.global_position.distance_to(from) / maxf(count, 1.0)
			_check("%s %s: %d steps in 4 seconds, %.2f m each, on %s" % [title, "runs" if run else "walks", count, length, steps.last_footing],
					count >= 5 and count <= 19.0 * maxf(1.0, _player.running_speed() / 7.2) and length > 0.35 and length < 2.8)
			_player.move_direction = Vector3.ZERO
		await _wait(0.8)
		var standing := steps.steps
		await _wait(1.5)
		_check("%s is silent while standing" % title, steps.steps == standing)
	var folder := "steps/grass_walk"
	var last := -1
	var twice := 0
	var heard := {}
	for index in 200:
		var pick := SoundKit.bag(folder).draw()
		twice += 1 if pick == last else 0
		heard[pick] = heard.get(pick, 0) + 1
		last = pick
	_check("no step sound comes twice in a row, and all are used evenly", twice == 0 and heard.size() == SoundKit.bag(folder).versions.size() and heard.values().max() - heard.values().min() <= 2)


func _test_maps() -> void:
	for title: String in _main.call("find_maps"):
		_air.set_weather(0, true)
		await _main.call("change_map", title)
		await _wait(3.6)
		print("   ", title, ": ", _playing())
		_check("%s: something is heard" % title, not _playing().is_empty())
		_check("%s: the start is on %s" % [title, _sound.footing(_player.global_position, _player)], SoundKit.has("steps/%s_walk" % _sound.footing(_player.global_position, _player)))
		for spot: Node3D in get_nodes_in_group(&"sound_spots"):
			if SoundKit.bed(spot.get_meta(&"sound")) == null:
				_check("%s: sound %s exists" % [title, spot.get_meta(&"sound")], false)
		for far in (_main.get("_map") as GameMap).surroundings.far_sounds if (_main.get("_map") as GameMap).surroundings != null else []:
			_check("%s: far sound %s exists" % [title, far], SoundKit.has(far))
		for detail in 12:
			_sound.call("_start_detail")


func _test_things() -> void:
	# Thunder follows its flash.
	_air.set_weather(3, true)
	await _wait(2.0)
	_check("a storm brings heavy rain (%s)" % ", ".join(_playing()), _playing().has("rain_strong"))
	(_sound.get("_rolls") as Array).clear()
	_air.strike()
	var rolls := _sound.get("_rolls") as Array
	_check("thunder comes %.1f seconds after the flash, in %d parts" % [rolls[0].wait, rolls.size()], rolls.size() >= 2 and rolls[0].wait > 1.5)
	await _wait(3.6)
	_check("the thunder is heard", _sound.get("_duck") > 0.0)
	# Doors, and rain through walls.
	await _main.call("change_map", "Tarnholm")
	var map := _main.get("_map") as GameMap
	var house := map.buildings.get_node("The Silver Pike") as MapBuilding
	_player.place_at(house.spot_on(0, Vector2.ZERO).origin + Vector3.UP * 0.1 if house.is_inside_tree() else Vector3.ZERO)
	await _wait(2.5)
	_check("indoors, the weather is muffled (%.0f Hz, roof %.2f)" % [SoundKit.muffle.cutoff_hz, _sound.indoors], SoundKit.muffle.cutoff_hz < 4000.0)
	_check("floors sound of wood (%s)" % _sound.footing(_player.global_position, _player), _sound.footing(_player.global_position, _player) == "wood")
	var before := _sound.get_child_count()
	house.doors[0].use()
	_check("a door is heard", _sound.get_child_count() > before)
	_air.set_weather(0, true)
	# The motorcycle, through its gears.
	await _main.call("change_map", "Granvale")
	var bike := _main.get("_map").find_children("*", "Motorcycle", true, false)[0] as Motorcycle
	var engine := bike.get_node("Sound") as MotorcycleSound
	bike.set_physics_process(false)
	engine.start()
	await _wait(1.6)
	_check("the engine idles (%.0f turns)" % engine.turning, engine.turning > 700.0 and engine.turning < 1050.0)
	var shifts := 0
	var last := engine.turning
	var top := 0.0
	engine.throttle = 1.0
	for moment in 60:
		engine.speed = moment * 0.6
		await _wait(0.08)
		if engine.turning < last - 60.0:
			shifts += 1
		last = engine.turning
		top = maxf(top, last)
	_check("it revs to %.0f and changes gear" % top, top > 3300.0 and shifts >= 3)
	engine.stop()
	engine.speed = 0.0
	engine.throttle = 0.0
	await _wait(2.0)
	_check("switched off, it falls silent", not (engine.get("_engine")[0] as AudioStreamPlayer3D).playing and not (engine.get("_engine")[1] as AudioStreamPlayer3D).playing)


## Records what the player would hear in very different moments. Nothing may be silent, crackle or drown the rest.
func _test_mix() -> void:
	var tape := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, tape)
	var save := OS.get_cmdline_user_args().has("save")
	if save:
		DirAccess.make_dir_recursive_absolute("res://test_output/sound")
	var spawn := func() -> Vector3: return (_main.get("_map") as GameMap).get_node("SpawnPoint").global_position
	# What, map, mood, weather, walking.
	for one: Array in [["morning", "", 1, 0, false], ["walking", "", 1, 0, true], ["night", "", 2, 0, false], ["rain", "", 1, 2, false], ["storm", "", 3, 3, false],
			["snow", "", 1, 4, false], ["waterfall", "", 1, 0, false], ["underground", "Underground", 1, 0, false], ["granvale", "Granvale", 1, 0, true]]:
		if one[1] != "":
			await _main.call("change_map", one[1])
		_air.set_mood(one[2], true)
		_air.set_weather(one[3], true)
		_player.place_at(spawn.call())
		if one[0] == "waterfall":
			var river := (_main.get("_map") as GameMap).terrain.river
			_player.place_at((_main.get("_map") as GameMap).terrain.ground(Vector2(river.pool.x + 9.0, river.pool.y)) + Vector3.UP * 0.2)
		await _wait(3.4)
		_player.move_direction = Vector3.FORWARD if one[4] else Vector3.ZERO
		if one[0] == "storm":
			_air.strike()
		tape.set_recording_active(true)
		await _wait(4.0)
		tape.set_recording_active(false)
		_player.move_direction = Vector3.ZERO
		var heard := tape.get_recording()
		if heard == null:
			_check("%s was recorded" % one[0], false)
			continue
		var data := heard.data
		var sum := 0.0
		var peak := 0
		var count := 0
		for at in range(0, data.size() - 1, 6): # Every third number is plenty.
			var value := data.decode_s16(at)
			sum += float(value) * value
			peak = maxi(peak, absi(value))
			count += 1
		var loud := linear_to_db(sqrt(sum / maxi(count, 1)) / 32768.0 + 0.000001)
		var top := linear_to_db(peak / 32768.0 + 0.000001)
		_check("%s: %.0f dB, peaks %.0f dB" % [one[0], loud, top], loud > -58.0 and loud < -14.0 and top <= -0.5)
		if save:
			heard.save_to_wav("res://test_output/sound/%s.wav" % one[0])
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)


func _playing() -> Array[String]:
	var found: Array[String] = []
	for player in _sound.find_children("*", "AudioStreamPlayer", true, false) + _sound.find_children("*", "AudioStreamPlayer3D", true, false):
		if player.playing and player.stream != null:
			var title: String = player.stream.resource_path.trim_prefix("res://sounds/").trim_prefix("beds/").trim_suffix(".ogg")
			if not found.has(title):
				found.append(title)
	return found


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(what: String, passed: bool) -> void:
	print("  ok   " if passed else "  FAIL ", what)
	if not passed:
		_failures += 1
