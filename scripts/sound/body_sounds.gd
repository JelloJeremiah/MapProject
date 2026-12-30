class_name BodySounds
extends Node3D
## The sounds one character makes: footsteps that land with the feet, clothes, breath, voice and work.
## CharacterModel adds one to every character, so anybody who walks can be heard.

## Loudness in decibels.
const WALK: float = -9.0
const RUN: float = -4.0
const VOICE: float = -9.0
## Work sounds and how likely each is.
const WORK: Dictionary[String, float] = {"work/clink": 6.0, "work/ratchet": 2.0, "work/cloth": 1.2, "work/clunk": 0.7, "work/creak": 0.5}
const WORK_KINDS: Array[StringName] = [&"engine", &"bench"]

var model: CharacterModel
## Steps heard so far, and on what, for tests.
var steps: int = 0
var last_footing: String = ""

var _skeleton: Skeleton3D
var _body: CollisionObject3D
var _feet: Array[int] = []
var _hips: int = -1
var _far: Array[float] = [0.0, 0.0] # How far each foot last swung, forward or back.
var _going: Array[bool] = [false, false] # Whether each foot is swinging forward.
var _rested: Array[float] = [1.0, 1.0]
var _in_air: float = 0.0
var _fall: float = 0.0
var _height: float = 0.0
var _puff: float = 0.0 # How out of breath, from 0 to 1.
var _until_breath: float = 0.0
var _until_voice: float = 60.0
var _until_work: float = 2.0
var _quiet_for: float = 0.0 # Since the last thing said.
var _was_busy: bool = false


func _ready() -> void:
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_feet = [_skeleton.find_bone("foot_l"), _skeleton.find_bone("foot_r")]
	_hips = _skeleton.find_bone("pelvis")
	_height = global_position.y
	_until_voice = randf_range(40.0, 120.0)
	var parent := model.get_parent()
	while parent != null and not parent is CollisionObject3D:
		parent = parent.get_parent()
	_body = parent as CollisionObject3D


## Call every physics frame, like CharacterModel.animate.
func live(speed: float, on_ground: bool, delta: float) -> void:
	if SoundKit.stage == null or not is_inside_tree():
		return
	var down := (_height - global_position.y) / maxf(delta, 0.001)
	_height = global_position.y
	_quiet_for += delta
	if not on_ground:
		_in_air += delta
		_fall = clampf(maxf(_fall * 0.9, down), 0.0, 30.0)
	else:
		if _in_air > 0.16 and _fall > 1.5:
			_land()
		_in_air = 0.0
		_fall = 0.0
		_walk(speed, delta)
	_breathe(speed, delta)
	_chat(speed, on_ground, delta)
	_work(delta)


## A foot lands as the ground starts to carry it backward. This follows any walk or run, at any pace.
func _walk(speed: float, delta: float) -> void:
	if _feet[0] < 0 or _feet[1] < 0 or _hips < 0:
		return
	var to_model := model.global_transform.affine_inverse() * _skeleton.global_transform
	var hips := to_model * _skeleton.get_bone_global_pose(_hips).origin
	for foot in 2:
		var ahead := -((to_model * _skeleton.get_bone_global_pose(_feet[foot]).origin).z - hips.z)
		_rested[foot] += delta
		if _going[foot]:
			_far[foot] = maxf(_far[foot], ahead)
			if ahead < _far[foot] - 0.025:
				_going[foot] = false
				if _far[foot] > 0.04 and _rested[foot] > 0.2 and speed > 0.35:
					_rested[foot] = 0.0
					_step(foot, speed)
				_far[foot] = ahead
		else:
			_far[foot] = minf(_far[foot], ahead)
			_going[foot] = ahead > _far[foot] + 0.08


func _step(foot: int, speed: float) -> void:
	var place := _skeleton.global_transform * _skeleton.get_bone_global_pose(_feet[foot]).origin
	place.y = global_position.y
	var ground := SoundKit.stage.footing(global_position, _body)
	var running := speed > 3.2
	var hard := clampf(inverse_lerp(0.8, 6.0, speed), 0.0, 1.0)
	var loud := lerpf(WALK, RUN, hard) + model.step_loudness
	# Left and right never sound quite alike.
	var pitch := model.step_pitch * (0.985 if foot == 0 else 1.015) * lerpf(0.97, 1.04, hard)
	steps += 1
	last_footing = ground
	SoundKit.play("steps/%s_%s" % [ground, "run" if running else "walk"], place, loud, pitch, 1.0, 2.6)
	if ground == "grass" and randf() < (0.55 if running else 0.3):
		SoundKit.play("steps/swish", place, loud - 7.0, randf_range(0.9, 1.2), 1.0, 2.2)
	elif ground != "water" and ground != "snow" and SoundKit.stage.wetness() > 0.5 and randf() < 0.7 and not SoundKit.stage.is_covered(global_position):
		SoundKit.play("steps/water_walk", place, loud - 9.0, randf_range(1.1, 1.35), 1.0, 2.2)


## Call when leaving the ground on purpose.
func leap() -> void:
	if SoundKit.stage == null or not is_inside_tree():
		return
	var ground := SoundKit.stage.footing(global_position, _body)
	var sound := "steps/%s_jump" % ground
	SoundKit.play(sound if SoundKit.has(sound) else "steps/%s_run" % ground, global_position, RUN + model.step_loudness, model.step_pitch, 1.0, 2.8)
	if randf() < 0.45:
		say("jump", 1.2)


## Kicking off from nothing but air. The rush of it comes from SprintWind.
func leap_again() -> void:
	SoundKit.play("work/cloth", global_position + Vector3.UP, -14.0, 1.15, 1.0, 2.4)
	say("jump", 0.4)


func _land() -> void:
	var ground := SoundKit.stage.footing(global_position, _body)
	var hard := clampf(inverse_lerp(2.0, 11.0, _fall), 0.0, 1.0)
	var sound := "steps/%s_land" % ground
	if SoundKit.has(sound):
		SoundKit.play(sound, global_position, lerpf(-9.0, 0.0, hard) + model.step_loudness, model.step_pitch * lerpf(1.06, 0.9, hard), 1.0, 3.2)
	else: # Both feet at once.
		for foot in 2:
			SoundKit.play("steps/%s_run" % ground, global_position, lerpf(-8.0, 0.0, hard) + model.step_loudness, model.step_pitch * randf_range(0.8, 0.92), 1.0, 3.2)
	if hard > 0.35:
		SoundKit.play("work/cloth", global_position, -22.0, 1.1, 1.0, 2.0)
	if randf() < smoothstep(0.5, 1.0, hard) * 0.8:
		say("land", 1.0)
	_rested = [0.0, 0.0]


# --- Voice ---

## Says something with this character's voice: jump, land, breath, hello, laugh or idle.
## Nothing is said within `pause` seconds of the last thing.
func say(what: String, pause: float = 0.0, loud: float = 0.0) -> void:
	if model.voice == CharacterModel.Voice.NONE or _quiet_for < pause:
		return
	_quiet_for = 0.0
	var who := (CharacterModel.Voice.keys()[model.voice] as String).to_lower()
	SoundKit.play("voices/%s_%s" % [who, what], global_position + Vector3.UP * 1.55, VOICE + loud, model.voice_pitch, 0.4, 3.0, &"Voices")


## After a long run it takes a while to catch one's breath.
func _breathe(speed: float, delta: float) -> void:
	_puff = clampf(_puff + (delta / 14.0 if speed > 4.0 else -delta / 11.0), 0.0, 1.0)
	_until_breath -= delta
	if _puff > 0.45 and speed < 2.6 and _until_breath <= 0.0:
		_until_breath = randf_range(2.4, 4.2)
		say("breath", 1.0, lerpf(-13.0, -5.0, _puff))


## A sigh or a hum, very rarely, after standing a while.
func _chat(speed: float, on_ground: bool, delta: float) -> void:
	var habits := model.habits_now()
	var busy := habits != null and habits.busy()
	if busy and not _was_busy and randf() < 0.5:
		SoundKit.play("work/cloth", global_position + Vector3.UP, -27.0, 1.05, 1.0, 1.8)
	_was_busy = busy
	if speed > 0.2 or not on_ground or model.busy_with != &"":
		return
	_until_voice -= delta
	if _until_voice <= 0.0:
		_until_voice = randf_range(80.0, 220.0)
		say("idle", 5.0, -7.0)


func _work(delta: float) -> void:
	if not model.busy_with in WORK_KINDS:
		return
	_until_work -= delta
	if _until_work > 0.0 or not _was_busy:
		return
	# Work comes in short flurries with rests between.
	_until_work = randf_range(0.35, 0.9) if randf() < 0.6 else randf_range(2.0, 6.0)
	var sounds := WORK.keys()
	var pick := RandomNumberGenerator.new().rand_weighted(PackedFloat32Array(WORK.values()))
	SoundKit.play(sounds[pick], global_position + Vector3.UP * 1.1 - model.global_basis.z * 0.5, randf_range(-16.0, -9.0), randf_range(0.85, 1.2), 1.0, 2.6)
