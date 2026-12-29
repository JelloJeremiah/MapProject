class_name Player
extends CharacterBody3D
## A character that walks, runs and jumps. It does not read the keyboard itself:
## something else sets [member move_direction] and calls [method request_jump].

## Someone begins to change into the character of this folder.
signal form_changed(folder: String)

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
## How far the legs turn away from the aim when walking sideways, in radians.
const MOST_ASIDE: float = 1.1
const FALL_LIMIT: float = -30.0

## Flat direction to move in, with a length from 0 to 1.
var move_direction: Vector3 = Vector3.ZERO
var wants_run: bool = false
## While riding: x steers from -1 (left) to 1 (right), y is the throttle, negative to brake.
var drive_input: Vector2 = Vector2.ZERO
var wants_brake: bool = false
## Whether to raise the gun, and at what point in the world. Only characters with guns do.
var wants_aim: bool = false
var aim_point: Vector3 = Vector3.ZERO
## What the character is riding, if anything.
var vehicle: Motorcycle
var spawn_position: Vector3 = Vector3.ZERO
## The numbers of the character being played. DmScreen looks after it.
var sheet := CharacterSheet.new()

var _suit: SuitUp # While changing form.
var _jump_requested_for: float = 0.0
var _time_since_ground: float = 0.0
var _carry_left: float = 0.0
var _turning: Tween
var _facing_goal: float = 0.0

@onready var _model: CharacterModel = $Model


func _ready() -> void:
	add_to_group(&"wades") # Water answers to everyone in this group.


## True when the feet are on the ground. Brief gaps, such as walking over a bump, do not count as leaving it.
func is_grounded() -> bool:
	if vehicle != null:
		return vehicle.is_grounded
	return is_on_floor() or (_time_since_ground < 0.12 and velocity.y <= 0.5)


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
func begin_ride(what: Motorcycle) -> void:
	if _suit != null:
		_suit.finish()
	vehicle = what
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
	if vehicle == null and _suit == null:
		_model.show_gun(not _model.gun_out())


func switch_gun() -> void:
	if vehicle == null:
		_model.switch_gun()


func is_aiming() -> bool:
	return wants_aim and vehicle == null and _model.has_guns()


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
	var on_ground := is_on_floor()
	_time_since_ground = 0.0 if on_ground else _time_since_ground + delta
	if not on_ground:
		velocity.y -= gravity * delta

	if _jump_requested_for > 0.0 and _time_since_ground <= COYOTE_TIME:
		velocity.y = sqrt(2.0 * gravity * _model.jump_height(jump_height))
		_leap()
		_jump_requested_for = 0.0
		_time_since_ground = COYOTE_TIME + 1.0
	_jump_requested_for = maxf(_jump_requested_for - delta, 0.0)

	var speed := _model.run_speed(run_speed) if wants_run and not is_aiming() else _model.walk_speed(walk_speed)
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


## Sets off forward as well as up: a bit faster than the run-up, and toward where the character wants to go.
func _leap() -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	_model.jumped(maxf(flat.length(), 1.0 if move_direction.length_squared() > 0.01 else 0.0))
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
