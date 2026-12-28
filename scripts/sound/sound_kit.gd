class_name SoundKit
extends RefCounted
## Plays any sound in sounds/. Short sounds live in folders holding several versions of the same thing.
## No version returns until the others have had a turn, and each playing gets its own pitch and loudness,
## so nothing is ever heard twice in quite the same way. Use [method play] for everything short.

const FOLDER: String = "res://sounds/"
const SAVE_PATH: String = "user://sound.cfg"
## Short sounds playing at once. Beyond this, new ones are skipped.
const MOST_AT_ONCE: int = 28
## Volume setting: label in the Tab menu and the bus it moves.
const VOLUMES: Dictionary[StringName, Array] = {
	&"everything": ["Everything", &"Master"],
	&"nature": ["Weather and nature", &"Nature"],
	&"world": ["Footsteps and things", &"World"],
	&"voices": ["Voices", &"Voices"],
}

## Where short sounds are added. Without one, nothing plays.
static var stage: Soundscape
static var levels: Dictionary[StringName, float] = {&"everything": 1.0, &"nature": 1.0, &"world": 1.0, &"voices": 0.8}
static var muffle: AudioEffectLowPassFilter # On nature, for being indoors.
static var echo: AudioEffectReverb # On everything nearby, for caves and rooms.

static var _bags: Dictionary[String, Bag] = {}
static var _playing: int = 0


## All versions of one sound, handed out like cards from a shuffled deck.
class Bag:
	var versions: Array[AudioStream] = []
	var deck: Array[int] = []
	var last: int = -1

	func draw() -> int:
		if versions.size() < 2:
			return 0
		if deck.is_empty():
			deck.assign(range(versions.size()))
			deck.shuffle()
			if deck[-1] == last: # Never the same one twice in a row, not even across a shuffle.
				deck.insert(randi_range(0, deck.size() - 2), deck.pop_back())
		last = deck.pop_back()
		return last


# --- Mixing ---

## Nature goes straight out through a muffler. Everything else passes through the echo of the place first.
static func set_up() -> void:
	if AudioServer.get_bus_index(&"Nature") >= 0:
		return
	for bus: StringName in [&"Nature", &"Place", &"World", &"Voices"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	AudioServer.set_bus_send(AudioServer.get_bus_index(&"World"), &"Place")
	AudioServer.set_bus_send(AudioServer.get_bus_index(&"Voices"), &"Place")
	muffle = AudioEffectLowPassFilter.new()
	muffle.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Nature"), muffle)
	echo = AudioEffectReverb.new()
	echo.wet = 0.0
	echo.dry = 1.0
	echo.hipass = 0.15
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Place"), echo)
	var limit := AudioEffectHardLimiter.new() # Close thunder over a roaring engine never crackles.
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limit)
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		for key in levels:
			levels[key] = clampf(file.get_value("volume", key, levels[key]), 0.0, 1.5)
	for key in levels:
		_apply(key)


static func set_level(key: StringName, level: float) -> void:
	levels[key] = level
	_apply(key)
	var file := ConfigFile.new()
	for each in levels:
		file.set_value("volume", each, levels[each])
	file.save(SAVE_PATH)


static func _apply(key: StringName) -> void:
	var bus := AudioServer.get_bus_index(VOLUMES[key][1])
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(levels[key] ** 1.5, 0.0001))) # Feels even along the slider.
	AudioServer.set_bus_mute(bus, levels[key] <= 0.005)


# --- Sounds ---

static func bag(folder: String) -> Bag:
	if not _bags.has(folder):
		var made := Bag.new()
		if DirAccess.dir_exists_absolute(FOLDER + folder):
			for file in ResourceLoader.list_directory(FOLDER + folder):
				if file.ends_with(".ogg"):
					made.versions.append(load(FOLDER + folder + "/" + file))
		_bags[folder] = made
	return _bags[folder]


## Lets go of everything loaded, when the game closes.
static func forget() -> void:
	_bags.clear()


static func has(folder: String) -> bool:
	return not bag(folder).versions.is_empty()


## A long sound that goes round and round, or null if there is none of that name.
static func bed(title: String, folder: String = "beds") -> AudioStream:
	var path := "%s%s/%s.ogg" % [FOLDER, folder, title]
	if not ResourceLoader.exists(path):
		push_warning("There is no sound called %s in sounds/%s" % [title, folder])
		return null
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	return stream


## Plays some version of a short sound at a place. `loud` is in decibels: 0 is as made, -12 is quiet.
## `pitch` above 1 is higher and smaller, below 1 is deeper and bigger. `vary` is how far both may wander.
## `size` is how far the sound carries at full strength, in metres.
static func play(folder: String, place: Vector3, loud: float = 0.0, pitch: float = 1.0, vary: float = 1.0, size: float = 3.0, bus: StringName = &"World") -> AudioStreamPlayer3D:
	if stage == null or not stage.is_inside_tree() or _playing >= MOST_AT_ONCE or not has(folder):
		return null
	var camera := stage.get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(place) > size * 16.0:
		return null
	var from := bag(folder)
	var player := AudioStreamPlayer3D.new()
	player.stream = from.versions[from.draw()]
	player.bus = bus
	player.volume_db = loud + randf_range(-2.0, 1.0) * vary
	player.pitch_scale = pitch * 2.0 ** (randf_range(-1.0, 1.0) * 1.1 * vary / 12.0) # About one semitone.
	player.unit_size = size
	player.max_distance = size * 16.0
	player.max_db = 3.0
	player.attenuation_filter_cutoff_hz = 9000.0 # Air takes the high notes from far sounds.
	player.panning_strength = 0.8
	_playing += 1
	player.tree_exited.connect(func() -> void: _playing -= 1)
	player.finished.connect(player.queue_free)
	stage.add_child(player)
	player.global_position = place
	player.play()
	return player


## Moves a player's volume toward `level` (0 to 1) and stops it while it cannot be heard.
static func ease_to(player: Node, level: float, delta: float, seconds: float = 1.0) -> void:
	var now: float = db_to_linear(player.get(&"volume_db")) if player.get(&"playing") else 0.0
	var next := move_toward(now, level, delta / maxf(seconds, 0.01) * maxf(level, 0.35))
	if next < 0.002:
		if player.get(&"playing"):
			player.call(&"stop")
		player.set(&"volume_db", -60.0)
		return
	player.set(&"volume_db", linear_to_db(next))
	if not player.get(&"playing"):
		var stream := player.get(&"stream") as AudioStream
		player.call(&"play", randf() * stream.get_length() * 0.95) # Never starts at the same place.
