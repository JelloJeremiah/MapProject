class_name DiceTable
extends Node3D
## Throws real dice onto the map and reads the numbers they show. Models and numbers come from dice/, made by
## art/models/dice/build.py. Every die starts out turned at random, so each number is as likely as any other.

## Everybody has come to rest. Each roll is how many sides the die has (x) and the number it shows (y).
## A D100 is two dice: one with tens (00 to 90) and a D10, which are added up. So 00 and 10 is 10, and 90 and 10 is 100.
signal rolled(rolls: Array[Vector2i])

const KINDS: Array[int] = [2, 4, 6, 8, 10, 12, 20, 100]
const MOST: int = 20
## How big dice are, as a share of how far away the camera is, and the smallest and largest in metres from the middle to a corner.
const SIZE: float = 0.022
const SMALLEST: float = 0.22
const LARGEST: float = 0.85
const BLACK := Color("0b0b0e")
const GOLD := Color("e8b04a")
## Seconds dice stay on the ground after they are read.
const STAY: float = 12.0
## Dice that still roll after this many seconds are read as they are.
const PATIENCE: float = 7.0
## Dice bump into the world and each other, but nothing else notices them.
const LAYER: int = 1 << 7
## How squarely a number must face up to count. Less is a die leaning on something, which gets a knock.
const SQUARELY: float = 0.93

var is_rolling: bool = false
## Thrown by the DM for nobody else to see or hear.
var is_secret: bool = false

var _about: Dictionary = {}
var _meshes: Dictionary[int, Mesh] = {}
var _dice: Array[RigidBody3D] = []
var _sides: Dictionary[RigidBody3D, int] = {}
var _knocks: Dictionary[RigidBody3D, int] = {}
var _partners: Dictionary[RigidBody3D, RigidBody3D] = {} # For the tens of a D100, the D10 beside it.
var _spot := Vector3.ZERO # Where they are thrown.
var _size: float = 0.5
var _time: float = 0.0
var _still: float = 0.0
var _last_sound: float = 0.0


## `wanted` says how many of each kind, such as {20: 1, 6: 2}. They come flying from the side of `camera`.
func throw(wanted: Dictionary[int, int], spot: Vector3, camera: Camera3D, people: Array[RID], secret: bool = false) -> void:
	clear()
	is_secret = secret
	_prepare()
	var kinds: Array[int] = []
	for sides in KINDS:
		for index in wanted.get(sides, 0):
			if kinds.size() < MOST:
				kinds.append(sides)
				if sides == 100:
					kinds.append(10)
	if kinds.is_empty():
		return
	_size = clampf(camera.global_position.distance_to(spot) * SIZE, SMALLEST, LARGEST)
	var ahead := -camera.global_basis.z
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized() if Vector2(ahead.x, ahead.z).length() > 0.05 else camera.global_basis.y * Vector3(1.0, 0.0, 1.0)
	var side := ahead.cross(Vector3.UP).normalized()
	var space := get_world_3d().direct_space_state
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.2, spot + Vector3.DOWN * 20.0, 1, people))
	_spot = spot if down.is_empty() else down["position"]
	# From high up and from the camera's side, but never through a roof or a wall.
	var middle := _spot + Vector3.UP * (_size + 0.3)
	var from := _free_toward(space, middle, middle + Vector3.UP * 4.5, people)
	from = _free_toward(space, from, from - ahead * 5.0, people)
	var away := from.distance_to(middle)
	var columns := ceili(sqrt(kinds.size()))
	for index in kinds.size():
		var die := _make(kinds[index])
		if index > 0 and kinds[index - 1] == 100:
			_partners[_dice[index - 1]] = die
		var column := index % columns - (columns - 1) * 0.5
		var layer := index / columns
		die.position = from + (side * column + Vector3.UP * layer * 0.9 - ahead * layer * 0.3) * _size * 2.1
		die.basis = Basis(Quaternion(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized()) # Any way around is as likely.
		add_child(die)
		die.linear_velocity = ahead * (away * 1.1 + randf_range(0.0, 1.5)) + side * randf_range(-1.0, 1.0) + Vector3.UP * randf_range(-1.0, 0.8)
		die.angular_velocity = Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized() * randf_range(9.0, 16.0)
		die.reset_physics_interpolation()
	is_rolling = true
	_time = 0.0
	_still = 0.0


## Takes all dice away at once.
func clear() -> void:
	is_rolling = false
	is_secret = false
	_partners.clear()
	for die in _dice:
		if is_instance_valid(die):
			die.queue_free()
	_dice.clear()
	_sides.clear()
	_knocks.clear()


## The number a die shows, or would if it were set down straight.
func number_on(die: RigidBody3D) -> int:
	return _look_at(die)[0]


func _physics_process(delta: float) -> void:
	if not is_rolling:
		return
	_time += delta
	var moving := false
	for die in _dice:
		var off := die.global_position - _spot
		if off.y < -6.0 or Vector2(off.x, off.z).length() > 14.0: # Rolled off a cliff or down a hill, so it is thrown again.
			die.global_position = _spot + Vector3(randf_range(-1.0, 1.0), 2.5, randf_range(-1.0, 1.0))
			die.linear_velocity = Vector3.ZERO
			die.reset_physics_interpolation()
			moving = true
		elif not die.sleeping and (die.linear_velocity.length() > 0.12 or die.angular_velocity.length() > 0.25):
			moving = true
	_still = 0.0 if moving else _still + delta
	if _time < PATIENCE:
		if _still < 0.2:
			return
		var knocked := false
		for die in _dice:
			if _look_at(die)[1] < SQUARELY and _knocks.get(die, 0) < 3:
				_knocks[die] = _knocks.get(die, 0) + 1
				die.sleeping = false
				die.linear_velocity = Vector3(randf_range(-1.0, 1.0), 4.0, randf_range(-1.0, 1.0))
				die.angular_velocity = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 9.0
				knocked = true
		if knocked:
			_still = 0.0
			return
	_finish()


func _finish() -> void:
	is_rolling = false
	var rolls: Array[Vector2i] = []
	for die in _dice:
		die.freeze = true # Nobody walking by changes the result.
		if _partners.has(die):
			rolls.append(Vector2i(100, number_on(die) + number_on(_partners[die])))
		elif not die in _partners.values():
			rolls.append(Vector2i(_sides[die], number_on(die)))
		var leaving := die.create_tween()
		leaving.tween_interval(STAY)
		leaving.tween_property(die.get_child(0), "scale", Vector3.ONE * 0.001, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		leaving.tween_callback(die.hide)
	rolled.emit(rolls)


## The number facing up most, and how squarely (1 is exactly) it does, given the slope it lies on.
func _look_at(die: RigidBody3D) -> Array:
	var up := Vector3.UP
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(die.global_position, die.global_position + Vector3.DOWN * _size * 2.5, 1))
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7:
		up = hit["normal"]
	var best := 0
	var most := -2.0
	for number: Dictionary in _about["d%d" % _sides[die]]["numbers"]:
		var way := die.global_basis.orthonormalized() * Vector3(number["way"][0], number["way"][1], number["way"][2])
		if way.dot(up) > most:
			most = way.dot(up)
			best = int(number["value"])
	return [best, most]


## As far from one place toward another as nothing is in the way.
func _free_toward(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, people: Array[RID]) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, people))
	if hit.is_empty():
		return to
	return from + from.direction_to(to) * maxf(from.distance_to(hit["position"]) - _size * 1.5, 0.0)


func _make(sides: int) -> RigidBody3D:
	var die := RigidBody3D.new()
	die.collision_layer = LAYER
	die.collision_mask = 1 | LAYER
	die.mass = 1.0
	die.gravity_scale = 2.0 # Big dice would seem to float.
	die.angular_damp = 1.2
	die.linear_damp = 0.25
	die.continuous_cd = true
	die.contact_monitor = true
	die.max_contacts_reported = 2
	var feel := PhysicsMaterial.new()
	feel.bounce = 0.32
	feel.friction = 0.8
	die.physics_material_override = feel
	var look := MeshInstance3D.new()
	look.mesh = _meshes[sides]
	look.scale = Vector3.ONE * _size
	die.add_child(look)
	var points := PackedVector3Array()
	for corner: Array in _about["d%d" % sides]["corners"]:
		points.append(Vector3(corner[0], corner[1], corner[2]) * _size)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	die.add_child(collision)
	die.body_entered.connect(func(_other: Node) -> void: _knock_sound(die))
	_dice.append(die)
	_sides[die] = sides
	return die


func _knock_sound(die: RigidBody3D) -> void:
	var speed := die.linear_velocity.length()
	if is_secret or speed < 0.6 or _time - _last_sound < 0.04 and _time >= _last_sound:
		return
	_last_sound = _time
	SoundKit.play("steps/tile_walk", die.global_position, lerpf(-14.0, 0.0, clampf(speed / 9.0, 0.0, 1.0)), 1.7, 1.5, 6.0)


func _prepare() -> void:
	if not _meshes.is_empty():
		return
	_about = JSON.parse_string(FileAccess.get_file_as_string("res://dice/dice.json"))
	var black := StandardMaterial3D.new()
	black.albedo_color = BLACK
	black.roughness = 0.2
	black.metallic_specular = 0.7
	var gold := StandardMaterial3D.new()
	gold.albedo_color = GOLD
	gold.metallic = 0.6
	gold.roughness = 0.35
	gold.emission_enabled = true # The numbers can be read in the dark, too.
	gold.emission = GOLD
	gold.emission_energy_multiplier = 0.8
	var scene := (load("res://dice/dice.glb") as PackedScene).instantiate()
	for part: MeshInstance3D in scene.find_children("d*", "MeshInstance3D", true, false):
		var mesh := part.mesh.duplicate() as Mesh
		for surface in mesh.get_surface_count():
			var is_gold := part.mesh.surface_get_material(surface).resource_name.begins_with("Gold")
			mesh.surface_set_material(surface, gold if is_gold else black)
		_meshes[int(String(part.name).trim_prefix("d"))] = mesh
	scene.free()
