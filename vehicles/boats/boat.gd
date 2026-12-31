class_name Boat
extends Vehicle
## A boat for any map with a lake (LakeShape): rowed, or driven by its sail. It floats on the water by itself, keeps off
## the shallows, and lets its rider step out onto whatever is beside it: a pier, a beach, or else the water.

enum Rig { OARS, SAIL }
enum State { MOORED, GETTING_IN, UNDER_WAY, GETTING_OUT }

@export var rig: Rig = Rig.OARS
@export_group("Speed")
## Metres per second without hurry.
@export_range(0.5, 15.0, 0.1) var cruise_speed: float = 2.6
## The same while holding the run key.
@export_range(0.5, 20.0, 0.1) var top_speed: float = 4.4
## How quickly it gets under way. Boats are slow to start and slow to stop.
@export_range(0.1, 6.0, 0.05) var acceleration: float = 1.1
## How sharply it turns, in degrees per second.
@export_range(5.0, 120.0, 1.0) var turning: float = 38.0
@export_group("Looks")
## How much it rocks on the waves.
@export_range(0.0, 3.0, 0.1) var rocking: float = 1.0
@export var paint: Color = Color("7f9aa0")
@export var sail_color: Color = Color("c9b48a")

const STEP_IN: float = 1.0 # Seconds.
const ROW_LOCK := Vector3(0.68, 0.5, 0.42) # Where an oar turns, for the starboard side.
const INBOARD: float = 0.58
const SWEEP: float = 0.62
const TILLER := Vector3(0.0, 0.72, 2.62)

var state: State = State.MOORED

var _lake: LakeShape
var _land: MapLand
var _half: Vector2 # Half its width and length.
var _seat := Node3D.new()
var _oars: Array[Node3D] = []
var _mast: Node3D # The sail turns around it.
var _rudder: Node3D
var _sheet: MeshInstance3D # The rope from the boom to the sailor's hand.
var _pose: RiderPose
var _wake: Node3D
var _clock: float = 0.0
var _time: float = 0.0
var _stroke: float = 0.0
var _effort: float = 0.0 # How hard the rower pulls, from 0 to 1.
var _steer: float = 0.0
var _heel: float = 0.0
var _from := Transform3D.IDENTITY
var _to := Vector3.ZERO
var _swam: bool = false
var _until_splash: float = 0.0


func _ready() -> void:
	add_to_group(&"interactable")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_time = fposmod(global_position.x * 1.7 + global_position.z, 20.0)
	frame.name = "Frame"
	add_child(frame)
	frame.add_child(_seat)
	var is_sail := rig == Rig.SAIL
	_half = Vector2(0.95, 2.9) if is_sail else Vector2(0.72, 2.0)
	var tints: Dictionary[String, Color] = {"PAINT": paint, "CANVAS": sail_color}
	PropKit.stand(frame, "harbor", "sailboat" if is_sail else "rowboat", Transform3D.IDENTITY, tints)
	if is_sail:
		_seat.position = Vector3(-0.42, 0.52, 1.75)
		_mast = Node3D.new()
		_mast.position = Vector3(0.0, 0.0, -0.75)
		frame.add_child(_mast)
		PropKit.stand(_mast, "harbor", "sail", Transform3D.IDENTITY, tints)
		_rudder = Node3D.new()
		_rudder.position = TILLER
		frame.add_child(_rudder)
		PropKit.stand(_rudder, "harbor", "rudder", Transform3D.IDENTITY, tints)
		_sheet = PaintKit.add_mesh(frame, Timber.pole(0.012, 0.012, 1.0, 5), PaintKit.fabric(Color("b8a078"), PaintKit.Fabric.CANVAS))
	else:
		_seat.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.24, 0.1)) # Rowers look back at where they came from.
		for side: float in [-1.0, 1.0]:
			var oar := Node3D.new()
			frame.add_child(oar)
			PropKit.stand(oar, "harbor", "oar", Transform3D.IDENTITY, tints)
			_oars.append(oar)
	var hull := BoxShape3D.new()
	hull.size = Vector3(_half.x * 1.75, 0.62, _half.y * 1.8)
	PaintKit.add_shape(self, hull, Transform3D(Basis(), Vector3.UP * 0.12))
	set_meta(&"footing", "wood")
	var map := get_parent()
	while map != null and not map is GameMap:
		map = map.get_parent()
	if map != null:
		_land = (map as GameMap).terrain
		_lake = _land.lake
		global_position.y = _lake.level
	_show_boat(0.0)


func fastest() -> float:
	return top_speed * 1.6 # The view should stay calm out here.


func prompt_for(who: Player) -> String:
	if state == State.MOORED:
		return "E   set sail" if rig == Rig.SAIL else "E   take the oars"
	return "E   climb out" if who == rider and state == State.UNDER_WAY and absf(forward_speed) < 2.5 else ""


func interact(who: Player) -> void:
	if state == State.MOORED:
		rider = who
		state = State.GETTING_IN
		_clock = 0.0
		who.begin_ride(self)
		_from = who.model().global_transform
		seat_rider()
		_wake = Node3D.new()
		_wake.position = Vector3(0.0, -0.3, -_half.y * 0.72)
		add_child(_wake)
		_wake.add_to_group(&"wades") # So the water rolls away from the bow.
	elif who == rider and state == State.UNDER_WAY and absf(forward_speed) < 2.5:
		_find_landing()
		state = State.GETTING_OUT
		_clock = 0.0


func seat_rider() -> void:
	_pose = RiderPose.new()
	_pose.name = "RiderPose"
	_pose.frame = _seat
	_pose.influence = 0.0 if state == State.GETTING_IN else 1.0
	rider.model().hold_pose(_pose)


func release_rider() -> void:
	if rider == null:
		return
	var who := rider
	rider = null
	who.model().release_pose(_pose)
	_pose = null
	state = State.MOORED
	if _wake != null:
		_wake.queue_free()
		_wake = null
	who.end_ride()


## The nearest place beside the boat where somebody can stand, dry if possible. Without one, it is a swim.
func _find_landing() -> void:
	var space := get_world_3d().direct_space_state
	var best := INF
	_swam = true
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.4
	for step in 24:
		var way := Vector3.RIGHT.rotated(Vector3.UP, step * TAU / 24.0)
		for out: float in [0.55, 1.0, 1.5]:
			var edge := minf(_half.x / maxf(absf(way.x), 0.01), _half.y / maxf(absf(way.z), 0.01)) + out
			var spot := global_transform * (way * edge)
			var ask := PhysicsRayQueryParameters3D.create(Vector3(spot.x, _lake.level + 2.4, spot.z), Vector3(spot.x, _lake.level - 0.6, spot.z), 1, [get_rid(), rider.get_rid()])
			var hit := space.intersect_ray(ask)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.8 or hit.collider is Vehicle or (hit.position as Vector3).y > _lake.level + 1.6:
				continue
			var place: Vector3 = hit.position
			var worth := out + edge * 0.3 + (0.0 if place.y > _lake.level + 0.05 else 2.0)
			if worth >= best:
				continue
			var room := PhysicsShapeQueryParameters3D.new()
			room.shape = body
			room.transform.origin = place + Vector3.UP * 0.95
			room.exclude = [get_rid(), rider.get_rid()]
			if space.intersect_shape(room, 1).is_empty():
				best = worth
				_to = place + Vector3.UP * 0.03
				_swam = false
	if _swam:
		_to = global_transform * Vector3(_half.x + 0.9, 0.0, 0.3)
		_to.y = _lake.level - Player.FLOAT_DEPTH


func _physics_process(delta: float) -> void:
	if _lake == null:
		return
	_time += delta
	if rider == null and absf(forward_speed) < 0.02:
		var eye := get_viewport().get_camera_3d()
		if eye == null or eye.global_position.distance_squared_to(global_position) > 6400.0:
			return
	_sail_on(delta)
	_show_boat(delta)
	if rider != null:
		_move_rider(delta)


func _sail_on(delta: float) -> void:
	var wish := Vector2.ZERO
	var goal := 0.0
	if state == State.UNDER_WAY:
		wish = rider.drive_input
		goal = wish.y * (top_speed if rider.wants_run else cruise_speed) * (1.0 if wish.y > 0.0 else 0.4)
		if rider.wants_brake:
			goal = 0.0
	_steer = move_toward(_steer, wish.x, delta * 1.6)
	_effort = move_toward(_effort, clampf(absf(wish.y) + absf(wish.x) * 0.5, 0.0, 1.0) if state == State.UNDER_WAY else 0.0, delta * 1.4)
	var rate := acceleration if absf(goal) > absf(forward_speed) else acceleration * (2.2 if state == State.UNDER_WAY and rider.wants_brake else 0.55)
	if rig == Rig.OARS and goal != 0.0:
		rate *= 0.35 + 1.3 * maxf(sin(_stroke), 0.0) # Each pull drives it on, and between them it glides.
	forward_speed = move_toward(forward_speed, goal, rate * delta)
	# A rudder needs water moving past it. Oars can turn a boat on the spot.
	var bite := clampf(absf(forward_speed) / (cruise_speed * 0.6), 0.45 if rig == Rig.OARS else 0.25, 1.0)
	rotation.y -= _steer * deg_to_rad(turning) * bite * delta * (-1.0 if forward_speed < -0.1 else 1.0)
	var ahead := -global_basis.z
	velocity = velocity.lerp(ahead * forward_speed, 1.0 - exp(-2.2 * delta)) # It slides through its turns.
	velocity.y = 0.0
	_keep_afloat()
	move_and_slide()
	global_position.y = _lake.level
	if get_slide_collision_count() > 0:
		forward_speed = clampf(velocity.dot(ahead), -absf(forward_speed), absf(forward_speed))


## Stops it from running aground or out of the map, but always lets it leave.
func _keep_afloat() -> void:
	for corner: Vector2 in [Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0), Vector2(1.0, 0.0)]:
		var spot := global_transform * Vector3(corner.x * _half.x, 0.0, corner.y * _half.y)
		var bed := _land.height_at(spot.x, spot.z)
		if bed > _lake.level - 0.32:
			var deeper := Vector3(_land.height_at(spot.x - 0.7, spot.z) - _land.height_at(spot.x + 0.7, spot.z), 0.0,
				_land.height_at(spot.x, spot.z - 0.7) - _land.height_at(spot.x, spot.z + 0.7)).normalized()
			_push_off(deeper)
	if _land.edge_distance(global_position.x, global_position.z) > 0.92:
		var there := global_position
		_push_off(Vector3(_land.edge_distance(there.x - 1.0, there.z) - _land.edge_distance(there.x + 1.0, there.z), 0.0,
			_land.edge_distance(there.x, there.z - 1.0) - _land.edge_distance(there.x, there.z + 1.0)).normalized())


func _push_off(way: Vector3) -> void:
	var against := velocity.dot(way)
	if against < 0.0:
		velocity -= way * against
		forward_speed = move_toward(forward_speed, 0.0, 0.12)
	velocity += way * 0.02


# --- Looks ---

func _show_boat(delta: float) -> void:
	var pace := clampf(absf(forward_speed) / top_speed, 0.0, 1.0)
	var is_sail := rig == Rig.SAIL
	_heel = lerpf(_heel, (_steer * pace * 0.16 + pace * 0.05) if is_sail else _steer * pace * 0.05, 1.0 - exp(-2.0 * delta))
	var surge := sin(_stroke) * 0.012 * _effort if not is_sail else 0.0
	var roll := (sin(_time * 1.13) * 0.018 + sin(_time * 1.9 + 1.0) * 0.009) * rocking
	frame.transform = Transform3D(
		Basis(Vector3.BACK, roll + _heel) * Basis(Vector3.RIGHT, sin(_time * 0.87 + 2.0) * 0.012 * rocking + pace * 0.025 + surge),
		Vector3.UP * ((sin(_time * 1.3) * 0.02 + sin(_time * 0.71) * 0.015) * rocking + MapLake.swell_under(_land, global_position)))
	if is_sail:
		_mast.rotation.y = lerp_angle(_mast.rotation.y, (0.32 + sin(_time * 0.6) * 0.03 if rider != null else 0.1 + sin(_time * 0.5) * 0.06) + _steer * 0.22, 1.0 - exp(-1.6 * delta))
		_rudder.rotation.y = _steer * 0.5
		var hand := _seat.position + Vector3(-0.12, 0.32, -0.42)
		var boom := _mast.transform * Vector3(0.0, 1.32, 2.35)
		var way := boom - hand
		_sheet.transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(1.0, way.length(), 1.0)), (boom + hand) * 0.5)
	else:
		var before := _stroke
		_stroke = fposmod(_stroke + delta * lerpf(1.9, 3.1, pace) * smoothstep(0.0, 0.3, _effort) * (-1.0 if forward_speed < -0.05 else 1.0), TAU)
		if absf(_stroke - before) > PI and _effort > 0.3: # The blades go in.
			SoundKit.play("steps/water_walk", global_position, -7.0, 0.75, 1.0, 3.0)
			if randf() < 0.5:
				SoundKit.play("work/creak", global_position, -16.0, 1.2, 1.0, 2.5)
		for index in 2:
			_oars[index].transform = _oar_place(index)
	_until_splash -= delta
	if is_sail and pace > 0.25 and _until_splash <= 0.0:
		_until_splash = randf_range(0.7, 1.5)
		SoundKit.play("steps/water_walk", global_transform * Vector3(0.0, 0.0, -_half.y), lerpf(-18.0, -8.0, pace), 0.65, 1.0, 3.0)


## An oar runs outward along its own X. While it pulls, its blade is under water and sweeps from the bow to the stern.
func _oar_place(index: int) -> Transform3D:
	var side := -1.0 if index == 0 else 1.0
	var pull := smoothstep(0.0, 0.3, _effort) * clampf(1.0 - _steer * side * -0.75, 0.2, 1.0)
	var swing := lerpf(0.12, SWEEP * cos(_stroke), pull)
	var dip := lerpf(-0.17, lerpf(-0.09, -0.35, smoothstep(-0.25, 0.35, sin(_stroke))), pull)
	var out := Vector3(side * cos(swing) * cos(dip), sin(dip), -sin(swing) * cos(dip))
	var back := out.cross(Vector3.UP).normalized()
	return Transform3D(Basis(out, back.cross(out), back), Vector3(side * ROW_LOCK.x, ROW_LOCK.y, ROW_LOCK.z))


func _move_rider(delta: float) -> void:
	_clock += delta
	rider.model().animate(0.0, true, delta)
	_pose_rider(delta)
	match state:
		State.GETTING_IN:
			var share := smoothstep(0.0, 1.0, _clock / STEP_IN)
			_pose.influence = smoothstep(0.35, 1.0, share)
			rider.model().global_transform = _arc(_from.orthonormalized(), _seated(), share)
			if _clock >= STEP_IN:
				state = State.UNDER_WAY
		State.UNDER_WAY:
			_pose.influence = 1.0
			rider.model().global_transform = _seated()
		State.GETTING_OUT:
			var share := smoothstep(0.0, 1.0, _clock / STEP_IN)
			_pose.influence = 1.0 - smoothstep(0.0, 0.6, share)
			var way := _to - global_position
			rider.model().global_transform = _arc(_seated(), Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), _to), share)
			if _clock >= STEP_IN:
				rider.model().global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), _to)
				rider.global_position = _to
				release_rider()
				return
	rider.global_position = global_position + Vector3.UP * 0.1


func _seated() -> Transform3D:
	return _seat.global_transform.orthonormalized()


func _arc(from: Transform3D, to: Transform3D, share: float) -> Transform3D:
	var between := from.interpolate_with(to, share)
	between.origin.y += sin(share * PI) * 0.35
	return between


func _pose_rider(delta: float) -> void:
	var into := _seat.transform.affine_inverse()
	if rig == Rig.SAIL:
		_pose.hips = Vector3(0.0, 0.1, 0.0)
		_pose.lean = 0.1 + sin(_time * 0.8) * 0.02
		_pose.tilt = lerpf(_pose.tilt, _heel * 1.1, 1.0 - exp(-3.0 * delta))
		_pose.look = lerpf(_pose.look, -_steer * 0.5, 1.0 - exp(-3.0 * delta))
		_pose.hands[1] = into * (_rudder.transform * Vector3(0.0, 0.1, -0.86))
		_pose.hands[0] = Vector3(-0.12, 0.32, -0.42)
		for foot in 2:
			_pose.feet[foot] = Vector3(-0.13 if foot == 0 else 0.13, -0.42, -0.5 if foot == 0 else -0.4)
			_pose.toes[foot] = 0.0
			_pose.hold[foot] = 1.0
		return
	var reach := cos(_stroke) * smoothstep(0.0, 0.3, _effort)
	_pose.hips = Vector3(0.0, 0.1, -0.02 * reach)
	_pose.lean = 0.14 + reach * 0.36
	_pose.tilt = 0.0
	# Every now and then a rower looks over the shoulder, and always toward a turn.
	var glance := smoothstep(0.75, 0.95, sin(_time * 0.55)) * 0.9
	_pose.look = lerpf(_pose.look, _steer * 0.8 if absf(_steer) > 0.2 else glance, 1.0 - exp(-3.0 * delta))
	for hand in 2:
		# The rower faces astern, so their left hand holds the starboard oar.
		var oar := _oars[1 - hand].transform
		_pose.hands[hand] = into * (oar * Vector3(-INBOARD, 0.0, 0.0))
		_pose.hold[hand] = 1.0
		_pose.feet[hand] = Vector3(-0.15 if hand == 0 else 0.15, -0.22, -0.68)
		_pose.toes[hand] = -0.35
