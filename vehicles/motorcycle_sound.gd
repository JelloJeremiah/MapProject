class_name MotorcycleSound
extends Node3D
## The motorcycle's voice. Four recordings of the engine, from idling to racing, melt into each other as it speeds up,
## with gears, so the note climbs and drops instead of only rising. Tires, skids and rushing air come on top.

## Turns per minute each loop was made at.
const LOOPS: Dictionary[String, float] = {"idle": 850.0, "low": 1700.0, "middle": 2900.0, "high": 4300.0}
## Top speed in each gear, in metres per second.
const GEARS: Array[float] = [7.0, 13.0, 20.0, 28.0, 38.0]
const IDLE: float = 850.0

## Set by the motorcycle every physics frame.
var throttle: float = 0.0
var speed: float = 0.0
var grounded: bool = true
var spin: float = 0.0 # The back wheel losing its hold, from 0 to 1.
var slide: float = 0.0
var loose: float = 0.0 # How soft the ground is.

var turning: float = 0.0 # Turns per minute now.
var running: bool = false

var _engine: Array[AudioStreamPlayer3D] = []
var _tires: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _air: AudioStreamPlayer
var _gear: int = 0
var _shifting: float = 0.0
var _power: float = 0.0
var _load: float = 0.0
var _clock: float = randf() * 100.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 1.0
	for title in LOOPS:
		_engine.append(_loop(SoundKit.bed(title, "engine"), 5.0))
	_tires = _loop(SoundKit.bed("rolling"), 3.5)
	_skid = _loop(SoundKit.bed("skid", "engine"), 4.0)
	_air = AudioStreamPlayer.new()
	_air.stream = SoundKit.bed("wind")
	_air.bus = &"World"
	_air.volume_db = -60.0
	add_child(_air)


func _loop(stream: AudioStream, size: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = &"World"
	player.unit_size = size
	player.max_distance = size * 30.0
	player.volume_db = -60.0
	player.panning_strength = 0.6
	player.position = Vector3(0.0, 0.4, 0.4)
	add_child(player)
	return player


func start() -> void:
	if running:
		return
	running = true
	_gear = 0
	turning = 300.0
	SoundKit.play("engine/start", global_position, -4.0, 0.92, 0.5, 5.0)
	_shifting = -0.55 # The starter turns it over before it catches.


func stop() -> void:
	if running:
		running = false
		SoundKit.play("engine/stop", global_position, -8.0, 0.8, 0.5, 4.0)


func bump(strength: float) -> void:
	SoundKit.play("work/clunk", global_position, lerpf(-20.0, -6.0, clampf(strength * 0.12, 0.0, 1.0)), randf_range(0.55, 0.7), 1.0, 4.0)


func _process(delta: float) -> void:
	if not running and _power <= 0.0 and not _tires.playing and not _air.playing:
		return
	_clock += delta
	_turn(delta)
	_power = move_toward(_power, 1.0 if running and _shifting > -0.12 else 0.0, delta * (5.0 if running else 2.5))
	# Each loop is loudest at its own speed and hands over to its neighbor.
	var names := LOOPS.keys()
	for index in _engine.size():
		var mine: float = LOOPS[names[index]]
		var share := 0.0
		if index > 0 and turning <= mine:
			share = inverse_lerp(log(LOOPS[names[index - 1]]), log(mine), log(maxf(turning, 200.0)))
		elif index < _engine.size() - 1 and turning > mine:
			share = 1.0 - inverse_lerp(log(mine), log(LOOPS[names[index + 1]]), log(turning))
		else:
			share = 1.0
		_engine[index].pitch_scale = clampf(turning / mine, 0.35, 2.2)
		SoundKit.ease_to(_engine[index], sin(clampf(share, 0.0, 1.0) * PI * 0.5) * _power * lerpf(0.3, 0.85, _load), delta, 0.09)
	var pace := clampf(absf(speed) / 36.0, 0.0, 1.0)
	var touching := 1.0 if grounded else 0.0
	_tires.pitch_scale = 0.75 + pace * 0.7
	SoundKit.ease_to(_tires, smoothstep(0.02, 0.6, pace) * 0.55 * touching, delta, 0.15)
	_skid.pitch_scale = clampf(0.8 + pace * 0.35 + _noise.get_noise_1d(_clock * 2.0) * 0.12, 0.5, 1.6)
	SoundKit.ease_to(_skid, clampf(maxf(slide, spin * 0.6), 0.0, 1.0) * lerpf(0.35, 0.6, loose) * touching, delta, 0.12)
	_air.pitch_scale = 1.0 + pace * 0.9 + _noise.get_noise_1d(_clock * 0.7) * 0.1
	SoundKit.ease_to(_air, pace * pace * 1.3 if running else 0.0, delta, 0.4)


func _turn(delta: float) -> void:
	if not running:
		turning = maxf(turning - delta * 1500.0, 250.0)
		return
	_shifting = maxf(_shifting - delta, 0.0) if _shifting > 0.0 else minf(_shifting + delta, 0.0)
	var going := absf(speed)
	if _shifting == 0.0:
		if _gear < GEARS.size() - 1 and going > GEARS[_gear] * 0.93:
			_gear += 1
			_shifting = 0.22
		elif _gear > 0 and going < GEARS[_gear - 1] * 0.68:
			_gear -= 1
			_shifting = 0.16
	var goal := maxf(IDLE, lerpf(1050.0, 4700.0, going / GEARS[_gear]) if going > 0.5 else IDLE)
	if going < 3.5: # The clutch slips while pulling away.
		goal = maxf(goal, IDLE + throttle * 1300.0)
	goal += spin * 1500.0
	if not grounded: # Nothing holds the wheel back in the air.
		goal = maxf(goal, IDLE + 700.0) + throttle * 1500.0
	if _shifting < 0.0:
		goal = 1900.0
	goal *= 1.0 + _noise.get_noise_1d(_clock * 1.3) * (0.06 if goal < 1100.0 else 0.015)
	turning = lerpf(turning, minf(goal, 5600.0), 1.0 - exp(-(9.0 if grounded else 4.0) * delta))
	var pull := 0.15 if _shifting > 0.0 else clampf(throttle, 0.0, 1.0)
	_load = lerpf(_load, clampf(pull * 0.75 + turning / 5600.0 * 0.35, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
