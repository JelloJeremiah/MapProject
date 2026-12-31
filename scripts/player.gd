class_name Player
extends CharacterBody3D
## A character that walks, runs and jumps. It does not read the keyboard itself:
## something else sets [member move_direction] and calls [method request_jump].

## Someone begins to change into the character of this folder.
signal form_changed(folder: String)
## A gun went off, with this much of a kick.
signal fired(kick: float)

@export_group("Speed")
## Walking speed, in metres per second.
@export_range(1.0, 10.0, 0.1) var walk_speed: float = 2.0
## Running speed, in metres per second.
@export_range(2.0, 20.0, 0.1) var run_speed: float = 4.8
## How quickly the character reaches full speed and stops. Higher is snappier.
@export_range(5.0, 100.0, 1.0) var acceleration: float = 16.0
## How much control there is in mid-air. 0 is none, 1 is the same as on the ground.
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.35
## How quickly the character turns to face where it is going.
@export_range(1.0, 30.0, 0.5) var turn_speed: float = 8.0

@export_group("Swimming")
## Swimming speed, in metres per second, and the same while holding the run key.
@export_range(0.5, 5.0, 0.1) var swim_speed: float = 1.3
@export_range(0.5, 8.0, 0.1) var fast_swim_speed: float = 2.3

@export_group("Jump")
## Jump height, in metres.
@export_range(0.3, 5.0, 0.1) var jump_height: float = 1.3
## Pull of gravity. Higher feels heavier, lower feels floatier.
@export_range(5.0, 50.0, 0.5) var gravity: float = 20.0
## Extra speed gained by jumping while moving. 0.2 is a fifth more, so jumps go forward and not only up.
@export_range(0.0, 1.0, 0.01) var jump_push: float = 0.2
## The least speed a jump sets off with when a direction is held, in metres per second. Makes a jump from standing or walking go somewhere.
@export_range(0.0, 8.0, 0.1) var hop_speed: float = 2.8
## How much speed is kept in the air, and for a moment after landing while still moving on. 0 is none, 1 is all of it.
@export_range(0.0, 1.0, 0.05) var momentum: float = 0.9

## Forgiveness windows, in seconds, for pressing jump slightly late or early.
const COYOTE_TIME: float = 0.1
const JUMP_BUFFER: float = 0.12
## How close something must be to use it, in metres.
const REACH: float = 2.4
## How long momentum lasts after touching down, in seconds.
const CARRY_TIME: float = 0.35
## A shot asked for while the gun is still coming up goes off once it is there, within this many seconds.
const SHOT_BUFFER: float = 0.6
## How long the gun stays raised after a shot from the hip, in seconds.
const STAYS_UP: float = 1.3
## How far the legs turn away from the aim when walking sideways, in radians.
const MOST_ASIDE: float = 1.1
## How far down the ground still holds the feet, as set on the scene.
const SNAP: float = 0.3
const FALL_LIMIT: float = -30.0
## How deep a swimmer's feet hang below the water, and from where on somebody swims instead of wading, in metres.
const FLOAT_DEPTH: float = 1.42
const SWIM_FROM: float = 1.3
## How far above the water somebody can pull themselves up: onto a pier, a rock or a quay.
const CLIMB: float = 1.9
## For those who run on water: the slowest speed that carries them (metres per second), how deep their soles dip in,
## from how deep they still rise to the surface, and how fast.
const CARRIES_FROM: float = 4.0
const DIP: float = 0.06
const RISES_FROM: float = 1.2
const RISE: float = 4.0

## Flat direction to move in, with a length from 0 to 1.
var move_direction: Vector3 = Vector3.ZERO
var wants_run: bool = false
## While riding: x steers from -1 (left) to 1 (right), y is the throttle, negative to brake.
var drive_input: Vector2 = Vector2.ZERO
var wants_brake: bool = false
## Whether to raise the gun, and at what point in the world. Only characters with guns do.
var wants_aim: bool = false
var aim_point: Vector3 = Vector3.ZERO
## Which of the elements the gun is loaded with, in the order of ShotElement.ORDER.
var element: int = 0
## What the character is riding, if anything.
var vehicle: Vehicle
## The map's land, which knows whether there is a lake to swim in.
var land: MapLand
var swimming: bool = false
var spawn_position: Vector3 = Vector3.ZERO
## The numbers of the character being played. DmScreen looks after it.
var sheet := CharacterSheet.new()

var _climbing: float = 0.0 # Seconds left of pulling up out of the water.
var _until_stroke: float = 0.0
var _suit: SuitUp # While changing form.
var _jump_requested_for: float = 0.0
var _shot_wanted_for: float = 0.0
var _until_shot: float = 0.0
var _stays_up: float = 0.0
var _time_since_ground: float = 0.0
var _carry_left: float = 0.0
var _on_water: bool = false # Running across it.
var _air_jumps: int = 0 # Used since the feet last touched something.
var _left_from: float = 0.0 # Height of the last ground.
var _built: float = 0.0 # The speed a sprint has built up to.
var _turning: Tween
var _facing_goal: float = 0.0

@onready var _model: CharacterModel = $Model


func _ready() -> void:
	add_to_group(&"wades") # Water answers to everyone in this group.


## True when the feet are on the ground. Brief gaps, such as walking over a bump, do not count as leaving it.
func is_grounded() -> bool:
	if vehicle != null:
		return vehicle.is_grounded
	if swimming:
		return false
	return is_on_floor() or _on_water or (_time_since_ground < 0.12 and velocity.y <= 0.5)


## Changes who is seen. Position, speed and direction stay the same.
func wear(character: PackedScene) -> void:
	if _suit != null:
		_suit.finish()
	var next := character.instantiate() as CharacterModel
	next.rotation = _model.rotation
	remove_child(_model)
	_model.queue_free()
	_model = next
	_model.name = "Model"
	add_child(_model)
	if vehicle != null:
		vehicle.seat_rider()


## Characters with a second form change into it, or back. Pressing again hurries it along.
func change_form() -> void:
	if _suit != null:
		_suit.hurry()
		return
	if vehicle != null or not is_grounded() or _model.other_form == "":
		return
	var folder := _model.other_form
	var next := (load("res://characters/%s/%s.tscn" % [folder, folder]) as PackedScene).instantiate() as CharacterModel
	next.rotation = _model.rotation
	var last := _model
	last.name = "LastModel"
	next.name = "Model"
	add_child(next)
	_model = next
	_suit = SuitUp.new()
	_suit.name = "SuitUp"
	_suit.done.connect(func() -> void: _suit = null)
	add_child(_suit)
	_suit.begin(last, next)
	form_changed.emit(folder)


## The change of form that is going on, if any.
func suit() -> SuitUp:
	return _suit


func model() -> CharacterModel:
	return _model


## The nearest thing in the group "interactable" within reach, or what is being ridden.
func _usable() -> Node3D:
	if vehicle != null:
		return vehicle
	var best: Node3D = null
	var nearest := REACH
	for thing: Node3D in get_tree().get_nodes_in_group(&"interactable"):
		var away := thing.global_position.distance_to(global_position)
		if away < nearest:
			nearest = away
			best = thing
	return best


## What the screen should offer to do here. Empty when there is nothing.
func prompt() -> String:
	var thing := _usable()
	return thing.call(&"prompt_for", self) if thing != null else ""


func interact() -> void:
	var thing := _usable()
	if thing != null:
		thing.call(&"interact", self)


## The vehicle moves the character from here on, until [method end_ride].
func begin_ride(what: Vehicle) -> void:
	if _suit != null:
		_suit.finish()
	vehicle = what
	swimming = false
	_model.swims = false
	_model.aim_gun(false, aim_point)
	_model.show_gun(false) # Both hands are needed.
	velocity = Vector3.ZERO
	drive_input = Vector2.ZERO
	wants_brake = false
	($Collision as CollisionShape3D).disabled = true


func end_ride() -> void:
	var facing := _model.global_basis.get_euler().y
	vehicle = null
	velocity = Vector3.ZERO
	_model.transform = Transform3D(Basis(Vector3.UP, facing), Vector3.ZERO)
	($Collision as CollisionShape3D).disabled = false


## 0 at everyone's running speed or below, 1 when a faster character is at full speed.
func rush() -> float:
	var fast := _model.run_speed(run_speed)
	if vehicle != null or fast <= run_speed or _model.speed_rush <= 0.0:
		return 0.0
	return smoothstep(run_speed * 0.9, fast * 0.98, Vector2(velocity.x, velocity.z).length()) * _model.speed_rush


## Summons a gun or sends it away.
func toggle_gun() -> void:
	if vehicle == null and _suit == null and not swimming:
		_model.show_gun(not _model.gun_out())


func switch_gun() -> void:
	if vehicle == null:
		_model.switch_gun()


func is_aiming() -> bool:
	return (wants_aim or _stays_up > 0.0) and vehicle == null and not swimming and _model.has_guns()


## Fires as soon as the gun is up. Does nothing without one in the hand.
func request_shot() -> void:
	if vehicle == null and _suit == null and not swimming and _model.gun_out():
		_shot_wanted_for = SHOT_BUFFER
		_stays_up = maxf(_stays_up, STAYS_UP)


func choose_element(index: int) -> void:
	index = posmod(index, ShotElement.ORDER.size())
	if index == element:
		return
	element = index
	if _model.gun_out():
		_model.choose_element(ShotElement.all()[element])


func _shoot(delta: float) -> void:
	if _model.gun_out():
		_model.choose_element(ShotElement.all()[element], false) # Also for a gun that was only just summoned.
	_until_shot = maxf(_until_shot - delta, 0.0)
	_stays_up = maxf(_stays_up - delta, 0.0)
	if _shot_wanted_for > 0.0 and _until_shot <= 0.0 and is_aiming() and _model.gun_ready():
		var what := ShotElement.all()[element]
		_shot_wanted_for = 0.0
		_until_shot = what.pause
		_model.fire_gun(what, aim_point, self)
		fired.emit(what.kick)
	_shot_wanted_for = maxf(_shot_wanted_for - delta, 0.0)


func running_speed() -> float:
	return _model.run_speed(run_speed)


func request_jump() -> void:
	_jump_requested_for = JUMP_BUFFER


## Turns on the spot, for looks.
func turn_by(angle: float) -> void:
	_facing_goal = (_facing_goal if _turning != null and _turning.is_running() else _model.rotation.y) + angle
	if _turning != null:
		_turning.kill()
	_turning = create_tween().set_trans(Tween.TRANS_SINE)
	_turning.tween_property(_model, ^"rotation:y", _facing_goal, 0.3)


func place_at(point: Vector3) -> void:
	if vehicle != null:
		vehicle.release_rider()
	spawn_position = point
	global_position = point
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if vehicle != null:
		_jump_requested_for = 0.0
		return
	if _suit != null: # Rooted to the spot until it is done.
		move_direction = Vector3.ZERO
		wants_aim = false
		_jump_requested_for = 0.0
	_shoot(delta)
	_on_water = _water_carries(delta)
	var on_ground := is_on_floor() or _on_water
	_look_for_water(on_ground, delta)
	if swimming:
		_air_jumps = 0
		_swim(delta)
		return
	_time_since_ground = 0.0 if on_ground else _time_since_ground + delta
	if on_ground:
		_air_jumps = 0
		_left_from = global_position.y
	else:
		velocity.y -= gravity * delta
	floor_snap_length = 0.0 if _on_water else SNAP # Or the bed would pull runners down off the water.
	if _on_water:
		velocity.y = clampf((_water_at(global_position) - DIP - global_position.y) / delta, -RISE, RISE)

	if _jump_requested_for > 0.0 and _time_since_ground <= COYOTE_TIME:
		_jump(_model.jump_height(jump_height), false)
	elif _jump_requested_for > 0.0 and _air_jumps < 1 and _model.air_jump_height > 0.0:
		_air_jumps += 1
		_jump(_model.air_jump_height, true)
	_jump_requested_for = maxf(_jump_requested_for - delta, 0.0)

	var speed := _model.run_speed(run_speed) if wants_run and not is_aiming() else _model.walk_speed(walk_speed)
	speed = minf(speed, _build_up(speed, delta))
	var target := move_direction.limit_length(1.0) * speed
	var rate := acceleration * (1.0 if on_ground else air_control) * delta
	var before := Vector3(velocity.x, 0.0, velocity.z)
	var flat := before.move_toward(target, rate)
	_carry_left = CARRY_TIME if not on_ground else maxf(_carry_left - delta, 0.0)
	var going_on := not on_ground or not target.is_zero_approx()
	if _carry_left > 0.0 and going_on and target.dot(before) >= 0.0 and flat.length() < before.length():
		# Turning is allowed, but the speed stays. Pulling back still brakes, and so does letting go once on the ground.
		flat = flat.normalized() * lerpf(flat.length(), before.length(), _model.momentum_of(momentum))
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()

	if global_position.y < FALL_LIMIT:
		place_at(spawn_position)
	_animate(delta)


## Those who need time for their full speed reach an ordinary run at once and the rest little by little. Returns the most they can run now.
func _build_up(fast: float, delta: float) -> float:
	if _model.sprint_build <= 0.0 or fast <= run_speed:
		_built = run_speed
		return INF
	var at_once := run_speed / acceleration
	var gain := (fast - run_speed) / maxf(_model.sprint_build - at_once, 0.05)
	var now := Vector2(velocity.x, velocity.z).length()
	# It starts over after stopping, turning back or running into something.
	_built = clampf(minf(_built, now + gain * 0.1) + gain * delta, run_speed, fast) if now > run_speed * 0.9 else run_speed
	return _built


## Height of the water at a place, or -INF where there is none.
func _water_at(place: Vector3) -> float:
	if land == null:
		return -INF
	if land.lake != null and land.lake.from_shore(place.x, place.z) < 0.5:
		return land.lake.level
	var river := land.river
	if river != null and place.z <= river.starts and place.z >= river.ends and absf(place.x - river.center(place.z)) <= river.half_width(place.z):
		return river.level(place.z)
	return land.stream_level(place.x, place.z)


## Whether somebody who can is fast enough to run on the water here, or about to land on it.
func _water_carries(delta: float) -> bool:
	if not _model.runs_on_water or swimming or Vector2(velocity.x, velocity.z).length() < CARRIES_FROM or velocity.y > (RISE + 0.1 if _on_water else 0.5):
		return false
	var above := global_position.y - _water_at(global_position)
	return above + minf(velocity.y, 0.0) * delta <= 0.03 and above > -RISES_FROM


## Metres that the feet are below the surface of the lake. Negative above it or without one.
func _sunk() -> float:
	if land == null or land.lake == null or land.lake.from_shore(global_position.x, global_position.z) > 3.0:
		return -INF
	return land.lake.level - global_position.y


func _look_for_water(on_ground: bool, delta: float) -> void:
	_climbing = maxf(_climbing - delta, 0.0)
	var sunk := _sunk()
	var was := swimming
	if _climbing > 0.0:
		swimming = false
	elif swimming:
		swimming = sunk > SWIM_FROM - 0.14 or (not on_ground and sunk > 0.4)
	else:
		swimming = sunk > SWIM_FROM
	# The swimming moves were made around the surface, so the body lies there while its feet are still far below.
	_model.position.y = lerpf(_model.position.y, sunk - 0.05 if swimming else 0.0, 1.0 - exp(-9.0 * delta))
	_model.swims = swimming
	if swimming and not was:
		_model.show_gun(false)
		if velocity.y < -2.0:
			SoundKit.play("steps/water_run", global_position + Vector3.UP * FLOAT_DEPTH, 2.0, 0.7, 1.0, 5.0)
	elif was and _climbing <= 0.0:
		_time_since_ground = 0.0


## Floats at the surface and swims along it. Jumping near an edge that is low enough climbs out.
func _swim(delta: float) -> void:
	var target := move_direction.limit_length(1.0) * (fast_swim_speed if wants_run else swim_speed)
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, 3.2 * delta)
	# Whoever dives in goes under for a moment and comes up again.
	var up := move_toward(velocity.y * (exp(-6.0 * delta) if velocity.y < 0.0 else 1.0), clampf((_sunk() + MapLake.swell_under(land, global_position) - FLOAT_DEPTH) * 3.0, -1.5, 2.2), 13.0 * delta)
	velocity = Vector3(flat.x, up, flat.z)
	if _jump_requested_for > 0.0:
		_jump_requested_for = 0.0
		var edge := _edge_ahead()
		if edge != INF:
			_climbing = 0.75
			_time_since_ground = COYOTE_TIME + 1.0
			var ahead := move_direction.normalized() if move_direction.length_squared() > 0.01 else -_model.global_basis.z
			velocity = ahead * 2.4 + Vector3.UP * sqrt(2.0 * gravity * (edge - global_position.y + 0.18))
	move_and_slide()
	_until_stroke -= delta * (0.4 + flat.length())
	if flat.length() > 0.4 and _until_stroke <= 0.0:
		_until_stroke = 1.9
		SoundKit.play("steps/water_walk", global_position + Vector3.UP * FLOAT_DEPTH, -9.0, 0.8, 1.0, 2.6)
	_animate(delta)


## Height of something to climb onto, right in front of a swimmer, or INF.
func _edge_ahead() -> float:
	var ahead := move_direction.normalized() if move_direction.length_squared() > 0.01 else -_model.global_basis.z
	for out: float in [0.6, 0.95]:
		var from := global_position + ahead * out
		from.y = land.lake.level + CLIMB + 0.1
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * (CLIMB + 0.4), collision_mask, [get_rid()]))
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.7:
			return (hit.position as Vector3).y
	return INF


func _jump(height: float, again: bool) -> void:
	velocity.y = sqrt(2.0 * gravity * height)
	var drop := maxf(global_position.y + height - _left_from, 0.0) if again else height
	_leap(again, velocity.y / gravity + sqrt(2.0 * drop / gravity))
	_jump_requested_for = 0.0
	_on_water = false
	_time_since_ground = COYOTE_TIME + 1.0


## Sets off forward as well as up: a bit faster than the run-up, and toward where the character wants to go.
func _leap(again: bool, lasts: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	_model.jumped(maxf(flat.length(), 1.0 if move_direction.length_squared() > 0.01 else 0.0), again, lasts)
	var push := 1.0 + _model.push_of(jump_push)
	# One jump after another keeps the speed, but does not add up.
	var usual := _model.run_speed(run_speed) if wants_run and not is_aiming() else _model.walk_speed(walk_speed)
	var most := maxf(usual * push, flat.length())
	var wish := Vector3(move_direction.x, 0.0, move_direction.z).limit_length(1.0)
	if wish.length_squared() > 0.01:
		var along := maxf(flat.dot(wish.normalized()), 0.0)
		flat = wish.normalized() * maxf(minf(along * push, most), hop_speed * wish.length())
	else:
		flat = (flat * push).limit_length(most)
	velocity.x = flat.x
	velocity.z = flat.z


func _animate(delta: float) -> void:
	if is_aiming():
		_animate_aiming(delta)
		return
	_model.aim_gun(false, aim_point)
	if move_direction.length_squared() > 0.01:
		var facing := atan2(-move_direction.x, -move_direction.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, facing, 1.0 - exp(-turn_speed * delta))
	_model.animate(Vector2(velocity.x, velocity.z).length(), is_grounded(), delta)

## The upper body follows the aim. The legs turn toward where they walk, as far as looks natural, and step backward when retreating.
func _animate_aiming(delta: float) -> void:
	_model.show_gun(true)
	_model.aim_gun(true, aim_point)
	var toward := aim_point - global_position
	var facing := atan2(-toward.x, -toward.z)
	var backward := false
	if move_direction.length_squared() > 0.01:
		var aside := wrapf(atan2(-move_direction.x, -move_direction.z) - facing, -PI, PI)
		backward = absf(aside) > deg_to_rad(100.0)
		if backward:
			aside = wrapf(aside + PI, -PI, PI)
		facing += clampf(aside, -MOST_ASIDE, MOST_ASIDE)
	_model.rotation.y = lerp_angle(_model.rotation.y, facing, 1.0 - exp(-turn_speed * 1.5 * delta))
	_model.animate(Vector2(velocity.x, velocity.z).length(), is_grounded(), delta, backward)
