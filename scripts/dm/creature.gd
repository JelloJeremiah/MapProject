class_name Creature
extends AnimatableBody3D
## Somebody or something the DM has put on the map: a monster, an NPC or a stand-in.
## Only the DM screen makes, moves and removes them.

enum Group { MONSTER, PERSON, STAND_IN }

## One square of the table, in metres. Five feet.
const SQUARE: float = 1.5
const TURN: float = 6.0
## How high a step it walks up or down without stopping.
const STEP: float = 0.9
## Metres it still walks. Anything farther it runs.
const WALKS: float = SQUARE * 1.6
const RING_COLORS: Array[Color] = [Color(1.0, 0.24, 0.16), Color(1.0, 0.76, 0.30), Color(0.55, 0.80, 1.0)]
const SECRET_COLOR := Color(0.62, 0.46, 0.95)
const WAITING_COLOR := Color(0.30, 0.82, 0.76)

static var _ring_picture: ImageTexture
static var _ring_glow: ImageTexture

## A number of its own, so undo can find it again.
var number: int = 0
## Its name in the list on the DM screen, such as "Thornmaw".
var kind: String = ""
var title: String = ""
var group: Group = Group.MONSTER
## Seen only on the DM screen.
var secret: bool = false:
	set(value):
		secret = value
		_show_state()
## The encounter it was prepared for, or nothing.
var encounter: String = ""
## On whose side it fights: "hero", "foe" or "none". Without a choice, whoever belongs to the encounter is a foe, and others only stand by.
var side: String = ""
## Its encounter has not started yet, so only the DM screen shows it.
var waiting: bool = false:
	set(value):
		if value != waiting:
			waiting = value
			_show_state()
## In a fight everybody sees the ring, not only the DM.
var fighting: bool = false:
	set(value):
		if value != fighting:
			fighting = value
			_show_state()
## Which way it faces, in radians.
var facing: float = 0.0
var squares: int = 1
var tall: float = 1.8
var sheet := CharacterSheet.starting(null, true)

var _model: Node3D
var _speed: float = 0.0
var _walking_speed: float = 1.6
var _running_speed: float = 3.0
var _hurries: bool = false # It has more than a step or two to go, so it runs.
var _goal: Vector3 = Vector3.INF
var _way: Array[Vector3] = [] # Places to pass after that one.
var _is_sure: bool = false # The way was found on the grid, so nothing needs to be felt for.
var _marked: bool = false # Whether the DM screen is open.
var _chosen: bool = false
var _ring: Decal
var _shape := CollisionShape3D.new()
var _lift: float = 0.0
var _lifted: bool = false


## `look` is a CreatureModel or a CharacterModel.
func dress(look: Node3D) -> void:
	_model = look
	if look is CreatureModel or look is CharacterModel:
		sheet = CharacterSheet.starting(look.get(&"sheet") as CharacterSheet, true)
		sheet.apply(Rulebook.start_of(kind))
	if look is CreatureModel:
		squares = (look as CreatureModel).squares
		tall = (look as CreatureModel).tall
		_walking_speed = (look as CreatureModel).walking_speed
		_running_speed = (look as CreatureModel).running_speed
	elif look is CharacterModel:
		_walking_speed = (look as CharacterModel).walk_speed(1.7)
		_running_speed = minf((look as CharacterModel).run_speed(4.8), 5.5)


func _ready() -> void:
	sync_to_physics = false
	var body := CylinderShape3D.new()
	body.radius = 0.35 if squares == 1 else squares * SQUARE * 0.36
	body.height = tall
	_shape.shape = body
	_shape.position.y = tall * 0.5
	add_child(_shape)
	add_child(_model)
	_ring = new_ring(squares)
	add_child(_ring)
	rotation.y = facing
	_show_state()


## Shows or hides what only the DM may see: the ring, and creatures that are still a secret.
func mark(marked: bool, chosen: bool = false) -> void:
	_marked = marked
	_chosen = chosen
	_show_state()


func ring_color() -> Color:
	return SECRET_COLOR if secret else (WAITING_COLOR if waiting else RING_COLORS[group])


## Whether the players cannot see it.
func is_hidden() -> bool:
	return secret or waiting


## A ring on the ground around somebody this many squares wide.
static func new_ring(wide: int) -> Decal:
	_draw_rings()
	var ring := Decal.new()
	ring.size = Vector3(wide * SQUARE, 1.3, wide * SQUARE) # Low, or it paints itself onto whoever stands in it.
	ring.texture_albedo = _ring_picture
	ring.texture_emission = _ring_glow
	ring.albedo_mix = 0.7
	ring.upper_fade = 0.0001
	ring.lower_fade = 0.0001
	ring.normal_fade = 0.6 # Only on the ground, not up the sides of whoever stands in it.
	return ring


## In the DM's hand it floats a little and nobody bumps into it.
func lift(up: bool) -> void:
	_lifted = up
	_shape.disabled = up
	if up:
		_stop()


func put_at(place: Vector3) -> void:
	global_position = place
	_stop()
	reset_physics_interpolation()


## Where it stands, or where it will once it gets there.
func place_now() -> Vector3:
	if _goal == Vector3.INF:
		return global_position
	return _goal if _way.is_empty() else _way[-1]


## Walks there in a straight line, and stops at a wall or a drop.
func walk_to(place: Vector3) -> void:
	_stop()
	_goal = place
	_hurries = _left_to_go() > WALKS


## Walks past each of these places in turn, along a way already known to be free.
func walk_along(places: Array[Vector3]) -> void:
	_stop()
	_way = places.duplicate()
	_goal = _way.pop_front()
	_is_sure = true
	_hurries = _left_to_go() > WALKS


func is_walking() -> bool:
	return _goal != Vector3.INF


## Metres still to go.
func _left_to_go() -> float:
	var left := Vector2(_goal.x - global_position.x, _goal.z - global_position.z).length()
	var from := _goal
	for place in _way:
		left += Vector2(place.x - from.x, place.z - from.z).length()
		from = place
	return left


func _stop() -> void:
	_goal = Vector3.INF
	_way.clear()
	_is_sure = false


## Shows its attack, if it has one. For looks only: nobody is hurt.
func strike() -> void:
	if _model is CreatureModel and not is_walking():
		(_model as CreatureModel).strike()


## Shows what it does in its turn: strike, shoot, cast, use or guard.
func show_deed(what: StringName) -> void:
	if _model is CharacterModel:
		(_model as CharacterModel).show_deed(what)
	elif what in [&"strike", &"shoot", &"cast"]:
		strike()


func side_in(fight: String) -> Battle.Side:
	match side:
		"hero":
			return Battle.Side.HEROES
		"foe":
			return Battle.Side.FOES
		"none":
			return Battle.Side.NOBODY
	return Battle.Side.FOES if encounter == fight and fight != "" else Battle.Side.NOBODY


func enter() -> void:
	if _model is CreatureModel:
		(_model as CreatureModel).enter()


## Everything needed to make it again.
func state() -> Dictionary:
	var place := place_now()
	return {"number": number, "kind": kind, "title": title, "secret": secret, "encounter": encounter, "side": side, "facing": facing, "place": [place.x, place.y, place.z], "sheet": sheet.state()}


func _physics_process(delta: float) -> void:
	var wanted := 0.0
	var pace := _running_speed if _hurries else _walking_speed
	var push := pace * 2.2 # How quickly it gets up to speed.
	if _goal != Vector3.INF:
		var ahead := _goal - global_position
		ahead.y = 0.0
		if ahead.length() < (0.05 if _way.is_empty() else 0.15):
			if not _way.is_empty():
				_goal = _way.pop_front()
				wanted = _speed
			else:
				if _is_sure:
					global_position = _goal
				_stop()
		else:
			facing = atan2(-ahead.x, -ahead.z)
			wanted = clampf(sqrt(2.0 * push * 0.7 * _left_to_go()), pace * 0.25, pace) # Slows down in time to stop there.
			var step := ahead.normalized() * minf(move_toward(_speed, wanted, delta * push) * delta, ahead.length())
			var ground := _ground_after(step)
			if ground == Vector3.INF:
				_stop()
				wanted = 0.0
			else:
				global_position = Vector3(ground.x, lerpf(global_position.y, ground.y, 1.0 - exp(-14.0 * delta)), ground.z)
	_speed = move_toward(_speed, wanted, delta * push) if wanted > 0.0 else 0.0
	rotation.y = lerp_angle(rotation.y, facing, 1.0 - exp(-TURN * delta))
	_model.call(&"animate", _speed, true, delta)
	_lift = lerpf(_lift, 0.35 if _lifted else 0.0, 1.0 - exp(-12.0 * delta))
	if _model is not Figurine or _speed == 0.0:
		_model.position.y = _lift


## The ground one step on, or INF where a wall, a drop or somebody is in the way.
func _ground_after(step: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3.UP * (STEP + 0.15)
	var reach := step.normalized() * ((_shape.shape as CylinderShape3D).radius + step.length())
	if not _is_sure and not space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + reach, 1, [get_rid()])).is_empty():
		return Vector3.INF
	var top := chest + step
	var passed: Array[RID] = [get_rid()]
	var hit: Dictionary = {}
	for index in 5: # Nobody climbs over anybody's head.
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (STEP * 2.0 + 0.15), 1, passed))
		if hit.is_empty() or not (hit["collider"] is Creature or hit["collider"] is CharacterBody3D):
			break
		passed.append((hit["collider"] as CollisionObject3D).get_rid())
	if hit.is_empty():
		return Vector3(top.x, _goal.y, top.z) if _is_sure else Vector3.INF
	return hit["position"]


func _show_state() -> void:
	if _ring == null:
		return
	visible = _marked or not is_hidden()
	# Asleep it cannot be bumped into either, so nobody finds a secret by walking.
	process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	_ring.visible = _marked or fighting
	_ring.modulate = ring_color()
	_ring.emission_energy = 1.6 if _chosen else 0.35
	for part: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		part.transparency = 0.45 if is_hidden() else 0.0


## One picture for the color, and one for the glow, which knows only brightness and no transparency.
static func _draw_rings() -> void:
	if _ring_picture != null:
		return
	var size := 256
	var picture := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var glow := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var away := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(size, size) * 0.5) / (size * 0.5)
			var line := smoothstep(0.84, 0.87, away) * (1.0 - smoothstep(0.94, 0.97, away))
			var inside := 0.14 * smoothstep(0.2, 0.9, away) * (1.0 - smoothstep(0.90, 0.95, away))
			var amount := maxf(line, inside)
			picture.set_pixel(x, y, Color(1.0, 1.0, 1.0, amount))
			glow.set_pixel(x, y, Color(amount, amount, amount, 1.0))
	picture.generate_mipmaps()
	glow.generate_mipmaps()
	_ring_picture = ImageTexture.create_from_image(picture)
	_ring_glow = ImageTexture.create_from_image(glow)
