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
const RING_COLORS: Array[Color] = [Color(1.0, 0.24, 0.16), Color(1.0, 0.76, 0.30), Color(0.55, 0.80, 1.0)]
const SECRET_COLOR := Color(0.62, 0.46, 0.95)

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
## Which way it faces, in radians.
var facing: float = 0.0
var squares: int = 1
var tall: float = 1.8

var _model: Node3D
var _speed: float = 0.0
var _walking_speed: float = 1.6
var _goal: Vector3 = Vector3.INF
var _marked: bool = false # Whether the DM screen is open.
var _chosen: bool = false
var _ring: Decal
var _shape := CollisionShape3D.new()
var _lift: float = 0.0
var _lifted: bool = false


## `look` is a CreatureModel or a CharacterModel.
func dress(look: Node3D) -> void:
	_model = look
	if look is CreatureModel:
		squares = (look as CreatureModel).squares
		tall = (look as CreatureModel).tall
		_walking_speed = (look as CreatureModel).walking_speed
	elif look is CharacterModel:
		_walking_speed = (look as CharacterModel).walk_speed(1.7)


func _ready() -> void:
	sync_to_physics = false
	var body := CylinderShape3D.new()
	body.radius = 0.35 if squares == 1 else squares * SQUARE * 0.36
	body.height = tall
	_shape.shape = body
	_shape.position.y = tall * 0.5
	add_child(_shape)
	add_child(_model)
	_ring = Decal.new()
	_ring.size = Vector3(squares * SQUARE, 2.4, squares * SQUARE)
	_draw_rings()
	_ring.texture_albedo = _ring_picture
	_ring.texture_emission = _ring_glow
	_ring.albedo_mix = 0.7
	_ring.upper_fade = 0.0001
	_ring.lower_fade = 0.0001
	add_child(_ring)
	rotation.y = facing
	_show_state()


## Shows or hides what only the DM may see: the ring, and creatures that are still a secret.
func mark(marked: bool, chosen: bool = false) -> void:
	_marked = marked
	_chosen = chosen
	_show_state()


func ring_color() -> Color:
	return SECRET_COLOR if secret else RING_COLORS[group]


## In the DM's hand it floats a little and nobody bumps into it.
func lift(up: bool) -> void:
	_lifted = up
	_shape.disabled = up
	if up:
		_goal = Vector3.INF


func put_at(place: Vector3) -> void:
	global_position = place
	_goal = Vector3.INF
	reset_physics_interpolation()


## Where it stands, or where it will once it gets there.
func place_now() -> Vector3:
	return global_position if _goal == Vector3.INF else _goal


## Walks there in a straight line, and stops at a wall or a drop.
func walk_to(place: Vector3) -> void:
	_goal = place


func enter() -> void:
	if _model is CreatureModel:
		(_model as CreatureModel).enter()


## Everything needed to make it again.
func state() -> Dictionary:
	var place := place_now()
	return {"number": number, "kind": kind, "title": title, "secret": secret, "facing": facing, "place": [place.x, place.y, place.z]}


func _physics_process(delta: float) -> void:
	var wanted := 0.0
	if _goal != Vector3.INF:
		var ahead := _goal - global_position
		ahead.y = 0.0
		if ahead.length() < 0.05:
			_goal = Vector3.INF
		else:
			facing = atan2(-ahead.x, -ahead.z)
			wanted = _walking_speed * clampf(ahead.length() * 1.5, 0.3, 1.0)
			var step := ahead.normalized() * minf(move_toward(_speed, wanted, delta * 3.0) * delta, ahead.length())
			var ground := _ground_after(step)
			if ground == Vector3.INF:
				_goal = Vector3.INF
				wanted = 0.0
			else:
				global_position = Vector3(ground.x, lerpf(global_position.y, ground.y, 1.0 - exp(-14.0 * delta)), ground.z)
	_speed = move_toward(_speed, wanted, delta * 3.0) if wanted > 0.0 else 0.0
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
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + reach, 1, [get_rid()])).is_empty():
		return Vector3.INF
	var top := chest + step
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (STEP * 2.0 + 0.15), 1, [get_rid()]))
	return Vector3.INF if hit.is_empty() else hit["position"]


func _show_state() -> void:
	if _ring == null:
		return
	visible = _marked or not secret
	# Asleep it cannot be bumped into either, so nobody finds a secret by walking.
	process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	_ring.visible = _marked
	_ring.modulate = ring_color()
	_ring.emission_energy = 1.6 if _chosen else 0.35
	for part: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		part.transparency = 0.45 if secret else 0.0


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
