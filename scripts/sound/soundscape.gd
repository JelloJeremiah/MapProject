class_name Soundscape
extends Node3D
## Everything heard around the player that is not made by somebody: wind, rain, birds, night, water, fires and thunder.
## It works on every map by asking the same things the picture asks: the mood and weather as they are felt here,
## the map's land and river, and the sound spots that lights and maps leave behind.
##
## How it keeps from repeating: every long sound plays twice at once, at different places and speeds, and the balance
## between the two keeps drifting. Wind rises and falls in gusts. Birds, drips and creaks are heard one at a time from
## random directions, cut from random moments of long recordings.

const WATER_REACH: float = 55.0
const SPOTS_AT_ONCE: int = 6
const DETAILS_AT_ONCE: int = 4
## Used for sound spots that do not say what they are about.
const SPEED_OF_SOUND: float = 343.0

## How loud wind and air are, next to everything else.
@export_range(0.0, 2.0, 0.05) var air_loudness: float = 1.0
## Seconds between single birds, drips or creaks, shortest and longest.
@export var detail_gap: Vector2 = Vector2(2.5, 10.0)

## 0 in the open, 1 under a roof.
var indoors: float = 0.0
var map: GameMap

## One long sound around the listener.
class Bed:
	var one := AudioStreamPlayer.new()
	var two := AudioStreamPlayer.new()
	var level: float = 0.0
	var luck: float = randf() * 1000.0

## A stretch of a recording heard from one direction.
class Detail:
	var player := AudioStreamPlayer3D.new()
	var left: float = 0.0
	var level: float = 0.0

## A voice lent to the nearest sound spots.
class Lent:
	var player := AudioStreamPlayer3D.new()
	var spot: Node3D

var _atmosphere: Atmosphere
var _listener: Player
## Where to listen instead of at the player, such as the DM's camera. Null listens at the player.
var away: Node3D
var _beds: Dictionary[String, Bed] = {}
var _details: Array[Detail] = []
var _lent: Array[Lent] = []
var _lapping: AudioStreamPlayer3D # A lake at its shore.
var _water: Array[AudioStreamPlayer3D] = []
var _falls: Array[AudioStreamPlayer3D] = []
var _drift := FastNoiseLite.new()
var _clock: float = randf() * 500.0
var _gust: float = 0.5
var _roofed: float = 0.0
var _until_look: float = 0.0
var _until_detail: float = 3.0
var _until_far: float = 15.0
var _last_way: float = 0.0
var _duck: float = 0.0
var _rolls: Array[Dictionary] = [] # Thunder on its way here.
var _settle_in: float = 0.0


func _ready() -> void:
	SoundKit.set_up()
	SoundKit.stage = self
	_drift.frequency = 1.0
	_drift.seed = randi()
	for index in DETAILS_AT_ONCE:
		var detail := Detail.new()
		detail.player.bus = &"Nature"
		detail.player.unit_size = 9.0
		detail.player.max_distance = 90.0
		add_child(detail.player)
		_details.append(detail)
	for index in SPOTS_AT_ONCE:
		var lent := Lent.new()
		lent.player.bus = &"World"
		lent.player.attenuation_filter_cutoff_hz = 8000.0
		add_child(lent.player)
		_lent.append(lent)
	for title: String in ["stream", "river", "stream"]:
		_water.append(_flowing(title, 3.2))


func _exit_tree() -> void:
	if SoundKit.stage == self:
		SoundKit.stage = null
		SoundKit.forget()
		ShotEffects.forget()
		ShotRemains.forget()


func listen(player: Player, atmosphere: Atmosphere) -> void:
	_listener = player
	_atmosphere = atmosphere
	atmosphere.struck.connect(_thunder)


## Call when a map opens. The old place falls silent and the new one fades in.
func enter(place: GameMap) -> void:
	map = place
	_settle_in = 2.5
	_rolls.clear()
	for lent in _lent:
		lent.spot = null
		lent.player.stop()
	for player in _water:
		player.stop()
	for detail in _details:
		detail.player.stop()
		detail.left = 0.0
	for player in _falls:
		player.queue_free()
	_falls.clear()
	if _lapping != null:
		_lapping.queue_free()
	_lapping = null if map.terrain.lake == null else _flowing("sea", 7.0, 90.0, _ears_on_shore())
	var river := map.terrain.river
	if river != null and river.has_source_fall:
		_falls.append(_flowing("fall_strong", 5.0, 110.0, Vector3(river.pool.x, river.level(river.pool.y) + 0.5, river.fall_foot)))
	if river != null and river.has_end_fall:
		_falls.append(_flowing("fall", 6.0, 90.0, Vector3(river.center(river.ends), river.level(river.ends) - 5.0, river.ends - 4.0)))
	if river != null and river.is_spring:
		_falls.append(_flowing("stream", 2.4, 30.0, Vector3(river.pool.x, river.level(river.pool.y), river.pool.y)))
	var place_echo := _surroundings().echo
	SoundKit.echo.room_size = lerpf(0.25, 0.92, place_echo)
	SoundKit.echo.damping = lerpf(0.75, 0.35, place_echo)
	SoundKit.echo.predelay_msec = lerpf(20.0, 90.0, place_echo)
	_until_look = 0.0


func _process(delta: float) -> void:
	if map == null or _listener == null or not is_instance_valid(map) or not map.is_inside_tree():
		return
	_clock += delta
	_settle_in = maxf(_settle_in - delta, 0.0)
	_gust = clampf(0.5 + _drift.get_noise_2d(_clock * 0.11, 0.0) * 0.9 + _drift.get_noise_2d(_clock * 0.37, 50.0) * 0.35, 0.0, 1.0)
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.3
		_roofed = _roof_over(_ears())
		_lend()
	indoors = lerpf(indoors, _roofed, 1.0 - exp(-3.0 * delta))
	_duck = move_toward(_duck, 0.0, delta / 4.0)
	_mix()
	_play_beds(delta)
	_play_details(delta)
	_play_water(delta)
	_play_spots(delta)
	for roll in _rolls.duplicate():
		roll.wait -= delta
		if roll.wait <= 0.0:
			_rolls.erase(roll)
			_roll(roll)


# --- The place ---

func _surroundings() -> Surroundings:
	return map.surroundings if map.surroundings != null else Surroundings.new()


## Walls and roofs take the high notes from the weather outside, and rooms ring a little.
func _mix() -> void:
	var shut := smoothstep(0.35, 0.95, indoors)
	SoundKit.muffle.cutoff_hz = 20000.0 * pow(1100.0 / 20000.0, shut)
	SoundKit.echo.wet = maxf(_surroundings().echo * 0.4, shut * 0.07)


func _ears() -> Vector3:
	return away.global_position if away != null else _listener.global_position


## How much of the sky over somebody is covered, from 0 to 1. It works for any building, whoever made it.
func _roof_over(place: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var covered := 0.0
	for way: Vector3 in [Vector3.UP * 2.0, Vector3(1.0, 1.3, 0.0), Vector3(-1.0, 1.3, 0.0), Vector3(0.0, 1.3, 1.0), Vector3(0.0, 1.3, -1.0)]:
		var ask := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 1.5, place + Vector3.UP * 1.5 + way.normalized() * 14.0, 1, [_listener.get_rid()])
		if not space.intersect_ray(ask).is_empty():
			covered += 0.4 if way.x == 0.0 and way.z == 0.0 else 0.15
	return covered


## Whether rain and snow stay off this spot.
func is_covered(place: Vector3) -> bool:
	var ask := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 2.2, place + Vector3.UP * 14.0, 1)
	return not get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


## What feet touch here: the name of a sound in sounds/steps, such as "grass" or "wood".
func footing(place: Vector3, body: CollisionObject3D) -> String:
	if map == null or not is_instance_valid(map) or not map.is_inside_tree():
		return "dirt"
	var river := map.get_node_or_null(^"River") as MapRiver
	if river != null:
		var level := river.surface_at(place.x, place.z)
		if place.y < level - 0.04 and place.y > level - 2.0:
			return "water"
	var running := map.terrain.stream_level(place.x, place.z)
	if place.y < running - 0.04 and place.y > running - 2.0:
		return "water"
	var lake := map.terrain.lake
	if lake != null and place.y < lake.level - 0.04 and lake.from_shore(place.x, place.z) < 3.0:
		return "water"
	var ask := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 0.5, place + Vector3.DOWN * 0.7, 1)
	if body != null:
		ask.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	var snowy := _atmosphere.snowed > 0.45 and not is_covered(place)
	if not hit.is_empty():
		var thing := hit.collider as Node
		if thing.has_meta(&"footing"):
			return thing.get_meta(&"footing")
		if not (thing.name == &"Ground" and thing.get_parent() == map):
			return "snow" if snowy else map.built_footing
	if snowy:
		return "snow"
	if map.own_footing != "":
		return map.own_footing
	var up: float = (hit.normal as Vector3).y if not hit.is_empty() else 1.0
	var mix := map.terrain.ground_mix(place.x, place.z, up)
	if mix.z > 0.5:
		return "rock"
	if map.terrain.loose_at(place.x, place.z) > 0.35:
		return "sand"
	var kind := map.ground_surface
	if mix.y > 0.5:
		kind = map.bank_surface
	elif mix.x > 0.5:
		kind = PaintKit.Surface.EARTH
	match kind:
		PaintKit.Surface.TURF:
			return "grass" if map.lushness > 0.05 else "dirt"
		PaintKit.Surface.ROCK:
			return "rock"
		PaintKit.Surface.STONE, PaintKit.Surface.BLOCKS, PaintKit.Surface.BRICK, PaintKit.Surface.FLAGSTONES:
			return "tile"
		PaintKit.Surface.FIELDSTONE:
			return "rock"
		PaintKit.Surface.PEBBLES:
			return "gravel"
		PaintKit.Surface.WOOD, PaintKit.Surface.PLANKS, PaintKit.Surface.BARK:
			return "wood"
		PaintKit.Surface.METAL:
			return "metal"
	return "mud" if _atmosphere.soaked > 0.6 and not is_covered(place) else "dirt"


## 0 when dry, 1 when rain has soaked the ground.
func wetness() -> float:
	return _atmosphere.soaked if _atmosphere != null else 0.0


# --- All around: wind, rain, birds, night ---

func _play_beds(delta: float) -> void:
	var place := _surroundings()
	var air := _atmosphere.heard_air()
	var wind: float = air.wind
	var rain: float = air.rain
	var trees := clampf(map.tree_count / 30.0, 0.0, 1.0)
	var hush: float = 1.0 - 0.45 * float(air.snow_cover) # Snow swallows sound.
	var birds: float = float(air.birds) * (1.0 - minf(rain * 2.5, 1.0)) * (1.0 - minf(air.stars, 1.0))
	var evening := smoothstep(26.0, 12.0, float(air.sun_height)) * minf(birds, 1.0)
	var gust := lerpf(0.45, 1.25, _gust)
	var wanted: Dictionary[String, float] = {
		"wind": (0.1 + 0.32 * minf(wind, 3.0)) * gust * (0.25 + 0.75 * minf(wind * 2.0, 1.0)),
		"wind_trees": 0.3 * trees * minf(wind, 3.0) * gust,
		"rain": 0.5 * smoothstep(0.0, 0.35, rain) * (1.0 - 0.6 * smoothstep(0.5, 1.0, rain)),
		"rain_strong": 0.75 * smoothstep(0.45, 1.0, rain),
		"rain_leaves": 0.35 * trees * smoothstep(0.05, 0.6, rain),
		"birds": 0.16 * birds * lerpf(0.4, 1.0, trees),
		"meadow": 0.12 * birds * minf(map.lushness, 1.0),
		"night": 0.32 * minf(air.stars, 1.0) * place.insects * (1.0 - minf(rain * 1.5, 1.0)) * (1.0 - float(air.snow_cover)),
		"cicadas": 0.07 * evening * place.insects * (1.0 - float(air.snow_cover)),
	}
	for title in wanted:
		wanted[title] *= hush * air_loudness * (1.0 - 0.45 * smoothstep(0.35, 0.95, indoors)) * (1.0 - _duck * 0.4)
	for title: String in place.own_sounds:
		wanted[title] = wanted.get(title, 0.0) + place.own_sounds[title]
	for title in _beds:
		if not wanted.has(title):
			wanted[title] = 0.0
	for title in wanted:
		_play_bed(title, wanted[title], gust if title.begins_with("wind") else 1.0, delta)


func _play_bed(title: String, level: float, gust: float, delta: float) -> void:
	if not _beds.has(title):
		if level < 0.004:
			return
		var made := Bed.new()
		_beds[title] = made
		for player: AudioStreamPlayer in [made.one, made.two]:
			player.stream = SoundKit.bed(title)
			player.bus = &"Nature"
			player.volume_db = -60.0
			add_child(player)
	var bed := _beds[title]
	if bed.one.stream == null:
		return
	# Two copies out of step. Their balance wanders over a minute or so, and neither lines up with the other again.
	var share := clampf(0.5 + _drift.get_noise_2d(_clock * 0.05, bed.luck) * 1.1, 0.0, 1.0)
	var seconds := 2.5 if _settle_in > 0.0 else 1.2
	SoundKit.ease_to(bed.one, level * sqrt(1.0 - share * 0.85), delta, seconds)
	SoundKit.ease_to(bed.two, level * sqrt(0.15 + share * 0.85), delta, seconds)
	var sway := 1.0 + (gust - 0.85) * 0.09
	bed.one.pitch_scale = sway
	bed.two.pitch_scale = sway * 0.943


# --- One at a time, from somewhere: a bird, a drip, leaves in a gust, metal groaning far away ---

func _play_details(delta: float) -> void:
	for detail in _details:
		detail.left -= delta
		SoundKit.ease_to(detail.player, detail.level if detail.left > 0.0 else 0.0, delta, 0.5)
	_until_detail -= delta
	if _until_detail <= 0.0 and _settle_in <= 0.0:
		_until_detail = lerpf(detail_gap.x, detail_gap.y, randf() * randf_range(0.4, 1.0))
		_start_detail()
	_until_far -= delta
	if _until_far <= 0.0:
		_until_far = randf_range(14.0, 45.0)
		var far := _surroundings().far_sounds
		if not far.is_empty():
			var spot := _ears() + _somewhere() * randf_range(35.0, 60.0) + Vector3.UP * randf_range(0.0, 12.0)
			SoundKit.play(far.pick_random(), spot, -5.0, randf_range(0.42, 0.75), 1.0, 14.0)


func _start_detail() -> void:
	var free: Detail = null
	for detail in _details:
		if detail.left <= 0.0 and not detail.player.playing:
			free = detail
	if free == null:
		return
	var air := _atmosphere.heard_air()
	var calls: float = float(air.birds) * (1.0 - minf(air.stars, 1.0)) * (1.0 - minf(float(air.rain) * 2.5, 1.0))
	var trees := clampf(map.tree_count / 30.0, 0.0, 1.0)
	var titles: Array[String] = ["birds", "meadow", "wind_trees", "drips"]
	var chances: PackedFloat32Array = [calls * (0.3 + trees), calls * 0.6 * minf(map.lushness, 1.0), 0.4 * trees * minf(air.wind, 2.0), _surroundings().own_sounds.get("drips", 0.0) * 2.0]
	var total := chances[0] + chances[1] + chances[2] + chances[3]
	if randf() > total: # Quiet places stay quiet.
		return
	var pick := RandomNumberGenerator.new().rand_weighted(chances)
	var stream := SoundKit.bed(titles[pick])
	if stream == null:
		return
	free.player.stream = stream
	free.left = randf_range(1.6, 5.5)
	free.level = [0.7, 0.6, 0.55, 0.8][pick] * randf_range(0.5, 1.0) * (1.0 - 0.6 * indoors)
	free.player.pitch_scale = randf_range(0.9, 1.12)
	free.player.global_position = _ears() + _somewhere() * randf_range(8.0, 28.0) + Vector3.UP * randf_range(3.0, 9.0)


## Any direction, except close to the last one.
func _somewhere() -> Vector3:
	_last_way += randf_range(1.2, TAU - 1.2)
	return Vector3.FORWARD.rotated(Vector3.UP, _last_way)


# --- Water ---

func _flowing(title: String, size: float, reach: float = WATER_REACH, place: Vector3 = Vector3.ZERO) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = SoundKit.bed(title)
	player.bus = &"Nature"
	player.unit_size = size
	player.max_distance = reach
	player.max_db = 0.0
	player.volume_db = -60.0
	player.attenuation_filter_cutoff_hz = 7000.0
	player.panning_strength = 0.7
	player.pitch_scale = randf_range(0.93, 1.06)
	add_child(player)
	player.position = place
	return player


## A lake laps at its nearest shore. Far from land it is all around, and quiet.
func _play_lake(delta: float) -> void:
	_lapping.position = _lapping.position.lerp(_ears_on_shore(), 1.0 - exp(-1.5 * delta))
	SoundKit.ease_to(_lapping, 0.42 + 0.14 * _drift.get_noise_2d(_clock * 0.13, 130.0), delta, 1.5)


func _ears_on_shore() -> Vector3:
	var lake := map.terrain.lake
	var here := _listener.global_position
	var spot := Vector2(here.x, here.z)
	for step in 3:
		var away := lake.from_shore(spot.x, spot.y)
		var downhill := Vector2(lake.from_shore(spot.x + 1.0, spot.y) - lake.from_shore(spot.x - 1.0, spot.y),
			lake.from_shore(spot.x, spot.y + 1.0) - lake.from_shore(spot.x, spot.y - 1.0)).normalized()
		spot -= downhill * away
	return Vector3(spot.x, lake.level, spot.y)


## The river is heard from its nearest stretch and from a little way up and down it.
func _play_water(delta: float) -> void:
	for index in _falls.size():
		SoundKit.ease_to(_falls[index], 0.9 + 0.1 * _drift.get_noise_2d(_clock * 0.2, 90.0 + index), delta, 2.0)
	if _lapping != null:
		_play_lake(delta)
	var river := map.terrain.river
	var here := _ears()
	if not map.terrain.streams.is_empty():
		_play_streams(here, delta)
		return
	var middle := 0.0
	var nearest := INF
	if river != null:
		var z := maxf(river.ends, here.z - WATER_REACH)
		while z <= minf(river.starts, here.z + WATER_REACH):
			var away := Vector2(river.center(z) - here.x, z - here.z).length()
			if away < nearest:
				nearest = away
				middle = z
			z += 1.5
	for index in _water.size():
		var player := _water[index]
		if nearest > WATER_REACH:
			SoundKit.ease_to(player, 0.0, delta, 1.0)
			continue
		var z := clampf(middle + (index - 1) * 13.0, river.ends, river.starts)
		var spot := Vector3(river.center(z), river.level(z), z)
		var arrived := not player.playing
		player.position = spot if arrived else player.position.lerp(spot, 1.0 - exp(-2.5 * delta))
		var restless := 0.8 + 0.35 * _drift.get_noise_2d(_clock * 0.16, 70.0 + index * 9.0)
		SoundKit.ease_to(player, (0.75 if index == 1 else 0.5) * restless, delta, 1.5)


## The same for streams that wind: from the nearest place on any of them, and up and down that one. Louder where it falls.
func _play_streams(here: Vector3, delta: float) -> void:
	var spot := Vector2(here.x, here.z)
	var best: RiverRun = null
	var middle := 0
	for run in map.terrain.streams:
		var index := run.closest(spot)
		if best == null or run.points[index].distance_squared_to(spot) < best.points[middle].distance_squared_to(spot):
			best = run
			middle = index
	for index in _water.size():
		var player := _water[index]
		if best.points[middle].distance_to(spot) > WATER_REACH:
			SoundKit.ease_to(player, 0.0, delta, 1.0)
			continue
		var at := clampi(middle + (index - 1) * 6, 0, best.points.size() - 1)
		player.position = best.at(at) if not player.playing else player.position.lerp(best.at(at), 1.0 - exp(-2.5 * delta))
		var lively := clampf(best.halves[at] * 0.28, 0.25, 0.8) + smoothstep(0.03, 0.2, best.falls[at]) * 0.35
		SoundKit.ease_to(player, lively * (1.0 if index == 1 else 0.65) * (0.85 + 0.3 * _drift.get_noise_2d(_clock * 0.16, 70.0 + index * 9.0)), delta, 1.5)


# --- Fires, steam, humming things ---

## Gives the few nearest spots a voice, so a map may hold as many as it likes.
func _lend() -> void:
	var here := _ears()
	var near: Array[Node3D] = []
	for spot: Node3D in get_tree().get_nodes_in_group(&"sound_spots"):
		if map.is_ancestor_of(spot) and spot.is_visible_in_tree() and spot.global_position.distance_to(here) < float(spot.get_meta(&"reach")) * 1.15:
			near.append(spot)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_to(here) / float(a.get_meta(&"reach")) < b.global_position.distance_to(here) / float(b.get_meta(&"reach")))
	near = near.slice(0, SPOTS_AT_ONCE)
	for lent in _lent:
		if is_instance_valid(lent.spot) and near.has(lent.spot):
			near.erase(lent.spot)
		else:
			lent.spot = null
	for lent in _lent:
		if near.is_empty():
			return
		if lent.spot == null and not lent.player.playing:
			lent.spot = near.pop_front()
			lent.player.stream = SoundKit.bed(lent.spot.get_meta(&"sound"))
			var reach: float = lent.spot.get_meta(&"reach")
			lent.player.unit_size = reach * 0.2
			lent.player.max_distance = reach
			lent.player.pitch_scale = 0.92 + 0.16 * fposmod(lent.spot.global_position.x * 0.37 + lent.spot.global_position.z * 0.71, 1.0) # Each keeps its own voice.
			if lent.player.stream == null:
				lent.spot = null


func _play_spots(delta: float) -> void:
	for index in _lent.size():
		var lent := _lent[index]
		if not is_instance_valid(lent.spot) or not lent.spot.is_inside_tree():
			lent.spot = null
			SoundKit.ease_to(lent.player, 0.0, delta, 0.4)
			continue
		lent.player.global_position = lent.spot.global_position
		var alive := 0.85 + 0.3 * _drift.get_noise_2d(_clock * 0.4, 30.0 + index * 7.0)
		SoundKit.ease_to(lent.player, float(lent.spot.get_meta(&"loud")) * alive, delta, 0.8)


# --- Thunder ---

## The flash comes first and the sound follows, three seconds for each kilometre. A crack from close by and one or two
## rolls from farther along the bolt, each at its own pitch, make more kinds of thunder than anyone will remember.
func _thunder(way: Vector3, away: float) -> void:
	var close := 1.0 - smoothstep(550.0, 1100.0, away)
	var wait := away / SPEED_OF_SOUND
	if close > 0.35:
		_rolls.append({"wait": wait, "sound": "thunder/near", "loud": lerpf(-9.0, -2.0, close), "way": way})
	else:
		_rolls.append({"wait": wait, "sound": "thunder/far", "loud": -3.0, "way": way})
	for echo in randi_range(1, 2):
		_rolls.append({"wait": wait + randf_range(0.7, 2.2) * (echo + 1), "sound": "thunder/far", "loud": randf_range(-13.0, -7.0), "way": way.rotated(Vector3.UP, randf_range(-1.3, 1.3))})


func _roll(roll: Dictionary) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var player := SoundKit.play(roll.sound, camera.global_position + (roll.way as Vector3) * 40.0, float(roll.loud), randf_range(0.82, 1.06), 0.6, 60.0, &"Nature")
	if player != null:
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.attenuation_filter_cutoff_hz = 20500.0
		player.panning_strength = 0.5
		_duck = maxf(_duck, 1.0 if roll.sound == "thunder/near" else 0.4)
