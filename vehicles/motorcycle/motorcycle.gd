class_name Motorcycle
extends CharacterBody3D
## A motorcycle anyone in the group of players can ride. Two wheels feel for the ground, the bike leans
## into its turns, flies off crests and sinks on its springs when it lands.
## It reads its rider's wishes from [Player] and never the keyboard, so a network can drive it later.

enum State { PARKED, GETTING_ON, RIDING, GETTING_OFF }

@export_group("Speed")
## Speed with the throttle open, in metres per second.
@export_range(4.0, 40.0, 0.5) var cruise_speed: float = 18.0
## Speed on level ground while holding the run key. Downhill it goes faster still.
@export_range(8.0, 70.0, 0.5) var top_speed: float = 36.0
## How hard it pulls away.
@export_range(2.0, 25.0, 0.1) var acceleration: float = 9.0
@export_range(4.0, 25.0, 0.5) var braking: float = 14.0
## Walking the bike backward, in metres per second.
@export_range(0.5, 5.0, 0.1) var reverse_speed: float = 2.2
@export_group("Handling")
## How hard it can corner. Higher turns tighter at speed and leans further.
@export_range(3.0, 16.0, 0.5) var cornering: float = 13.0
## The tightest turn, in metres, when going slowly.
@export_range(1.5, 8.0, 0.1) var tightest_turn: float = 2.8
## How firmly the tires hold sideways. Lower slides more.
@export_range(1.0, 15.0, 0.5) var grip: float = 7.0
## Pulls it down hills and back to earth. Lower gives longer jumps.
@export_range(5.0, 30.0, 0.5) var gravity: float = 11.0
@export_group("Looks")
## How far it leans in turns. 1 is true to life.
@export_range(0.0, 1.5, 0.05) var lean_amount: float = 1.0
## Dust and sand thrown up by the back wheel.
@export_range(0.0, 2.0, 0.1) var dust: float = 1.0
## How deep the tires press into soft ground. 0 leaves no tracks.
@export_range(0.0, 2.0, 0.1) var tracks: float = 1.0
@export_range(0.0, 10.0, 0.1) var headlight: float = 3.0

const FOLDER: String = "res://vehicles/motorcycle/"
const FRONT := Vector3(0.0, 0.335, -0.735)
const REAR := Vector3(0.0, 0.33, 0.70)
const WHEEL_RADIUS: float = 0.33
## The line the handlebars turn around.
const STEER_AXIS := Vector3(0.0, 0.887, 0.4617)
const GRIP := Vector3(0.352, 1.1, -0.25)
const PEG := Vector3(0.22, 0.262, 0.232)
const HIPS := Vector3(0.0, 0.95, 0.34)
const PARKED_LEAN: float = 0.13
const WALK_UP: float = 0.45 # Seconds to step up to the bike.
const SWING: float = 1.15 # Seconds to swing a leg over.

var state: State = State.PARKED
var rider: Player
var forward_speed: float = 0.0
var is_grounded: bool = true
## The leaning part of the bike. The rider sits in this frame.
var frame := Node3D.new()

var _steer := Node3D.new()
var _front_wheel := Node3D.new()
var _rear_wheel := Node3D.new()
var _stand := Node3D.new()
var _pose: RiderPose
var _sound := MotorcycleSound.new()
var _spot: SpotLight3D
var _halo: MeshInstance3D
var _tail: ShaderMaterial
var _dust: GPUParticles3D
var _plume: GPUParticles3D # The great cloud behind a fast or sliding bike.
var _sheet: GPUParticles3D # Sand flung out in a fan.
var _grains: GPUParticles3D # Single clods and grains.
var _ring: GPUParticles3D # Kicked up by a hard landing.
var _rear_track: TireTracks
var _front_track: TireTracks
var _land: MapLand
var _softness: float = 0.0 # How loose the ground under the back wheel is, from 0 to 1.
var _wheelspin: float = 0.0
var _slip: float = 0.0 # Sideways speed.
var _off_ground: bool = false # The wheels have truly let go, even if only for a moment.
var _smoke: GPUParticles3D
var _side: float = -1.0 # Which side the rider gets on or off: -1 is left.
var _clock: float = 0.0
var _step_from := Transform3D.IDENTITY
var _turning: float = 0.0 # Handlebars, from -1 (left) to 1 (right).
var _lean: float = PARKED_LEAN
var _pitch: float = 0.0
var _nose: float = 0.0 # Dips when braking, lifts when pulling away.
var _sink: float = 0.0
var _sink_speed: float = 0.0
var _smooth_y: float = 0.0 # Eases over small steps in the ground.
var _air_time: float = 0.0
var _stopped_for: float = 0.0
var _foot_down: float = 1.0
var _home := Transform3D.IDENTITY
var _awake: float = 1.0 # A parked bike sleeps once it has settled.
var _time: float = 0.0


func _ready() -> void:
	add_to_group(&"interactable")
	frame.name = "Frame"
	add_child(frame)
	_sound.name = "Sound"
	add_child(_sound)
	_build_looks()
	_dust = _puffs(46, 1.5, 1.7, 0.4)
	_build_sand()
	_smoke = _puffs(14, 0.9, 0.3, 0.16)
	_home = global_transform if is_inside_tree() else transform
	_show_bike(0.0)


## Tells the engine and tires what the bike is doing.
func _make_noise() -> void:
	if state == State.RIDING or state == State.GETTING_ON and _clock > WALK_UP + SWING * 0.8:
		_sound.start()
	elif state != State.GETTING_ON:
		_sound.stop()
	_sound.throttle = maxf(rider.drive_input.y, 0.0) if state == State.RIDING else 0.0
	_sound.speed = forward_speed
	_sound.grounded = is_grounded
	_sound.spin = _wheelspin
	_sound.slide = clampf((absf(_slip) - 1.2) * 0.2, 0.0, 1.0) if is_grounded else 0.0
	_sound.loose = _softness


# --- Getting on and off ---

## What the screen offers when somebody stands beside it.
func prompt_for(who: Player) -> String:
	if state == State.PARKED:
		return "E   ride the motorcycle"
	return "E   get off" if who == rider and state == State.RIDING and absf(forward_speed) < 3.0 else ""


func interact(who: Player) -> void:
	if state == State.PARKED:
		_get_on(who)
	elif who == rider and state == State.RIDING:
		_get_off()


func _get_on(who: Player) -> void:
	rider = who
	_awake = 1.0
	var at := global_transform.affine_inverse() * who.global_position
	_side = -1.0 if at.x < 0.0 else 1.0
	if not _is_free(_side) and _is_free(-_side):
		_side = -_side
	_home = global_transform
	state = State.GETTING_ON
	_clock = 0.0
	who.begin_ride(self)
	_step_from = who.model().global_transform
	seat_rider()


## Gives the rider's model its riding pose. Called again if they change who they look like.
func seat_rider() -> void:
	_pose = RiderPose.new()
	_pose.name = "RiderPose"
	_pose.frame = frame
	_pose.influence = 0.0 if state == State.GETTING_ON and _clock < WALK_UP else 1.0
	rider.model().hold_pose(_pose)


func _get_off() -> void:
	if absf(forward_speed) > 3.0 or not is_grounded:
		return
	_side = -1.0 if _is_free(-1.0) or not _is_free(1.0) else 1.0
	state = State.GETTING_OFF
	_clock = 0.0


## Lets go of the rider at once, for example when the map changes.
func release_rider() -> void:
	if rider == null:
		return
	var who := rider
	rider = null
	who.model().release_pose(_pose)
	_pose = null
	state = State.PARKED
	_clock = 0.0
	_awake = 1.0
	who.end_ride()


## Whether a person fits beside the bike.
func _is_free(side: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.3
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.transform = Transform3D(Basis(), global_transform * Vector3(side * 0.85, 1.15, 0.25))
	ask.exclude = [get_rid(), rider.get_rid()] if rider != null else [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


func _stand_place() -> Vector3:
	var place := global_transform * Vector3(_side * 0.72, 0.0, 0.22)
	var hit := _feel(place, 1.2, 2.5)
	return hit.position if not hit.is_empty() else place


func _move_rider(delta: float) -> void:
	_clock += delta
	var flat := Basis(Vector3.UP, _heading())
	match state:
		State.GETTING_ON:
			var beside := Transform3D(flat, _stand_place())
			if _clock < WALK_UP:
				var share := smoothstep(0.0, 1.0, _clock / WALK_UP)
				rider.model().global_transform = _step_from.interpolate_with(beside, share)
				rider.model().animate(1.6 * sin(share * PI), true, delta)
				_pose.influence = 0.0
			else:
				var share := minf((_clock - WALK_UP) / SWING, 1.0)
				_pose.influence = smoothstep(0.0, 0.22, share)
				rider.model().animate(0.0, true, delta)
				rider.model().global_transform = beside if share < 0.22 else frame.global_transform
				_pose_swing(share)
				if share >= 1.0:
					state = State.RIDING
					_stopped_for = 1.0
					_foot_down = 1.0
		State.GETTING_OFF:
			var share := 1.0 - minf(_clock / SWING, 1.0)
			_pose_swing(share)
			rider.model().animate(0.0, true, delta)
			_pose.influence = smoothstep(0.0, 0.22, share)
			rider.model().global_transform = Transform3D(flat, _stand_place()) if share < 0.22 else frame.global_transform
			if share <= 0.0:
				rider.global_position = _stand_place() + Vector3.UP * 0.03
				release_rider()
				return
		State.RIDING:
			rider.model().animate(0.0, true, delta)
			rider.model().global_transform = frame.global_transform
			_pose_riding(delta)
	rider.global_position = global_position


## From standing beside the bike (0) to sitting on it (1).
func _pose_swing(share: float) -> void:
	var over := smoothstep(0.18, 0.78, share)
	var sit := smoothstep(0.7, 1.0, share)
	var beside := Vector3(_side * 0.62, 0.97, 0.2)
	var hips := beside.lerp(HIPS + Vector3(_side * 0.05 * (1.0 - sit), 0.07 * (1.0 - sit), 0.0), over)
	hips.y += sin(over * PI) * 0.09
	_pose.hips = hips
	_pose.lean = lerpf(0.06, 0.38, over) + sin(over * PI) * 0.22
	_pose.tilt = -_side * sin(over * PI) * 0.26
	_pose.look = 0.0
	_pose.level = 0.0
	# The hands take the bars first and let go last.
	var reach := smoothstep(0.08, 0.34, share)
	for hand in 2:
		var side := -1.0 if hand == 0 else 1.0
		var hang := hips + Vector3(side * 0.27, -0.12, -0.04)
		_pose.hands[hand] = hang.lerp(_grip(side), reach)
		_pose.hold[hand] = reach
	# The near foot stays on the ground. The far one swings high over the back of the seat.
	var near := 0 if _side < 0.0 else 1
	var far := 1 - near
	var ground_near := _on_ground(Vector3(_side * 0.36, 0.075, 0.14))
	var start := _on_ground(Vector3(_side * 0.78, 0.075, 0.24))
	_pose.feet[near] = _on_ground(Vector3(_side * 0.55, 0.075, 0.18)).lerp(ground_near, over)
	var rest := _peg(-_side)
	var path: Array[Vector3] = [start, Vector3(_side * 0.62, 0.62, 0.78), Vector3(_side * 0.05, 1.12, 0.92), Vector3(-_side * 0.42, 0.78, 0.62), rest]
	var way := over * 4.0
	var part := mini(int(way), 3)
	_pose.feet[far] = path[part].cubic_interpolate(path[part + 1], path[maxi(part - 1, 0)], path[mini(part + 2, 4)], way - part)
	_pose.toes[near] = 0.0
	_pose.toes[far] = sin(over * PI) * 0.7
	_foot_down = 1.0


func _pose_riding(delta: float) -> void:
	var pace := clampf(absf(forward_speed) / top_speed, 0.0, 1.0)
	_stopped_for = _stopped_for + delta if absf(forward_speed) < 1.6 else 0.0
	_foot_down = move_toward(_foot_down, 1.0 if _stopped_for > 0.05 and is_grounded else 0.0, delta * 3.2)
	var down := smoothstep(0.0, 1.0, _foot_down)
	var up := 0.0 if is_grounded else clampf(_air_time * 5.0, 0.0, 1.0)
	var shake := sin(_time * 31.0) * 0.0025 + sin(_time * 17.0) * 0.003 * pace
	# He rises off the seat in the air, and his body rides out the bumps a moment later than the bike.
	_pose.hips = _pose.hips.lerp(HIPS + Vector3(-_turning * 0.045 * pace - down * 0.05, up * 0.1 - _sink * 0.45 + shake, -0.05 * up), 1.0 - exp(-13.0 * delta))
	_pose.lean = lerpf(_pose.lean, 0.38 + pace * 0.3 - _nose * 1.2 + up * 0.12, 1.0 - exp(-6.0 * delta))
	_pose.tilt = lerpf(_pose.tilt, _lean * 0.12, 1.0 - exp(-7.0 * delta))
	_pose.level = lerpf(_pose.level, _lean * 0.45, 1.0 - exp(-7.0 * delta)) # The head stays closer to upright.
	_pose.look = lerpf(_pose.look, -_turning * 0.55, 1.0 - exp(-5.0 * delta))
	for foot in 2:
		var side := -1.0 if foot == 0 else 1.0
		var place := _peg(side)
		_pose.toes[foot] = 0.0
		if foot == 0 and down > 0.0: # The left foot holds the bike up when it stops.
			place = place.lerp(_on_ground(Vector3(-0.33, 0.075, 0.1)), down) + Vector3(-0.12, 0.04, 0.0) * sin(down * PI)
		_pose.feet[foot] = place
		_pose.hands[foot] = _grip(side)
		_pose.hold[foot] = 1.0


## Where a hand holds on, following the bars as they turn.
func _grip(side: float) -> Vector3:
	return frame.transform.affine_inverse() * (frame.transform * (_steer.transform * (Vector3(side * GRIP.x, GRIP.y, GRIP.z) - _steer_rest())))


func _steer_rest() -> Vector3:
	return Vector3(0.0, 0.8, -0.43)


## Where an ankle rests when the boot is on its peg.
func _peg(side: float) -> Vector3:
	return Vector3(side * PEG.x, PEG.y + 0.09, PEG.z + 0.06)


## A spot on level ground beside the bike, as seen from the leaning frame.
func _on_ground(place: Vector3) -> Vector3:
	return frame.transform.affine_inverse() * place


# --- Driving ---

func _physics_process(delta: float) -> void:
	_time += delta
	if state == State.PARKED:
		_awake -= delta * 0.25
		if _awake <= 0.0 and is_grounded and absf(forward_speed) < 0.05:
			return
	_drive(delta)
	_show_bike(delta)
	if rider != null:
		_move_rider(delta)
	_make_noise()


func _drive(delta: float) -> void:
	var wish := Vector2.ZERO
	var skid := false
	var fast := false
	if state == State.RIDING:
		wish = rider.drive_input
		skid = rider.wants_brake
		fast = rider.wants_run
	var before := velocity
	var heading := _heading()
	var ahead := Vector3(-sin(heading), 0.0, -cos(heading))
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	forward_speed = velocity.dot(ahead)
	var sideways := velocity.dot(right)
	_turning = move_toward(_turning, wish.x, delta * (3.0 if absf(wish.x) > 0.1 else 4.5))

	_wheelspin = move_toward(_wheelspin, 0.0, delta * 2.5)
	if is_grounded:
		var goal := top_speed if fast else cruise_speed
		var push := 0.0
		if skid:
			forward_speed = move_toward(forward_speed, 0.0, braking * 0.45 * delta)
			if wish.y > 0.05: # Throttle and brake together: the back wheel digs in and spins.
				push = acceleration * 0.75
				_wheelspin = 1.0
		elif wish.y > 0.05:
			if forward_speed < 0.0:
				push = braking
			else:
				# The engine pulls nearly full strength until close to its top speed, so it can climb.
				push = acceleration * (1.35 if fast else 1.0) * wish.y * maxf(1.0 - pow(forward_speed / goal, 3.0), 0.0)
				if fast and forward_speed < 9.0:
					_wheelspin = 1.0
		elif wish.y < -0.05:
			if forward_speed > 0.3:
				forward_speed = maxf(forward_speed - braking * -wish.y * delta, 0.0)
			else:
				forward_speed = move_toward(forward_speed, -reverse_speed, 3.0 * delta)
		elif state != State.RIDING:
			forward_speed = move_toward(forward_speed, 0.0, 14.0 * delta)
		else:
			forward_speed = move_toward(forward_speed, 0.0, (0.5 + absf(forward_speed) * 0.05) * delta)
		# Air holds it back above its own top speed, so a long hill still makes it faster.
		if forward_speed > goal:
			push -= (forward_speed * forward_speed - goal * goal) * 0.011
		# The full weight of the bike, down every slope.
		if state == State.RIDING and (absf(forward_speed) > 0.4 or absf(_pitch) > 0.12 or push > 0.0):
			push -= sin(_pitch) * gravity
		forward_speed += push * delta

	# Slow turns are as tight as the bars allow. Fast ones are as tight as the lean allows.
	var bend := _turning / (tightest_turn + forward_speed * forward_speed / cornering)
	var turned := forward_speed * bend * (1.9 if skid else 1.0) * (1.0 if is_grounded else 0.25)
	heading -= turned * delta
	ahead = Vector3(-sin(heading), 0.0, -cos(heading))
	right = Vector3(-ahead.z, 0.0, ahead.x)
	if is_grounded:
		# The bike turns first, and the tires then pull its path around.
		var slide := velocity - Vector3.UP * velocity.y
		var kept := exp(-(grip * 0.22 if skid else grip) * delta)
		sideways = slide.dot(right) * kept
	else:
		forward_speed = velocity.dot(ahead)
		sideways = velocity.dot(right)
	velocity = ahead * forward_speed + right * sideways
	velocity.y = before.y - gravity * delta

	# Feel for the ground under both wheels.
	var front := _feel(global_position + ahead * 0.735, 0.75, 1.0)
	var rear := _feel(global_position - ahead * 0.70, 0.75, 1.0)
	basis = Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, _pitch)
	var intended := Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	var bumped := (intended - Vector3(velocity.x, 0.0, velocity.z)).length()
	if bumped > 2.5:
		_sink_speed -= minf(bumped * 0.12, 1.2)
		_nose -= minf(bumped * 0.012, 0.14)
	var under := -INF
	var slope := _pitch
	if not front.is_empty() and not rear.is_empty():
		under = lerpf(rear.position.y, front.position.y, 0.49)
		slope = atan2(front.position.y - rear.position.y, 1.435)
	elif not front.is_empty() or not rear.is_empty():
		under = (front if rear.is_empty() else rear).position.y
	var climb := forward_speed * tan(clampf(slope, -1.0, 1.0))
	var gap := global_position.y - under
	# The wheels hold on only while gravity and the springs can bend the bike's path down fast enough.
	# Over a crest at speed they cannot, and it flies.
	var holds := (not _off_ground or gap < 0.05) and gap < 0.2 and before.y - climb < gravity * 2.4 * delta + 0.05
	if gap <= 0.0 or holds:
		if _off_ground:
			var hit := maxf(climb - velocity.y, 0.0)
			if hit > 0.6:
				_sound.bump(hit)
				_sink_speed -= minf(hit * 0.2, 1.9)
			if hit > 2.0:
				_burst(hit)
		_off_ground = false
		is_grounded = true
		_air_time = 0.0
		_smooth_y = clampf(_smooth_y + global_position.y - under, -0.28, 0.28)
		global_position.y = under
		velocity.y = climb
	else:
		_off_ground = true
		# Small hops do not count as flying: the rider keeps control.
		is_grounded = gap < 0.16 and _air_time <= 0.0
		if not is_grounded:
			_air_time += delta
			slope = atan2(velocity.y, maxf(absf(forward_speed), 4.0)) * 0.6
	_slip = velocity.dot(right)
	_press_ground(front, rear)
	if is_grounded and absf(forward_speed) < 0.1 and state == State.PARKED:
		velocity = Vector3.ZERO
	_pitch = lerp_angle(_pitch, clampf(slope, -0.95, 0.95), 1.0 - exp(-(16.0 if is_grounded else 2.5) * delta))
	basis = Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, _pitch)

	var pushed := (forward_speed - before.dot(ahead)) / maxf(delta, 0.001)
	_nose = lerpf(_nose, clampf(pushed * 0.0065, -0.075, 0.06), 1.0 - exp(-7.0 * delta))
	var tip := atan(forward_speed * turned / 9.8) * lean_amount
	if state == State.PARKED or state == State.GETTING_ON and _clock < WALK_UP + SWING * 0.7:
		tip = -PARKED_LEAN
	elif state != State.RIDING or absf(forward_speed) < 1.6:
		tip = -0.05
	_lean = lerpf(_lean, tip, 1.0 - exp(-(7.5 if state == State.RIDING else 4.0) * delta))
	if global_position.y < -60.0:
		_go_home()


## Back to where it was last parked, if it ever falls out of the world.
func _go_home() -> void:
	global_transform = _home
	velocity = Vector3.ZERO
	_pitch = 0.0
	_off_ground = false


func _heading() -> float:
	return atan2(basis.z.x, basis.z.z)


func _feel(place: Vector3, above: float, below: float) -> Dictionary:
	var ask := PhysicsRayQueryParameters3D.create(place + Vector3.UP * above, place - Vector3.UP * below, 1)
	ask.exclude = [get_rid(), rider.get_rid()] if rider != null else [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	# Something steep is a wall to run into, not ground to climb.
	return hit if not hit.is_empty() and (hit.normal as Vector3).y > 0.45 else {}


# --- What it looks like ---

func _show_bike(delta: float) -> void:
	var spring := -190.0 * _sink - 15.0 * _sink_speed
	_sink_speed += spring * delta
	_sink = clampf(_sink + _sink_speed * delta, -0.11, 0.06)
	_smooth_y *= exp(-15.0 * delta)
	var ridden := state != State.PARKED
	var pace := clampf(absf(forward_speed) / top_speed, 0.0, 1.0)
	# The engine shivers at rest, and the road does once it moves.
	var shiver := (sin(_time * 71.0) * 0.0011 * (1.0 - pace) + (sin(_time * 43.0) + sin(_time * 29.3)) * 0.0022 * pace) if ridden else 0.0
	# The bike leans about the line where its tires meet the ground.
	frame.transform = Transform3D(Basis(Vector3.BACK, -_lean) * Basis(Vector3.RIGHT, _nose), Vector3(0.0, _smooth_y + _sink * 0.55 + shiver, 0.0))
	# Springs: the wheels stay on the ground while the rest sinks.
	_rear_wheel.position = REAR - Vector3.UP * _sink * 0.55
	var turn := _turning * lerpf(0.55, 0.05, sqrt(pace)) + (0.32 if state == State.PARKED else 0.0) * -1.0
	var bars := Basis(STEER_AXIS.normalized(), -turn)
	_steer.basis = _steer.basis.slerp(bars, 1.0 if delta <= 0.0 else 1.0 - exp(-9.0 * delta)).orthonormalized()
	_front_wheel.position = FRONT - _steer_rest() - STEER_AXIS * _sink * 0.5
	var roll := forward_speed * delta / WHEEL_RADIUS
	_front_wheel.rotate_object_local(Vector3.RIGHT, -roll)
	_rear_wheel.rotate_object_local(Vector3.RIGHT, 0.0 if ridden and rider != null and rider.wants_brake and state == State.RIDING else -roll)
	var folded := 1.0 if state == State.RIDING and absf(forward_speed) > 0.3 else 0.0
	_stand.rotation.x = lerpf(_stand.rotation.x, folded * 1.35, 1.0 if delta <= 0.0 else 1.0 - exp(-6.0 * delta))
	_spot.visible = ridden and headlight > 0.0
	_halo.visible = _spot.visible
	var stopping := ridden and rider != null and (rider.wants_brake or rider.drive_input.y < -0.05)
	_tail.set_shader_parameter(&"glow", Color(1.0, 0.06, 0.03) * (0.0 if not ridden else (2.4 if stopping else 0.7)))
	_throw_sand(pace)
	_smoke.emitting = ridden and absf(forward_speed) < 6.0


func _build_looks() -> void:
	var model := (load(FOLDER + "motorcycle.glb") as PackedScene).instantiate()
	var look := _make_look()
	_tail = _make_look()
	frame.add_child(_steer)
	_steer.position = _steer_rest()
	frame.add_child(_rear_wheel)
	frame.add_child(_stand)
	_steer.add_child(_front_wheel)
	var glass := PaintKit.bare_material(preload("res://vehicles/motorcycle/lamp_glass.gdshader"), {})
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		var holder: Node3D = {
			&"Steer": _steer, &"SteerGlass": _steer, &"FrontWheel": _front_wheel, &"RearWheel": _rear_wheel, &"Stand": _stand}.get(part.name, frame)
		var copy := MeshInstance3D.new()
		copy.name = part.name
		copy.mesh = part.mesh
		copy.material_override = glass if part.name == &"SteerGlass" else (_tail if part.name == &"TailLamp" else look)
		if holder == _stand:
			_stand.position = part.position
		if part.name == &"SteerGlass":
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(copy)
	model.free()
	_spot = SpotLight3D.new()
	_spot.position = Vector3(0.0, 0.86, -0.68) - _steer_rest()
	_spot.rotation.x = -0.09
	_spot.light_color = Color("ffdca0")
	_spot.light_energy = headlight
	_spot.spot_range = 34.0
	_spot.spot_angle = 27.0
	_spot.spot_attenuation = 0.8
	_steer.add_child(_spot)
	_halo = PaintKit.add_mesh(_steer, QuadMesh.new(), PaintKit.bare_material(MapLights.HALO, {&"color": Color("ffd79a"), &"size": 0.55, &"strength": 0.35}),
			Transform3D(Basis(), Vector3(0.0, 0.853, -0.63) - _steer_rest()))
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.layers = WaterMirror.UNREFLECTED


func _make_look() -> ShaderMaterial:
	return PaintKit.bare_material(preload("res://vehicles/motorcycle/motorcycle.gdshader"), {
		&"colors": load(FOLDER + "motorcycle_color.jpg"), &"surface": load(FOLDER + "motorcycle_orm.jpg")})


## Soft puffs: dust from the back tire, or smoke from the pipes.
func _puffs(count: int, life: float, size: float, strength: float) -> GPUParticles3D:
	var puffs := GPUParticles3D.new()
	puffs.amount = count
	puffs.lifetime = life
	puffs.emitting = false
	puffs.local_coords = false
	puffs.visibility_aabb = AABB(Vector3(-30.0, -5.0, -30.0), Vector3(60.0, 14.0, 60.0))
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.layers = WaterMirror.UNREFLECTED
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.12 if size > 1.0 else 0.03
	how.direction = Vector3(0.0, 0.7, 1.0)
	how.spread = 28.0
	how.initial_velocity_min = 0.6
	how.initial_velocity_max = 2.0 if size > 1.0 else 1.1
	how.gravity = Vector3(0.0, 0.35, 0.0)
	how.damping_min = 0.8
	how.damping_max = 1.6
	how.scale_min = 0.6
	how.scale_max = 1.3
	how.angle_max = 360.0
	var grow := CurveTexture.new()
	grow.curve = Curve.new()
	grow.curve.add_point(Vector2(0.0, 0.38))
	grow.curve.add_point(Vector2(1.0, 1.0))
	how.scale_curve = grow
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color(1.0, 1.0, 1.0, 0.75), Color(1.0, 1.0, 1.0, 0.0)])
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.07, 0.45, 1.0])
	how.color_ramp = fade
	puffs.process_material = how
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/dust.gdshader")
	look.set_shader_parameter(&"picture", soft)
	# Dust takes the color of the ground it came from.
	var color := Color(0.6, 0.58, 0.55)
	var map := get_parent() as GameMap
	if size > 1.0 and map != null and map.colors != null:
		color = map.colors.earth_color.lerp(map.colors.dry_grass_color, 0.6).lightened(0.05)
	color.a = strength
	look.set_shader_parameter(&"tint", color)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 1.3
	quad.material = look
	puffs.draw_pass_1 = quad
	puffs.position = Vector3(0.0, 0.12, 0.85) if size > 1.0 else Vector3(0.19, 0.26, 0.95)
	add_child(puffs)
	return puffs


## A heavy landing kicks up a ring of sand.
func _burst(strength: float) -> void:
	if dust > 0.0:
		_ring.amount_ratio = clampf(strength * 0.14, 0.2, 1.0)
		_ring.restart()


# --- Sand ---

## Tracks where the ground is soft. Hard floors, bridges and grass keep their looks.
func _press_ground(front: Dictionary, rear: Dictionary) -> void:
	if _land == null:
		return
	var touching := not rear.is_empty() and not _off_ground
	# Skipping over ripples should not cut the spray short.
	_softness = _soft_at(rear.position) if touching else move_toward(_softness, 0.0, get_physics_process_delta_time() * 2.5)
	if tracks <= 0.0:
		return
	var slide := absf(_slip)
	var spin := clampf(slide * 0.12 + _wheelspin * 0.4, 0.0, 1.0)
	if touching and _softness > 0.3 and state != State.PARKED:
		_rear_track.press(rear.position, 0.066 + spin * 0.15, (0.021 + spin * 0.032) * tracks)
	else:
		_rear_track.lift()
	# The front wheel only leaves a line of its own when it does not run ahead of the back one.
	var apart := slide > 1.2 or absf(_turning) > 0.5 and absf(forward_speed) < 9.0
	if apart and state != State.PARKED and not front.is_empty() and not _off_ground and _soft_at(front.position) > 0.3:
		_front_track.press(front.position, 0.058, 0.018 * tracks)
	else:
		_front_track.lift()


func _soft_at(place: Vector3) -> float:
	if absf(_land.surface_at(place.x, place.z) - place.y) > 0.4:
		return 0.0 # Standing on something built.
	var map := get_parent() as GameMap
	var mix := _land.ground_mix(place.x, place.z, 1.0)
	return (1.0 if map.ground_surface == PaintKit.Surface.EARTH else mix.x) * (1.0 - mix.z)


func _throw_sand(pace: float) -> void:
	var slide := clampf(absf(_slip) * 0.16, 0.0, 1.0)
	var loose := lerpf(0.3, 1.0, _softness)
	var on := dust > 0.0 and (is_grounded or _softness > 0.4) and state != State.PARKED
	var rush := clampf(maxf(maxf(pace * 0.75, slide * 1.2), _wheelspin * 0.9), 0.0, 1.0) * loose
	# Sand flies away from where the wheel is going: straight back, or out to the side in a slide.
	var turn := clampf(atan2(_slip, maxf(absf(forward_speed), 3.0)) * 1.5, -1.3, 1.3)
	for puffs: GPUParticles3D in [_plume, _sheet, _grains]:
		puffs.rotation.y = turn
	# Dust takes the color of the ground it is torn from.
	if _land != null and on and Engine.get_physics_frames() % 8 == 0:
		var ground := _land.color_at(global_position.x, global_position.z, global_position.y, 1.0, (get_parent() as GameMap).colors).darkened(0.2)
		for puffs: GPUParticles3D in [_dust, _plume, _sheet, _grains, _ring]:
			var look := (puffs.draw_pass_1 as QuadMesh).material as ShaderMaterial
			var was: Color = look.get_shader_parameter(&"tint")
			var tone := was.lerp(ground.darkened(0.12) if puffs == _grains else ground, 0.35)
			look.set_shader_parameter(&"tint", Color(tone, was.a))
	_dust.emitting = on and absf(forward_speed) > 1.5
	_dust.amount_ratio = clampf(rush * dust, 0.06, 1.0)
	_plume.emitting = on and rush > 0.18
	_plume.amount_ratio = clampf((rush * 0.55 + slide * 0.6) * dust, 0.05, 1.0)
	var fling := clampf(maxf(maxf(slide * 1.3, _wheelspin), (pace - 0.25) * 0.55) * _softness * dust, 0.0, 1.0)
	_sheet.emitting = on and fling > 0.05
	_sheet.amount_ratio = maxf(fling, 0.05)
	_grains.emitting = _sheet.emitting
	_grains.amount_ratio = maxf(fling, 0.05)
	var force := 0.55 + 0.6 * maxf(slide, pace)
	_sheet.speed_scale = force
	_grains.speed_scale = force


func _build_sand() -> void:
	_plume = _spray(240, 3.2, 6.0, 0.6, Vector2(1.0, 3.6), 26.0, Vector3(0.0, 0.25, 0.0), 0.55)
	_sheet = _spray(200, 0.8, 1.9, 0.85, Vector2(3.5, 8.5), 17.0, Vector3(0.0, -8.5, 0.0), 0.8)
	_grains = _spray(420, 0.95, 0.06, 1.0, Vector2(3.5, 10.5), 21.0, Vector3(0.0, -9.8, 0.0), 0.75)
	_ring = _spray(90, 1.5, 2.8, 0.5, Vector2(2.0, 5.0), 180.0, Vector3(0.0, -1.2, 0.0), 0.2)
	_ring.one_shot = true
	_ring.explosiveness = 0.95
	_ring.position = Vector3.ZERO
	(_ring.process_material as ParticleProcessMaterial).flatness = 0.8
	var map := get_parent() as GameMap
	if map == null or map.terrain == null:
		return
	_land = map.terrain
	_rear_track = TireTracks.new()
	_front_track = TireTracks.new()
	for track: TireTracks in [_front_track, _rear_track]:
		add_child(track)
		track.start(map)


## Sand in the air. `throw` is its slowest and fastest speed, `up` how steeply it rises.
func _spray(count: int, life: float, size: float, strength: float, throw: Vector2, spread: float, pull: Vector3, up: float) -> GPUParticles3D:
	var puffs := _puffs(count, life, maxf(size, 1.01), strength)
	var how := puffs.process_material as ParticleProcessMaterial
	how.direction = Vector3(0.0, up, 1.0)
	how.spread = spread
	how.initial_velocity_min = throw.x
	how.initial_velocity_max = throw.y
	how.gravity = pull
	how.damping_min = 0.2 if pull.y < -2.0 else 1.2
	how.damping_max = 0.6 if pull.y < -2.0 else 2.2
	how.angular_velocity_min = -40.0
	how.angular_velocity_max = 40.0
	var quad := puffs.draw_pass_1 as QuadMesh
	quad.size = Vector2.ONE * size
	var look := quad.material as ShaderMaterial
	look.set_shader_parameter(&"picture", _cloud())
	if size < 0.1: # Grains stay small and solid.
		how.scale_curve = null
		how.scale_min = 0.35
		how.scale_max = 1.5
		var tint: Color = look.get_shader_parameter(&"tint")
		look.set_shader_parameter(&"melt", 0.0)
		look.set_shader_parameter(&"tint", Color(tint.darkened(0.18), 1.0))
	puffs.position = Vector3(0.0, 0.1, 0.78)
	return puffs


static var _cloud_picture: ImageTexture


## A ragged puff, so clouds of dust do not look like soft balls.
static func _cloud() -> ImageTexture:
	if _cloud_picture == null:
		var lumps := FastNoiseLite.new()
		lumps.seed = 4
		lumps.frequency = 0.035
		lumps.fractal_octaves = 4
		var picture := Image.create_empty(128, 128, true, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var away := Vector2(x - 63.5, y - 63.5).length() / 63.5
				var lump := lumps.get_noise_2d(x, y)
				var thick := clampf((1.0 - away) * 1.5 + lump * 1.3 * (1.0 - away * 0.5) - 0.12, 0.0, 1.0) * smoothstep(1.0, 0.75, away)
				var light := clampf(0.86 + lump * 0.5 - (y - 64.0) / 640.0, 0.0, 1.0)
				picture.set_pixel(x, y, Color(light, light, light, thick))
		picture.generate_mipmaps()
		_cloud_picture = ImageTexture.create_from_image(picture)
	return _cloud_picture
