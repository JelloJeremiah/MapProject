class_name Motorcycle
extends CharacterBody3D
## A motorcycle anyone in the group of players can ride. Two wheels feel for the ground, the bike leans
## into its turns, flies off crests and sinks on its springs when it lands.
## It reads its rider's wishes from [Player] and never the keyboard, so a network can drive it later.

enum State { PARKED, GETTING_ON, RIDING, GETTING_OFF }

@export_group("Speed")
## Speed with the throttle open, in metres per second.
@export_range(4.0, 30.0, 0.5) var cruise_speed: float = 14.0
## Speed while holding the run key.
@export_range(8.0, 50.0, 0.5) var top_speed: float = 25.0
## How hard it pulls away.
@export_range(2.0, 15.0, 0.1) var acceleration: float = 6.0
@export_range(4.0, 25.0, 0.5) var braking: float = 12.0
## Walking the bike backward, in metres per second.
@export_range(0.5, 5.0, 0.1) var reverse_speed: float = 2.2
@export_group("Handling")
## How hard it can corner. Higher turns tighter at speed and leans further.
@export_range(3.0, 16.0, 0.5) var cornering: float = 8.5
## The tightest turn, in metres, when going slowly.
@export_range(1.5, 8.0, 0.1) var tightest_turn: float = 2.8
## How firmly the tires hold sideways. Lower slides more.
@export_range(1.0, 15.0, 0.5) var grip: float = 7.0
@export_range(5.0, 30.0, 0.5) var gravity: float = 15.0
@export_group("Looks")
## How far it leans in turns. 1 is true to life.
@export_range(0.0, 1.5, 0.05) var lean_amount: float = 1.0
## Dust thrown up by the back wheel.
@export_range(0.0, 2.0, 0.1) var dust: float = 1.0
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
var _spot: SpotLight3D
var _halo: MeshInstance3D
var _tail: ShaderMaterial
var _dust: GPUParticles3D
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
	_build_looks()
	_dust = _puffs(46, 1.5, 1.7, 0.4)
	_smoke = _puffs(14, 0.9, 0.3, 0.16)
	_home = global_transform if is_inside_tree() else transform
	_show_bike(0.0)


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

	if is_grounded:
		var goal := top_speed if fast else cruise_speed
		if skid:
			forward_speed = move_toward(forward_speed, 0.0, braking * 0.6 * delta)
		elif wish.y > 0.05:
			if forward_speed < goal * wish.y:
				# Pulls hard at first and less near the top.
				var pull := acceleration * (1.35 if fast else 1.0) * (1.0 - 0.6 * clampf(forward_speed / goal, 0.0, 1.0))
				forward_speed = minf(forward_speed + (pull if forward_speed >= 0.0 else braking) * delta, goal * wish.y)
			else:
				forward_speed = move_toward(forward_speed, goal * wish.y, 3.0 * delta)
		elif wish.y < -0.05:
			if forward_speed > 0.3:
				forward_speed = maxf(forward_speed - braking * -wish.y * delta, 0.0)
			else:
				forward_speed = move_toward(forward_speed, -reverse_speed, 3.0 * delta)
		else:
			forward_speed = move_toward(forward_speed, 0.0, (1.1 + absf(forward_speed) * 0.09) * delta if state == State.RIDING else 14.0 * delta)
		if absf(forward_speed) > 0.6 or absf(_pitch) > 0.3 and state == State.RIDING:
			forward_speed -= sin(_pitch) * gravity * 0.45 * delta
		sideways *= exp(-(grip * 0.22 if skid else grip) * delta)

	# Slow turns are as tight as the bars allow. Fast ones are as tight as the lean allows.
	var bend := _turning / (tightest_turn + forward_speed * forward_speed / cornering)
	var turned := forward_speed * bend * (1.75 if skid else 1.0) * (1.0 if is_grounded else 0.25)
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
	var fall := velocity.y - gravity * delta
	velocity = ahead * forward_speed + right * sideways
	velocity.y = fall if not is_grounded else before.y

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
	var was_up := not is_grounded
	var gap := global_position.y - under
	if gap <= 0.02 or (not was_up and gap < 0.07 + absf(forward_speed) * 0.007 and before.y - climb < 1.7):
		if was_up:
			var hit := maxf(climb - velocity.y, 0.0)
			_sink_speed -= minf(hit * 0.2, 1.9)
			if hit > 2.0:
				_burst(hit)
		is_grounded = true
		_air_time = 0.0
		_smooth_y = clampf(_smooth_y + global_position.y - under, -0.28, 0.28)
		global_position.y = under
		velocity.y = climb
	else:
		if not was_up:
			velocity.y = maxf(velocity.y, before.y) - gravity * delta
		is_grounded = false
		_air_time += delta
		slope = atan2(velocity.y, maxf(absf(forward_speed), 4.0)) * 0.55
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
	var sliding := absf(velocity.dot(global_basis.x))
	_dust.emitting = dust > 0.0 and is_grounded and (absf(forward_speed) > 2.0 or sliding > 1.0)
	_dust.amount_ratio = clampf((pace * 0.9 + sliding * 0.12) * dust, 0.05, 1.0)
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
	grow.curve.add_point(Vector2(0.0, 0.22))
	grow.curve.add_point(Vector2(1.0, 1.0))
	how.scale_curve = grow
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	how.color_ramp = fade
	puffs.process_material = how
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = soft
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.5
	# Dust takes the color of the ground it came from.
	var color := Color(0.6, 0.58, 0.55)
	var map := get_parent() as GameMap
	if size > 1.0 and map != null and map.colors != null:
		color = map.colors.earth_color.lerp(map.colors.dry_grass_color, 0.6).lightened(0.12)
	color.a = strength
	look.albedo_color = color
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = look
	puffs.draw_pass_1 = quad
	puffs.position = Vector3(0.0, 0.12, 0.85) if size > 1.0 else Vector3(0.19, 0.26, 0.95)
	add_child(puffs)
	return puffs


## A heavy landing kicks up a ring of dust.
func _burst(_strength: float) -> void:
	_dust.amount_ratio = 1.0
	_dust.emitting = dust > 0.0
