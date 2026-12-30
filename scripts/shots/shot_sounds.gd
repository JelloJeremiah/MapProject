class_name ShotSounds
extends RefCounted
## Every shot is many sounds at once, each with a job. All live in sounds/gun/, several versions of each, made by tools/sound_kit/make_sounds.py.
##   At the gun:    hammer (metal snapping shut), blast (the weapon's own bang), thump (weight, felt more than heard),
##                  <element>_shot (what is being shot), tail (the echo rolling away outside), then drum and seat (the drum turning and locking).
##   On its way:    <element>_flight, a loop that flies past.
##   Where it hits: hit (the blow), on_<material> (what was hit), <element>_hit, then <element>_after (what comes later: rubble, dripping, fizzing).
##   Meetings:      steam, conduct, freeze, corrode, rustle, shatter and rubble, when an element does something to what it met.

const FOLDER: String = "gun/"
## How far a shot carries at full strength, in metres.
const LOUD: float = 9.0

## The material that was hit, and the sound for it. Everything not listed sounds like earth.
const MATERIALS: Dictionary[String, String] = {
	"body": "body", "water": "water", "snow": "snow", "wood": "wood", "metal": "metal", "rock": "rock", "tile": "rock", "gravel": "rock"}


static func fired(element: ShotElement, mouth: Vector3) -> void:
	var name_ := String(element.key)
	_play("hammer", mouth, -5.0, 1.0, 0.0, 3.0)
	_play("blast", mouth, -1.0, lerpf(1.14, 0.90, clampf(element.kick - 0.5, 0.0, 1.0)))
	_play("thump", mouth, 1.0 + 3.0 * (element.kick - 1.0))
	_play(name_ + "_shot", mouth, 1.0)
	if SoundKit.stage != null and not SoundKit.stage.is_covered(mouth): # Indoors the echo of the room does this.
		_play("tail", mouth, -6.0, 1.0, 0.05, 14.0)
	_play("drum", mouth, -10.0, 1.0, 0.24, 2.0)
	_play("seat", mouth, -8.0, 1.0, 0.47, 2.0)


## Choosing an element: the drum clicks round, and its crystal rings.
static func chosen(element: ShotElement, place: Vector3) -> void:
	_play("drum", place, -8.0, 1.0, 0.0, 2.0)
	_play("seat", place, -7.0, 1.0, 0.20, 2.0)
	_play("gem", place, -12.0, 0.75 + 0.09 * ShotElement.ORDER.find(String(element.key)), 0.16, 2.0)


static func flight(element: ShotElement, shot: Node3D) -> AudioStreamPlayer3D:
	var stream := SoundKit.bed(element.key + "_flight", "gun")
	if stream == null or SoundKit.stage == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = &"World"
	player.unit_size = 5.0
	player.max_distance = 90.0
	player.volume_db = -3.0
	player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	shot.add_child(player)
	player.play(randf() * stream.get_length() * 0.9)
	return player


static func landed(element: ShotElement, place: Vector3, made_of: String) -> void:
	var name_ := String(element.key)
	var late := _travel(place) # Far away, one sees it before one hears it.
	_play("on_" + MATERIALS.get(made_of, "earth"), place, 0.0, 1.0, late)
	_play(name_ + "_hit", place, 2.0, 1.0, late, LOUD * 1.3)
	_play("hit", place, 1.0 + 4.0 * (element.quake - 1.0), 1.0, late + element.hold, LOUD * 1.3)
	_play(name_ + "_after", place, -4.0, 1.0, late + element.hold + element.after, 6.0)


static func reacted(what: String, place: Vector3) -> void:
	_play(what, place, -1.0, 1.0, _travel(place) + 0.03, 7.0)


## Crackling flames and simmering slime, for as long as their spot is there.
static func lingering(element: ShotElement, spot: Node3D) -> void:
	var stream := SoundKit.bed("fire_small") if element.key == &"fire" else SoundKit.bed(element.key + "_rest", "gun")
	if stream == null or SoundKit.stage == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = &"World"
	player.unit_size = 4.0
	player.max_distance = 50.0
	player.volume_db = -40.0
	spot.add_child(player)
	player.play(randf() * stream.get_length() * 0.9)
	var tween := player.create_tween()
	tween.tween_property(player, ^"volume_db", 0.0, 0.6)
	tween.tween_interval(3.6)
	tween.tween_property(player, ^"volume_db", -45.0, 2.6)


static func _travel(place: Vector3) -> float:
	var camera := SoundKit.stage.get_viewport().get_camera_3d() if SoundKit.stage != null and SoundKit.stage.is_inside_tree() else null
	return minf(camera.global_position.distance_to(place) / Shot.SOUND_SPEED, 0.5) if camera != null else 0.0


static func _play(title: String, place: Vector3, loud: float = 0.0, pitch: float = 1.0, wait: float = 0.0, size: float = LOUD) -> void:
	if wait <= 0.02:
		SoundKit.play(FOLDER + title, place, loud, pitch, 0.8, size)
	elif SoundKit.stage != null and SoundKit.stage.is_inside_tree():
		SoundKit.stage.get_tree().create_timer(wait).timeout.connect(func() -> void: SoundKit.play(FOLDER + title, place, loud, pitch, 0.8, size))
