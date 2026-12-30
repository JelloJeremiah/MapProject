class_name ShotEffects
extends RefCounted
## Plays the effects in effects/gun/, which the Effekseer plugin draws. art/effects/gun/make_effects.py writes them.
## The plugin is asked for by name, so the game still runs on a computer it has no version for, only without these effects.

const FOLDER: String = "res://effects/gun/"
## No effect lasts longer than this, in seconds.
const LONGEST: float = 9.0
const PLUGIN: StringName = &"EffekseerEmitter3D"

static var _warm: bool = false
static var _loaded: Dictionary[StringName, Resource] = {}


## Loads everything beforehand, so the first shot does not stutter.
static func prepare() -> void:
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".efkefc"):
			_effect(StringName(file.get_basename()))


## Builds and draws once, out of sight, what the first shots need. A gun does this while it is being summoned.
static func warm_up(world: Node3D) -> void:
	if _warm or world == null:
		return
	_warm = true
	ShotRemains.prepare(world)
	for element in ShotElement.all():
		if element.speed <= 0.0:
			ShotBeam.draw(world, element, Vector3(0.0, -80.0, 0.0), Vector3(0.0, -80.0, -3.0))


static func forget() -> void:
	_warm = false
	_loaded.clear()


static func _effect(title: StringName) -> Resource:
	if not _loaded.has(title):
		var path := "%s%s.efkefc" % [FOLDER, title]
		_loaded[title] = load(path) if ClassDB.class_exists(PLUGIN) and ResourceLoader.exists(path) else null
	return _loaded[title]


## Starts an effect and forgets about it, or returns it to be moved along and stopped with [method fade].
static func play(parent: Node3D, title: StringName, place: Transform3D, size: float = 1.0) -> Node3D:
	var effect := _effect(title)
	if effect == null or parent == null or not parent.is_inside_tree():
		return null
	var emitter := ClassDB.instantiate(PLUGIN) as VisualInstance3D
	emitter.set(&"effect", effect)
	emitter.set(&"autoplay", true)
	emitter.set(&"autofree", true)
	emitter.layers = WaterMirror.UNREFLECTED # A mirrored view would draw it a second time, turned to the wrong eye.
	parent.add_child(emitter)
	emitter.global_transform = place.scaled_local(Vector3.ONE * size)
	if not String(title).ends_with("_flight"): # The plugin frees what has ended only while it is drawn. This also catches what is out of sight.
		var clock := emitter.create_tween()
		clock.tween_interval(LONGEST)
		clock.tween_callback(emitter.queue_free)
	return emitter


## Lets no more of it come, while what is there lives out its time. Then it frees itself.
static func fade(emitter: Node3D) -> void:
	if is_instance_valid(emitter) and emitter.is_inside_tree():
		var holder := emitter.get_parent()
		while holder is Shot:
			holder = holder.get_parent()
		emitter.reparent(holder)
		emitter.call(&"stop_root")
		emitter.get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if is_instance_valid(emitter):
				emitter.queue_free())


## Stands on a surface: up is away from it. On walls it leans toward the sky, so that things thrown off it come down in front.
static func standing(place: Vector3, normal: Vector3, turn: float = 0.0) -> Transform3D:
	var up := normal.normalized()
	var aside := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(aside, up, aside.cross(up)).rotated(up, turn), place)


## A burst of light that is gone in a moment.
static func shine(parent: Node3D, place: Vector3, color: Color, strength: float, reach: float, seconds: float, wait: float = 0.0) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color.lerp(Color.WHITE, 0.15)
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.1
	lamp.light_energy = 0.0
	lamp.light_specular = 0.4
	parent.add_child(lamp)
	lamp.global_position = place
	var tween := lamp.create_tween()
	if wait > 0.0:
		tween.tween_property(lamp, ^"light_energy", strength * 0.25, wait)
	tween.tween_property(lamp, ^"light_energy", strength, 0.02)
	tween.tween_property(lamp, ^"light_energy", 0.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(lamp.queue_free)
