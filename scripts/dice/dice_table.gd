class_name DiceTable
extends Node3D
## Throws dice onto the map. They have no numbers and are only there to look at: a random number generator decides each
## result as they are thrown. Once they lie still it rises out of each die (DiceNumbers), and then it is told. Models come from dice/, made by art/models/dice/build.py.

## Everybody has come to rest and shown its number. Each roll is how many sides the die has (x) and its result (y).
## A D100 is thrown as two dice, but has one result.
signal rolled(rolls: Array[Vector2i])

const KINDS: Array[int] = [2, 4, 6, 8, 10, 12, 20, 100]
const MOST: int = 20
## How big dice are, as a share of how far away the camera is, and the smallest and largest in metres from the middle to a corner.
const SIZE: float = 0.0275
const SMALLEST: float = 0.275
const LARGEST: float = 1.06
const BLACK := Color("0b0b0e")
const GOLD := Color("e8b04a")
## Seconds dice stay on the ground after they come to rest.
const STAY: float = 12.0
## Nobody waits longer than 3.5 seconds for them (a wish from Cinnjamin): after PATIENCE, dice that still roll are tipped onto their nearest side, which takes
## LAND seconds. So are those that stopped on an edge.
const PATIENCE: float = 3.15
const LAND: float = 0.35
## Seconds between the numbers of two dice, at most this long for all of them, and then a moment before the total.
const NEXT: float = 0.18
const ALL_SHOWN: float = 0.9
const HOLD: float = 0.45
## Dice are loaded, so nobody waits long for them: they fall this many times faster than other things, their weight sits this far
## toward one side (0 is the middle, 1 the side itself), and once they have touched the ground these slow their rolling and sliding.
const FALL: float = 2.0
const LOADED: float = 0.15
const ROLL_STOP: float = 0.5
const SLIDE_STOP: float = 0.35
## They stay together: this many die sizes from the middle (more for many dice) they roll freely, and beyond that whatever rolls
## outward is braked, more for each metre. Never pull them back in, or they circle like marbles in a bowl.
const FREE: float = 0.9
const BRAKE: float = 9.0
## A die turning slower than this, in radians a second, has lost its momentum and drops onto a side at once instead of creeping.
const SPENT: float = 2.6
## From this many seconds on they are slowed more and more, or they would creep down every slope.
const TIRED: float = 2.4
## Dice bump into the world and each other, but nothing else notices them.
const LAYER: int = 1 << 7

var is_rolling: bool = false
## Thrown by the DM for nobody else to see or hear.
var is_secret: bool = false

var _about: Dictionary = {}
var _meshes: Dictionary[int, Mesh] = {}
var _dice: Array[RigidBody3D] = []
var _kinds: Array[int] = [] # How many sides each of them has.
var _sides: Dictionary[int, PackedVector3Array] = {} # The middle of each side of each kind, for a die of size 1.
var _chance := RandomNumberGenerator.new() # Its own, so nothing that seeds random numbers for scenery can touch it.
var _rolls: Array[Vector2i] = [] # Decided as they are thrown, and told once they lie still.
var _owners: Array[int] = [] # Which of _rolls each die belongs to.
var _shown_for: float = -1.0 # Seconds since they came to rest, or below 0.
var _landing: float = -1.0 # Seconds until those that were tipped lie flat, or below 0.
var _lands_at: float = 0.0
var _people: Array[RID] = []
var _spot := Vector3.ZERO # Where they are thrown.
var _size: float = 0.5
var _time: float = 0.0
var _last_sound: float = 0.0


func _init() -> void:
	_chance.randomize()


## A fair result for a die with this many sides.
func pick(sides: int) -> int:
	return _chance.randi_range(1, sides)


## `wanted` says how many of each kind, such as {20: 1, 6: 2}. They come flying from the side of `camera`.
func throw(wanted: Dictionary[int, int], spot: Vector3, camera: Camera3D, people: Array[RID], secret: bool = false) -> void:
	clear()
	is_secret = secret
	_people = people
	_prepare()
	var kinds: Array[int] = []
	for sides in KINDS:
		for index in wanted.get(sides, 0):
			if kinds.size() < MOST:
				kinds.append(sides)
				_owners.append(_rolls.size())
				_rolls.append(Vector2i(sides, pick(sides)))
				if sides == 100:
					kinds.append(10)
					_owners.append(_rolls.size() - 1)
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
		var column := index % columns - (columns - 1) * 0.5
		var layer := index / columns
		die.position = from + (side * column + Vector3.UP * layer * 0.9 - ahead * layer * 0.3) * _size * 2.1
		die.basis = Basis(Quaternion(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized())
		add_child(die)
		var haste := sqrt(FALL / 2.0) # Whatever falls faster must also fly faster to land in the same place.
		die.linear_velocity = (ahead * (away * 0.7 + randf_range(-0.3, 0.3)) - side * column * 0.4 + side * randf_range(-0.3, 0.3) + Vector3.UP * randf_range(2.0, 3.0)) * haste
		die.angular_velocity = -side * randf_range(4.0, 8.0) + Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized() * randf_range(10.0, 15.0) # Mostly forward, so they roll the same way.
		die.reset_physics_interpolation()
	is_rolling = true
	_time = 0.0


## Takes all dice away at once.
func clear() -> void:
	is_rolling = false
	is_secret = false
	_rolls.clear()
	_owners.clear()
	_shown_for = -1.0
	_landing = -1.0
	_lands_at = 0.0
	for die in _dice:
		if is_instance_valid(die):
			die.queue_free()
	_dice.clear()
	_kinds.clear()


## How big the dice are, in metres from the middle to a corner.
func size() -> float:
	return _size


## The numbers to be seen: {result, places (of its dice), time (seconds since it began to rise, below 0 before that)}.
func shown() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if _shown_for < 0.0:
		return found
	for index in _rolls.size():
		found.append({"result": _rolls[index].y, "places": [], "time": _shown_for - index * _pause()})
	for index in _dice.size():
		found[_owners[index]]["places"].append(_dice[index].global_position)
	return found


func _pause() -> float:
	return minf(NEXT, ALL_SHOWN / maxi(_rolls.size(), 1))


func _physics_process(delta: float) -> void:
	if _shown_for >= 0.0:
		_shown_for += delta
		if is_rolling and _shown_for >= (_rolls.size() - 1) * _pause() + HOLD:
			is_rolling = false
			rolled.emit(_rolls.duplicate())
		return
	if not is_rolling:
		return
	_time += delta
	if _landing >= 0.0:
		_landing -= delta
		if _landing < 0.0:
			_shown_for = 0.0
		return
	for index in _dice.size():
		var die := _dice[index]
		if die.freeze:
			continue
		if _time > TIRED and die.angular_damp >= ROLL_STOP: # It has touched the ground.
			die.linear_damp = SLIDE_STOP * pow(_time / TIRED, 3.0) # Not their turning, or they would stop on an edge.
		var off := die.global_position - _spot
		if off.y < -6.0 or Vector2(off.x, off.z).length() > 14.0: # Rolled off a cliff or down a hill, so it is thrown again.
			die.global_position = _spot + Vector3(randf_range(-1.0, 1.0), 2.5, randf_range(-1.0, 1.0))
			die.linear_velocity = Vector3.ZERO
			die.reset_physics_interpolation()
			continue
		var out := Vector3(off.x, 0.0, off.z)
		var free := _size * FREE * sqrt(_dice.size())
		var outward := die.linear_velocity.dot(out.normalized())
		if out.length() > free and outward > 0.0:
			die.apply_central_force(-out.normalized() * minf((out.length() - free) * BRAKE * FALL, outward / delta) * die.mass)
		if _time >= PATIENCE or die.sleeping or (die.get_contact_count() > 0 and die.angular_velocity.length() < SPENT and die.linear_velocity.length() < SPENT * _size):
			_settle(index)
	if _dice.all(func(die: RigidBody3D) -> bool: return die.freeze):
		_landing = maxf(_lands_at - _time, 0.0)
		_leave()


## This die has rolled enough. The others may go on.
func _settle(index: int) -> void:
	_dice[index].freeze = true
	_tip(_dice[index], 10 if _kinds[index] == 100 else _kinds[index])


## Lays a die flat on the side that is nearest to the ground, or on the next one if it was still rolling.
func _tip(die: RigidBody3D, form: int) -> void:
	var rolls_on := die.linear_velocity * LAND * 0.4
	rolls_on = Vector3(rolls_on.x, 0.0, rolls_on.z).limit_length(_size)
	var turns_on := (die.angular_velocity * LAND * 0.4).limit_length(1.0)
	var ahead := die.global_basis if turns_on.length() < 0.02 else Basis(turns_on.normalized(), turns_on.length()) * die.global_basis
	var ground := _ground_under(die, rolls_on)
	if not ground.normal.is_normalized():
		return
	var over := ground.distance_to(die.global_position + rolls_on)
	if over > _size * 1.15 and _time < PATIENCE: # It rests on something else, such as another die or a railing.
		return
	var best := Vector3.ZERO
	var most := -INF
	for side in _sides_of(form):
		var down := -(ahead * side).normalized().dot(ground.normal)
		if down > most:
			most = down
			best = side
	if most > 0.998 and absf(over - best.length() * _size) < _size * 0.1:
		return
	var turned := Basis(Quaternion((ahead * best).normalized(), -ground.normal)) * ahead
	var from := die.global_basis.get_rotation_quaternion()
	var to := turned.get_rotation_quaternion()
	var place := die.global_position
	var lower := rolls_on + ground.normal * (best.length() * _size - over)
	var tipping := die.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tipping.tween_method(func(way: float) -> void:
		die.global_transform = Transform3D(Basis(from.slerp(to, way)), place + lower * way), 0.0, 1.0, LAND).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lands_at = _time + LAND


## The ground a die lies on, felt in three places so that a crack or a pebble does not count. Without a normal if there is none.
func _ground_under(die: RigidBody3D, beside: Vector3 = Vector3.ZERO) -> Plane:
	var space := get_world_3d().direct_space_state
	var found: Array[Vector3] = []
	for index in 3:
		var from := die.global_position + beside + Vector3.BACK.rotated(Vector3.UP, TAU * index / 3.0) * _size * 0.6 + Vector3.UP * _size * 0.5
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, 1, _people))
		if hit.is_empty():
			return Plane()
		found.append(hit["position"])
	var normal := (found[1] - found[0]).cross(found[2] - found[0]).normalized()
	if normal.y < 0.0:
		normal = -normal
	return Plane(normal, found[0]) if normal.y > 0.6 else Plane()


## All lie still. After a while they shrink away.
func _leave() -> void:
	for die in _dice:
		var leaving := die.create_tween()
		leaving.tween_interval(STAY)
		leaving.tween_property(die.get_child(0), "scale", Vector3.ONE * 0.001, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		leaving.tween_callback(die.hide)


## As far from one place toward another as nothing is in the way.
func _free_toward(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, people: Array[RID]) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, people))
	if hit.is_empty():
		return to
	return from + from.direction_to(to) * maxf(from.distance_to(hit["position"]) - _size * 1.5, 0.0)


func _make(sides: int) -> RigidBody3D:
	var form := 10 if sides == 100 else sides # The two dice of a D100 look alike.
	var die := RigidBody3D.new()
	die.collision_layer = LAYER
	die.collision_mask = 1 | LAYER
	die.mass = 1.0
	die.gravity_scale = FALL
	die.angular_damp = 1.2
	die.linear_damp = 0.25
	die.continuous_cd = true
	die.contact_monitor = true
	die.max_contacts_reported = 2
	var feel := PhysicsMaterial.new()
	feel.bounce = 0.52
	feel.friction = 1.0
	die.physics_material_override = feel
	var look := MeshInstance3D.new()
	look.mesh = _meshes[form]
	look.scale = Vector3.ONE * _size
	die.add_child(look)
	var points := PackedVector3Array()
	for corner: Array in _about["d%d" % form]:
		points.append(Vector3(corner[0], corner[1], corner[2]) * _size)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	die.add_child(collision)
	die.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var sides_of := _sides_of(form)
	die.center_of_mass = sides_of[randi() % sides_of.size()] * _size * LOADED
	die.body_entered.connect(func(other: Node) -> void:
		_knock_sound(die)
		if not other is RigidBody3D: # The ground, and not another die in the air.
			die.angular_damp = ROLL_STOP
			die.linear_damp = SLIDE_STOP)
	_dice.append(die)
	_kinds.append(sides)
	return die


## The middle of every side: three corners make one if no other corner lies beyond them.
func _sides_of(form: int) -> PackedVector3Array:
	if _sides.has(form):
		return _sides[form]
	var corners: Array[Vector3] = []
	for corner: Array in _about["d%d" % form]:
		corners.append(Vector3(corner[0], corner[1], corner[2]))
	var found := PackedVector3Array()
	if corners.size() > 20: # A coin, whose rim is no side.
		var box := AABB(corners[0], Vector3.ZERO)
		for corner in corners:
			box = box.expand(corner)
		var thin := Vector3.ZERO
		thin[box.size.min_axis_index()] = box.size[box.size.min_axis_index()] * 0.5
		found = PackedVector3Array([thin, -thin])
	for a in corners.size() if found.is_empty() else 0:
		for b in range(a + 1, corners.size()):
			for c in range(b + 1, corners.size()):
				var out := (corners[b] - corners[a]).cross(corners[c] - corners[a]).normalized()
				if out.is_zero_approx():
					continue
				var far := out.dot(corners[a])
				if far < 0.0:
					out = -out
					far = -far
				if corners.all(func(one: Vector3) -> bool: return out.dot(one) < far + 0.001) and not Array(found).any(func(one: Vector3) -> bool: return one.is_equal_approx(out * far)):
					found.append(out * far)
	_sides[form] = found
	return found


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
	gold.emission_enabled = true # The edges can be seen in the dark, too.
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
