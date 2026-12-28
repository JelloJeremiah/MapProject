class_name TheWakingMap
extends GameMap
## A black island in a black sea, where stone worshippers wait. The hill on the horizon is not a hill.
## It sleeps until someone leaves the ribs, or until `asleep_for` runs out. Then it opens its eye,
## and so does everything else.

const EYE: Shader = preload("res://maps/the_waking/eye.gdshader")
const FLESH: Shader = preload("res://maps/the_waking/flesh.gdshader")
const EYE_FAR: Shader = preload("res://maps/the_waking/eye_far.gdshader")
const FLESH_FAR: Shader = preload("res://maps/the_waking/flesh_far.gdshader")
const THROAT: Shader = preload("res://maps/the_waking/throat.gdshader")
const ABSENCE: Shader = preload("res://maps/the_waking/absence.gdshader")
const DOME: Shader = preload("res://maps/the_waking/dome.gdshader")
const SEA: Shader = preload("res://maps/the_waking/sea.gdshader")

const WATCHER := Vector3(0.0, 80.0, -420.0)
const WATCHER_SIZE: float = 92.0
const BONE := Color("8d8474")
const SICKLY := Color("73f2bf")
const BLOOD := Color("ff3a26")
const HEARTBEAT: float = 3.4 # Seconds. flesh.gdshader's running light keeps the same time.
const HEART_HEIGHT: float = 3.7

## Seconds before it wakes by itself, if nobody walks out of the ribs first.
@export_range(0.0, 600.0, 1.0) var asleep_for: float = 60.0
## Seconds the great eye takes to open.
@export_range(1.0, 30.0, 0.5) var waking_time: float = 9.0
## How strongly the red light swells with each heartbeat. 0 keeps it steady.
@export_range(0.0, 1.0, 0.05) var heartbeat: float = 1.0

## 0 is asleep and 1 is fully awake.
var wake: float = 0.0

var _random := RandomNumberGenerator.new()
var _clock: float = 0.0
var _woken: bool = false
var _eyes: Array[ShaderMaterial] = [] # Everything that looks.
var _beating: Array[ShaderMaterial] = []
var _red: Array[MapLights.Lit] = []
var _red_energy: PackedFloat32Array = []
var _hazy: Array[ShaderMaterial] = [] # Too big and far for the usual fog.
var _dome: ShaderMaterial
var _sea: ShaderMaterial
var _small_eyes: Array[Transform3D] = []
var _rings: Array[Node3D] = []
var _slabs: Array[MeshInstance3D] = []
var _slab_places: Array[Transform3D] = []
var _crowd: WakingCrowd
var _lumps := FastNoiseLite.new()


func _make_land() -> MapLand:
	return TheWakingLand.new(map_seed)


func _build_landmarks() -> void:
	_random.seed = map_seed
	_lumps.seed = map_seed + 9
	_lumps.frequency = 0.05
	_lumps.fractal_octaves = 3
	_build_sky_and_sea()
	_build_watcher()
	_build_arms()
	_build_strider()
	_build_ribs()
	_build_heart()
	_build_maw()
	_build_altar()
	_build_crowd()
	_build_hand()
	_build_lumps()
	_build_small_eyes()
	_place_lights()


func _process(delta: float) -> void:
	_clock += delta
	var prey := _prey()
	if not _woken and (_clock > asleep_for or prey.z < 8.0):
		wake_now()
	var t := fmod(_clock, HEARTBEAT)
	for thump: Vector2 in [Vector2(0.33, 0.0), Vector2(0.93, -4.0)]: # A moment before the light, as the muscle pulls.
		if t >= thump.x and t - delta < thump.x:
			SoundKit.play("things/heartbeat", terrain.ground(TheWakingLand.HEART) + Vector3.UP * HEART_HEIGHT, thump.y, 1.0 if thump.y == 0.0 else 1.12, 0.3, 11.0)
	var beat := exp(-pow((t - 0.45) / 0.2, 2.0)) + 0.65 * exp(-pow((t - 1.05) / 0.24, 2.0))
	for look in _eyes:
		look.set_shader_parameter(&"prey", prey)
		look.set_shader_parameter(&"wake", wake)
		look.set_shader_parameter(&"dilate", beat * 0.5)
	for look in _beating:
		look.set_shader_parameter(&"beat", beat)
	for index in _red.size():
		_red[index].energy = _red_energy[index] * (0.7 + 0.75 * beat * heartbeat)
	for index in _rings.size():
		_rings[index].rotate_object_local(Vector3.UP, delta * (0.16 - index * 0.045))
		_rings[index].rotate_y(delta * 0.05 * (1.0 if index % 2 == 0 else -1.0))
	for index in _slabs.size():
		var place := _slab_places[index]
		var time := _clock * 0.32 + index * 0.7
		_slabs[index].transform = Transform3D(place.basis.rotated(Vector3.RIGHT, sin(time * 0.7) * 0.06), place.origin + Vector3.UP * sin(time) * 0.35)
	_tint_sky(beat)
	_crowd.awake = wake > 0.5
	_crowd.watch(prey, delta)


## Opens every eye on the island.
func wake_now() -> void:
	if _woken:
		return
	_woken = true
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(self, "wake", 1.0, waking_time)


## Who to look at: the nearest character to the middle of the view.
func _prey() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else Vector3(0.0, 2.0, 30.0)
	var best := eye
	var nearest := INF
	for one: Node3D in get_tree().get_nodes_in_group(&"wades"):
		var away := one.global_position.distance_to(eye)
		if away < nearest:
			nearest = away
			best = one.global_position + Vector3.UP * 1.6
	return best


# --- Looks ---

func _flesh(settings: Dictionary[StringName, Variant]) -> ShaderMaterial:
	var look := PaintKit.material(FLESH_FAR if settings.has(&"own_haze") else FLESH, settings)
	_beating.append(look)
	if settings.has(&"own_haze"):
		_hazy.append(look)
	return look


func _eye(settings: Dictionary[StringName, Variant]) -> ShaderMaterial:
	var look := PaintKit.material(EYE_FAR if settings.has(&"own_haze") else EYE, settings)
	_eyes.append(look)
	if settings.has(&"own_haze"):
		_hazy.append(look)
	return look


func _add_far(mesh: Mesh, look: Material, place: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var instance := PaintKit.add_mesh(self, mesh, look, place)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


# --- Far away ---

func _build_sky_and_sea() -> void:
	var ball := SphereMesh.new()
	ball.radius = 3600.0
	ball.height = 7200.0
	_dome = PaintKit.material(DOME, {&"thread_color": BLOOD})
	_add_far(ball, _dome)
	var sea := PlaneMesh.new()
	sea.size = Vector2(7000.0, 7000.0)
	_sea = PaintKit.material(SEA, {&"rim_amount": 0.2, &"below_color": SICKLY})
	_add_far(sea, _sea, Transform3D(Basis(), Vector3.UP * TheWakingLand.SEA))


## The mood and weather still color this sky, though it has its own shape.
func _tint_sky(beat: float) -> void:
	_dome.set_shader_parameter(&"wake", wake)
	_dome.set_shader_parameter(&"beat", beat)
	var air := get_world_3d().environment
	if air == null:
		return
	_dome.set_shader_parameter(&"horizon_color", air.fog_light_color)
	_sea.set_shader_parameter(&"sky_color", air.fog_light_color)
	for look in _hazy:
		look.set_shader_parameter(&"haze_color", air.fog_light_color)
	var sky := air.sky.sky_material as ShaderMaterial if air.sky != null else null
	if sky != null:
		var tint: Variant = sky.get_shader_parameter(&"middle_color")
		if tint is Color:
			_dome.set_shader_parameter(&"mood_color", tint)


## The hill that is not a hill: one eye, wider than the island, set in a head that lies mostly under water.
func _build_watcher() -> void:
	var skin := _flesh({&"base_color": Color("4a3540"), &"deep_color": Color("1c1a24"), &"pattern": 0.009,
		&"vein_glow": 0.5, &"glow_color": BLOOD, &"throb": 1.6, &"fill": 0.12, &"rim_amount": 0.5, &"own_haze": 0.4})
	var big := FastNoiseLite.new()
	big.seed = map_seed + 5
	big.frequency = 0.011
	big.fractal_octaves = 4
	var shapes := WakingShapes.new()
	shapes.lump(Vector3(0.0, -25.0, -565.0), Vector3(260.0, 190.0, 185.0), 70.0, big, 56)
	shapes.lump(Vector3(0.0, -34.0, -425.0), Vector3(185.0, 62.0, 84.0), 26.0, big, 36) # What the eye rests in.
	# Folds of brow above and below the eye.
	for fold in 5:
		var rise := [66.0, 88.0, 108.0, -62.0, -80.0][fold] as float
		var wide := [112.0, 128.0, 140.0, 105.0, 118.0][fold] as float
		var path := PackedVector4Array()
		for step in 9:
			var across := step / 4.0 - 1.0
			path.append(Vector4(across * wide, WATCHER.y + rise * (1.0 - across * across * 0.75), -395.0 - absf(across) * 75.0 - fold % 3 * 22.0, 17.0 * (1.15 - across * across * 0.7)))
		shapes.tube(WakingShapes.smooth(path, 4), 14)
	_add_far(shapes.take_mesh(), skin)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 128
	ball.rings = 96
	var great := _eye({&"many_pupils": true, &"roll": 0.5, &"blink_pace": 0.032, &"blink_share": 0.035,
		&"iris_color": Color("d9a441"), &"iris_edge": Color("6b1f14"), &"white_color": Color("a89f8c"),
		&"lid_color": Color("4a3038"), &"glow": 0.85, &"fill": 0.32, &"own_haze": 0.16})
	_add_far(ball, great, Transform3D(Basis().scaled(Vector3.ONE * WATCHER_SIZE), WATCHER))
	# Lesser eyes, scattered over the head.
	var small := SphereMesh.new()
	small.radius = 1.0
	small.height = 2.0
	small.radial_segments = 40
	small.rings = 28
	var lesser := _eye({&"iris_color": Color("c9d06a"), &"iris_edge": Color("3d2a18"), &"white_color": Color("9c9484"),
		&"lid_color": Color("3d2a34"), &"glow": 0.8, &"fill": 0.3, &"roll": 0.7, &"blink_pace": 0.07, &"own_haze": 0.25})
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.mesh = small
	var places: Array[Transform3D] = []
	for spot: Vector4 in [Vector4(-150, 62, -445, 19), Vector4(-190, 28, -455, 12), Vector4(-128, 104, -470, 11), Vector4(146, 78, -450, 15),
			Vector4(176, 40, -448, 21), Vector4(205, 12, -470, 10), Vector4(118, 122, -480, 9), Vector4(-70, 146, -480, 12), Vector4(64, 150, -490, 8), Vector4(-215, 2, -475, 9)]:
		var place := Vector3(spot.x, spot.y + 32.0, spot.z)
		places.append(Transform3D(Basis.looking_at(place - Vector3(0.0, 10.0, 0.0), Vector3.UP).scaled(Vector3.ONE * spot.w), place))
	swarm.instance_count = places.size()
	for index in places.size():
		swarm.set_instance_transform(index, places[index])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = swarm
	instance.material_override = lesser
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Arms that rise from the sea all around, and one that reaches over the island.
func _build_arms() -> void:
	# Foot x and z, height, how far the tip curls sideways, thickness.
	var arms: Array[Array] = [
		[-150.0, -230.0, 210.0, 95.0, 13.0], [165.0, -245.0, 240.0, -110.0, 14.0], [-235.0, -330.0, 290.0, 60.0, 19.0],
		[270.0, -340.0, 260.0, 90.0, 18.0], [-190.0, 20.0, 170.0, -70.0, 11.0], [185.0, 70.0, 190.0, 80.0, 12.0],
		[-95.0, 165.0, 130.0, 60.0, 8.0], [80.0, 210.0, 210.0, -90.0, 12.0], [10.0, 330.0, 280.0, 120.0, 17.0]]
	for index in arms.size():
		var arm := arms[index]
		var foot := Vector2(arm[0], arm[1])
		var side := foot.orthogonal().normalized() * float(arm[3])
		var inward := -foot.normalized()
		var tall: float = arm[2]
		var thick: float = arm[4]
		var path := PackedVector4Array()
		for step: Array in [[-0.15, 0.0, 0.0, 1.15], [0.2, 0.05, -14.0, 1.0], [0.5, 0.3, -20.0, 0.78], [0.78, 0.6, 0.0, 0.52],
				[0.97, 1.0, 26.0, 0.32], [0.95, 1.45, 40.0, 0.19], [0.8, 1.6, 44.0, 0.1], [0.73, 1.42, 42.0, 0.03]]:
			var flat := foot + side * float(step[1]) + inward * float(step[2])
			path.append(Vector4(flat.x, tall * float(step[0]), flat.y, thick * float(step[3])))
		_add_arm(path, inward, thick, 7.0 + tall * 0.05, index * 1.9)
	# This one is close enough to see the cups, high overhead.
	_add_arm(PackedVector4Array([
		Vector4(118.0, -50.0, 48.0, 9.5), Vector4(112.0, 12.0, 44.0, 8.6), Vector4(84.0, 62.0, 34.0, 7.2), Vector4(34.0, 86.0, 22.0, 5.8),
		Vector4(-22.0, 82.0, 12.0, 4.3), Vector4(-64.0, 58.0, 8.0, 2.9), Vector4(-82.0, 26.0, 12.0, 1.7), Vector4(-76.0, 8.0, 20.0, 0.8), Vector4(-66.0, 10.0, 22.0, 0.25)]),
		Vector2(-1.0, 0.0), 9.0, 6.0, 4.0)


func _add_arm(path: PackedVector4Array, inward: Vector2, thick: float, sway: float, luck: float) -> void:
	var shapes := WakingShapes.new()
	shapes.tube(WakingShapes.smooth(path, 9), 20, Color.WHITE, Vector3(-inward.x, 0.0, -inward.y))
	var look := _flesh({&"base_color": Color("43323d"), &"deep_color": Color("16151f"), &"glow_color": SICKLY, &"suckers": 1.0,
		&"pattern": 0.7 / thick, &"sway": sway, &"luck": luck, &"fill": 0.06, &"rim_amount": 0.6})
	_add_far(shapes.take_mesh(), look).extra_cull_margin = sway * 1.5


func _build_strider() -> void:
	var strider := WakingStrider.new()
	strider.name = "Strider"
	add_child(strider)
	strider.build(
		_flesh({&"base_color": Color("37323c"), &"deep_color": Color("14141b"), &"pattern": 0.05, &"rim_amount": 0.6}),
		_flesh({&"base_color": Color("3a3038"), &"deep_color": Color("17141b"), &"glow_color": SICKLY, &"sway": 9.0, &"sway_speed": 0.3, &"pulses": 0.25}),
		_lumps)


# --- On the island ---

## You begin inside something that died, or that has not started living yet.
func _build_ribs() -> void:
	var shapes := WakingShapes.new()
	var body := StaticBody3D.new()
	body.name = "Ribs"
	add_child(body)
	for pair in 8:
		var z := 38.5 - pair * 4.0
		var size := 0.82 + 0.3 * sin((pair + 0.6) / 8.0 * PI)
		for side: float in [-1.0, 1.0]:
			var foot := terrain.ground(Vector2(side * 5.8 * size, z))
			var lean := _random.randf_range(-0.7, 0.7)
			var rough := PackedVector4Array([
				Vector4(side * 5.1 * size, foot.y - 1.3, z, 0.62), Vector4(side * 6.4 * size, foot.y + 2.0, z + lean * 0.3, 0.52),
				Vector4(side * 6.6 * size, foot.y + 5.6 * size, z + lean, 0.44), Vector4(side * 4.6 * size, foot.y + 8.9 * size, z + lean * 1.6, 0.32),
				Vector4(side * 1.9 * size, foot.y + 10.3 * size, z + lean * 2.0, 0.17), Vector4(side * 0.5, foot.y + 9.9 * size, z + lean * 2.3, 0.03)])
			if pair == 5 and side > 0.0: # One is broken off.
				rough = rough.slice(0, 3)
			var path := WakingShapes.smooth(rough, 5)
			shapes.tube(path, 10, Color.WHITE.darkened(_random.randf() * 0.18))
			WakingShapes.add_solid(body, path.slice(0, 11), 4.0)
			terrain.keep_clear(Vector2(foot.x, foot.z), 2.5, 1.0)
	PaintKit.add_mesh(self, shapes.take_mesh(), PaintKit.paint(BONE, PaintKit.Surface.BONE))


## A heart as big as a house, held in claws, and the veins that run from it under everything.
func _build_heart() -> void:
	var foot := terrain.ground(TheWakingLand.HEART)
	var middle := foot + Vector3.UP * HEART_HEIGHT
	var shapes := WakingShapes.new()
	shapes.lump(Vector3.ZERO, Vector3(1.75, 2.1, 1.6), 0.0, null, 32, Color.WHITE, Basis(Vector3.BACK, 0.35))
	shapes.lump(Vector3(0.75, 0.95, 0.1), Vector3(1.15, 1.05, 1.1), 0.0, null, 20, Color(0.85, 0.8, 0.85))
	shapes.lump(Vector3(-0.8, 1.05, -0.2), Vector3(0.95, 0.9, 0.95), 0.0, null, 20, Color(0.8, 0.78, 0.85))
	for vessel: Array in [[Vector3(0.1, 1.7, 0.0), Vector3(0.5, 3.4, 0.4), Vector3(2.6, 3.6, 1.2), Vector3(4.3, -HEART_HEIGHT - 0.6, 2.2), 0.42],
			[Vector3(-0.6, 1.6, 0.0), Vector3(-1.2, 3.2, -0.5), Vector3(-3.0, 2.8, -1.6), Vector3(-3.9, -HEART_HEIGHT - 0.6, -2.6), 0.36],
			[Vector3(0.0, -1.7, 0.0), Vector3(0.2, -2.6, 0.2), Vector3(-0.1, -3.2, 0.1), Vector3(0.0, -HEART_HEIGHT - 0.6, 0.0), 0.4]]:
		var path := PackedVector4Array()
		for index in 4:
			var point: Vector3 = vessel[index]
			path.append(Vector4(point.x, point.y, point.z, float(vessel[4]) * (1.0 - index * 0.1)))
		shapes.tube(WakingShapes.smooth(path, 8), 10, Color(0.8, 0.6, 0.7))
	PaintKit.add_mesh(self, shapes.take_mesh(), _flesh({&"base_color": Color("8a2a2e"), &"deep_color": Color("35101c"), &"glow_color": BLOOD,
		&"pattern": 0.5, &"throb": 0.2, &"vein_glow": 0.45, &"rim_amount": 0.4, &"fill": 0.1}), Transform3D(Basis(), middle))
	var body := StaticBody3D.new()
	body.name = "Heart"
	add_child(body)
	var core := SphereShape3D.new()
	core.radius = 2.4
	PaintKit.add_shape(body, core, Transform3D(Basis(), middle))
	var stem := CylinderShape3D.new()
	stem.radius = 0.6
	stem.height = 4.0
	PaintKit.add_shape(body, stem, Transform3D(Basis(), foot + Vector3.UP))
	for claw in 5:
		var out := Vector2.from_angle(claw * TAU / 5.0 + 0.5)
		var base := terrain.ground(TheWakingLand.HEART + out * 3.4)
		var rough := PackedVector4Array()
		for step: Array in [[3.0, -0.9, 0.42], [4.0, 1.6, 0.36], [3.9, 4.2, 0.27], [2.9, 6.2, 0.16], [1.9, 7.0, 0.02]]:
			rough.append(Vector4(foot.x + out.x * float(step[0]), base.y + float(step[1]), foot.z + out.y * float(step[0]), step[2]))
		var path := WakingShapes.smooth(rough, 5)
		shapes.tube(path, 9)
		WakingShapes.add_solid(body, path, 4.0)
	PaintKit.add_mesh(self, shapes.take_mesh(), PaintKit.paint(BONE.darkened(0.15), PaintKit.Surface.BONE))
	terrain.keep_clear(TheWakingLand.HEART, 9.0, 6.0)
	terrain.keep_bare(TheWakingLand.HEART, 8.0)
	_build_veins()


func _build_veins() -> void:
	var shapes := WakingShapes.new()
	var goals: Array[Vector2] = [TheWakingLand.ALTAR + Vector2(-5, 3), TheWakingLand.ALTAR + Vector2(5, 5), TheWakingLand.MAW + Vector2(-9, -5),
		TheWakingLand.MAW + Vector2(-9, 6), Vector2(-5, 34), Vector2(5, 25), Vector2(-33, -16), Vector2(-34, 12), Vector2(-20, 27)]
	for index in goals.size():
		var goal := goals[index]
		var way := goal - TheWakingLand.HEART
		var start := TheWakingLand.HEART + way.normalized() * 2.0
		var path := PackedVector4Array()
		var steps := int(way.length() / 0.7)
		for step in steps + 1:
			var t := step / float(steps)
			var spot := start.lerp(goal, t)
			var bend := terrain.detail_noise(spot.x * 1.6 + index * 90.0, spot.y * 1.6) * 11.0 * sin(t * PI)
			spot += way.normalized().orthogonal() * bend
			if spot.distance_to(TheWakingLand.MAW) < TheWakingLand.THROAT + 1.0 or terrain.from_drop(spot.x, spot.y) < 1.5:
				break
			var thick := lerpf(0.3, 0.07, t)
			var place := terrain.ground(spot)
			path.append(Vector4(place.x, place.y + thick * 0.25, place.z, thick))
			if step > 6 and step % 9 == 4: # A twig off to one side.
				_add_twig(shapes, spot, way.angle() + (0.9 if step % 2 == 0 else -0.9), thick * 0.6)
		if path.size() > 3:
			shapes.tube(path, 7)
	PaintKit.add_mesh(self, shapes.take_mesh(), _flesh({&"base_color": Color("6b2a35"), &"deep_color": Color("2a121d"), &"glow_color": BLOOD,
		&"pattern": 0.6, &"pulses": 1.5, &"rim_amount": 0.25})).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_twig(shapes: WakingShapes, from: Vector2, angle: float, thick: float) -> void:
	var path := PackedVector4Array()
	var spot := from
	var count := _random.randi_range(6, 13)
	for step in count:
		if terrain.from_drop(spot.x, spot.y) < 1.5 or spot.distance_to(TheWakingLand.MAW) < TheWakingLand.THROAT + 1.0:
			break
		var place := terrain.ground(spot)
		var size := thick * (1.0 - step / float(count) * 0.85)
		path.append(Vector4(place.x, place.y + size * 0.2, place.z, size))
		angle += _random.randf_range(-0.35, 0.35)
		spot += Vector2.from_angle(angle) * 0.6
	if path.size() > 2:
		shapes.tube(path, 6)


## A mouth in the ground, big enough for a house.
func _build_maw() -> void:
	var middle := terrain.ground(TheWakingLand.MAW)
	var disc := CylinderMesh.new()
	disc.top_radius = TheWakingLand.THROAT + 0.5
	disc.bottom_radius = disc.top_radius
	disc.height = 0.02
	disc.radial_segments = 48
	var look := PaintKit.bare_material(THROAT, {&"noise": PaintKit.NOISE, &"radius": TheWakingLand.THROAT + 0.5})
	_beating.append(look)
	PaintKit.add_mesh(self, disc, look, Transform3D(Basis(), middle + Vector3.UP * 0.18)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new()
	body.name = "Maw"
	add_child(body)
	# Nobody falls in, however much they would like to.
	var lid := CylinderShape3D.new()
	lid.radius = TheWakingLand.THROAT + 0.2
	lid.height = 9.0
	PaintKit.add_shape(body, lid, Transform3D(Basis(), middle + Vector3.UP * 3.0))
	var shapes := WakingShapes.new()
	var gums := WakingShapes.new()
	for row in 3:
		var radius := TheWakingLand.THROAT + 0.75 + row * 1.9
		var count := 17 + row * 5
		var ring := PackedVector4Array()
		for tooth in count:
			var angle := (tooth + row * 0.5 + _random.randf_range(-0.18, 0.18)) * TAU / count
			var out := Vector2.from_angle(angle)
			var foot := terrain.ground(TheWakingLand.MAW + out * radius)
			ring.append(Vector4(foot.x, foot.y - 0.08, foot.z, 0.42 - row * 0.08))
			if _random.randf() < 0.08: # A gap.
				continue
			var tall := _random.randf_range(1.3, 2.1) * (1.0 - row * 0.24)
			var inward := Vector3(-out.x, 0.0, -out.y)
			var rough := PackedVector4Array()
			for step: Array in [[-0.3, 0.0, 0.24], [0.35, 0.02, 0.2], [0.7, 0.18, 0.12], [1.0, 0.45, 0.012]]:
				var point := foot + Vector3.UP * tall * float(step[0]) + inward * tall * float(step[1])
				rough.append(Vector4(point.x, point.y, point.z, float(step[2]) * (1.0 - row * 0.14)))
			var path := WakingShapes.smooth(rough, 3)
			shapes.tube(path, 7, Color.WHITE.darkened(_random.randf() * 0.25))
			WakingShapes.add_solid(body, path.slice(0, 7), 40.0)
		ring.append(ring[0])
		gums.tube(WakingShapes.smooth(ring, 3), 8)
	PaintKit.add_mesh(self, shapes.take_mesh(), PaintKit.paint(Color("b0a283"), PaintKit.Surface.BONE))
	PaintKit.add_mesh(self, gums.take_mesh(), _flesh({&"base_color": Color("8a3a44"), &"deep_color": Color("401a26"), &"pattern": 0.5, &"throb": 0.07}))
	terrain.keep_clear(TheWakingLand.MAW, 13.0, 11.0)
	terrain.keep_bare(TheWakingLand.MAW, 11.0)


## A hole in the world, held in turning rings, and steps that lead up to nowhere.
func _build_altar() -> void:
	var foot := terrain.ground(TheWakingLand.ALTAR)
	var middle := foot + Vector3.UP * 5.6
	var stone := PaintKit.paint(colors.stone_color.darkened(0.15), PaintKit.Surface.STONE)
	var runes := PaintKit.glowing(SICKLY, 1.5)
	runes.set_shader_parameter(&"glow_up_close", 0.4)
	PaintKit.add_mesh(self, QuadMesh.new(), PaintKit.bare_material(ABSENCE, {&"noise": PaintKit.NOISE, &"size": 4.6, &"ring_color": Color("bff5de")}),
		Transform3D(Basis(), middle)).extra_cull_margin = 6.0
	for index in 3:
		var ring := Node3D.new()
		ring.position = middle
		ring.rotation = Vector3(0.5 + index * 0.75, index * 1.1, 0.35 - index * 0.5)
		add_child(ring)
		_rings.append(ring)
		var radius := 2.7 + index * 0.75
		PaintKit.add_mesh(ring, PaintKit.arc(radius, 0.3, 0.3, 0.0, TAU * (0.93 - index * 0.07), 72), stone)
		for mark in 14 + index * 4:
			var angle := mark * TAU * (0.9 - index * 0.07) / (14 + index * 4) + 0.08
			var wide := _random.randf_range(0.02, 0.07)
			PaintKit.add_mesh(ring, PaintKit.arc(radius, 0.16, 0.33, angle, angle + wide, 2), runes)
	# Marks on the ground, which nobody carved.
	for circle: Vector3 in [Vector3(4.6, 0.0, 5.5), Vector3(5.2, 1.0, 6.9), Vector3(6.4, 2.4, 6.4)]:
		_add_ground_mark(circle.x, circle.y, circle.y + circle.z * 0.82, runes)
	for index in 9:
		var angle := index * TAU / 9.0
		var out := Vector2.from_angle(angle)
		_add_ground_line(TheWakingLand.ALTAR + out * 5.2, TheWakingLand.ALTAR + out.rotated(0.35) * 6.4, runes)
	# Black needles, all leaning in to listen.
	for index in 8:
		var angle := lerpf(-0.25, PI + 0.25, index / 7.0) + PI
		var spot := TheWakingLand.ALTAR + Vector2.from_angle(angle) * 8.6
		if absf(spot.x) < 3.4 or terrain.from_drop(spot.x, spot.y) < 1.8:
			continue
		var tall := _random.randf_range(4.0, 7.5)
		var toward := (TheWakingLand.ALTAR - spot).normalized()
		var turn := Basis(Vector3(toward.y, 0.0, -toward.x), 0.0).rotated(Vector3(toward.y, 0.0, -toward.x).normalized(), 0.2)
		PaintKit.add_block(self, Vector3(0.9, tall, 0.7), Transform3D(turn * Basis(Vector3.UP, angle), terrain.ground(spot) + turn * Vector3.UP * tall * 0.42), stone, _random)
	for index in 30:
		var angle := 0.5 + index * 0.42
		var out := 7.0 + index * 0.55
		var spot := TheWakingLand.ALTAR + Vector2.from_angle(angle) * out
		var place := Vector3(spot.x, foot.y + 3.4 + index * 1.5 + index * index * 0.03, spot.y)
		var holder := Node3D.new() # `add_block` makes solid pieces; these only need the shape.
		PaintKit.add_block(holder, Vector3(2.3, 0.34, 1.1), Transform3D.IDENTITY, stone, _random, false)
		var slab: MeshInstance3D = holder.get_child(0).get_child(0)
		_slabs.append(PaintKit.add_mesh(self, slab.mesh, stone))
		holder.free()
		_slab_places.append(Transform3D(Basis(Vector3.UP, -angle), place))
	terrain.keep_clear(TheWakingLand.ALTAR, 10.0, 7.0)
	terrain.keep_bare(TheWakingLand.ALTAR, 7.5)


func _add_ground_mark(radius: float, from: float, to: float, look: Material) -> void:
	var steps := int((to - from) * radius / 0.5)
	for step in steps:
		var a := TheWakingLand.ALTAR + Vector2.from_angle(lerpf(from, to, step / float(steps))) * radius
		var b := TheWakingLand.ALTAR + Vector2.from_angle(lerpf(from, to, (step + 1) / float(steps))) * radius
		_add_ground_line(a, b, look)


func _add_ground_line(from: Vector2, to: Vector2, look: Material) -> void:
	var a := terrain.ground(from)
	var b := terrain.ground(to)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.07, 0.05, a.distance_to(b) + 0.03)
	PaintKit.add_mesh(self, mesh, look, Transform3D(Basis.looking_at(b - a), (a + b) * 0.5 + Vector3.UP * 0.03)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Rows of worshippers around the altar, with a way left open, and a few who came to sit by a fire.
func _build_crowd() -> void:
	var spots: Array[Vector3] = []
	for row in 5:
		var radius := 10.0 + row * 3.3
		var count := int(radius * 1.25)
		for index in count:
			var angle := lerpf(0.32, PI - 0.32, (index + 0.5) / count) + _random.randf_range(-0.035, 0.035)
			var spot := TheWakingLand.ALTAR + Vector2.from_angle(angle) * (radius + _random.randf_range(-0.4, 0.4))
			if absf(spot.x) < 2.8 or terrain.from_drop(spot.x, spot.y) < 3.4 or not terrain.can_stand(spot.x, spot.y):
				continue
			if spot.distance_to(TheWakingLand.MAW) < 14.5 or spot.distance_to(TheWakingLand.HEART) < 9.0 or _random.randf() < 0.1:
				continue
			if spot.distance_to(Vector2(3.6 * signf(spot.x), -15.0)) < 1.3 or spot.distance_to(Vector2(3.6 * signf(spot.x), -24.5)) < 1.3:
				continue
			var way := TheWakingLand.ALTAR - spot
			spots.append(Vector3(spot.x, spot.y, atan2(-way.x, -way.y)))
	for index in 6:
		if index == 1: # A place is free.
			continue
		var out := Vector2.from_angle(index * TAU / 6.0 + 0.4)
		var spot := Vector2(17.0, 23.0) + out * 2.6
		spots.append(Vector3(spot.x, spot.y, atan2(out.x, out.y)))
	_crowd = WakingCrowd.new()
	_crowd.name = "Crowd"
	add_child(_crowd)
	_crowd.build(self, spots, _lumps)


## Something is holding on to the edge of the island.
func _build_hand() -> void:
	var way := Vector2(-0.86, -0.51).normalized()
	var lip := (terrain as TheWakingLand).lip(way)
	var along := way.orthogonal()
	var shapes := WakingShapes.new()
	var nails := WakingShapes.new()
	var body := StaticBody3D.new()
	body.name = "Hand"
	add_child(body)
	for finger in 4:
		var shift := along * (finger - 1.5) * 4.3
		var reach := [5.0, 7.4, 7.0, 4.6][finger] as float
		var thick := [1.15, 1.3, 1.25, 1.0][finger] as float
		var spread_out := along * (finger - 1.5) * 0.5
		var tip := way * (lip - reach) + shift + spread_out
		var ground_height := terrain.height_at(tip.x, tip.y)
		var edge := terrain.height_at(way.x * (lip - 1.5) + shift.x, way.y * (lip - 1.5) + shift.y)
		var rough := PackedVector4Array()
		for step: Array in [[10.0, -20.0, 1.5], [7.0, -9.0, 1.4], [4.2, -0.5, 1.25], [1.6, 3.1, 1.3], [-reach * 0.45, 3.3, 1.1], [-reach * 0.8, 1.9, 1.02], [-reach, 0.75, 0.75]]:
			var flat := way * (lip + float(step[0])) + shift + spread_out * (1.0 if float(step[0]) < 0.0 else 0.0)
			var level := lerpf(edge, ground_height, clampf(-float(step[0]) / reach, 0.0, 1.0))
			rough.append(Vector4(flat.x, level + float(step[1]), flat.y, thick * float(step[2])))
		var path := WakingShapes.smooth(rough, 6)
		shapes.tube(path, 16)
		WakingShapes.add_solid(body, path, 30.0)
		var point := path[path.size() - 1]
		var before := path[path.size() - 5]
		var ahead := Vector3(point.x - before.x, point.y - before.y, point.z - before.z).normalized()
		var right := ahead.cross(Vector3.UP).normalized()
		var up := right.cross(ahead)
		nails.lump(Vector3(point.x, point.y, point.z) + up * point.w * 0.62 + ahead * 0.25, Vector3(point.w * 0.62, point.w * 0.24, point.w * 1.05), 0.0, null, 12, Color.WHITE, Basis(right, up, -ahead))
		terrain.keep_clear(tip, 5.0, 3.5)
	PaintKit.add_mesh(self, shapes.take_mesh(), _flesh({&"base_color": Color("6e6a6a"), &"deep_color": Color("3b3841"), &"pattern": 0.22, &"glow_color": BLOOD, &"rim_amount": 0.5}))
	PaintKit.add_mesh(self, nails.take_mesh(), PaintKit.paint(Color("3a3230")))
	# It has found you.
	for finger: int in [1, 2]:
		var knuckle := way * (lip + 1.2) + along * (finger - 1.5) * 4.3
		_add_eye(Vector3(knuckle.x, terrain.height_at(way.x * (lip - 1.5), way.y * (lip - 1.5)) + 4.0, knuckle.y), Vector3(-way.x, 0.75, -way.y), 0.85)


## Growths on the ground, thick with eyes.
func _build_lumps() -> void:
	var shapes := WakingShapes.new()
	var body := StaticBody3D.new()
	body.name = "Growths"
	add_child(body)
	for spot: Vector3 in [Vector3(-9.5, 16.0, 1.5), Vector3(10.0, 12.5, 1.15), Vector3(-27.0, 14.0, 1.9), Vector3(-14.0, 26.0, 1.2),
			Vector3(28.0, 17.0, 1.6), Vector3(8.0, -5.5, 1.0), Vector3(-9.0, -5.0, 1.3), Vector3(-31.0, -13.0, 1.4), Vector3(26.0, -17.0, 1.5)]:
		var flat := Vector2(spot.x, spot.y)
		if terrain.from_drop(flat.x, flat.y) < 3.0:
			continue
		var size := spot.z
		var middle := terrain.ground(flat)
		shapes.lump(middle, Vector3(size * 1.15, size * 1.25, size), size * 0.5, _lumps, 18)
		for bud in 3:
			var out := Vector2.from_angle(bud * 2.1 + spot.x) * size * 0.95
			shapes.lump(middle + Vector3(out.x, 0.0, out.y), Vector3.ONE * size * _random.randf_range(0.45, 0.7), 0.1, _lumps, 12)
		var shape := SphereShape3D.new()
		shape.radius = size * 1.3
		PaintKit.add_shape(body, shape, Transform3D(Basis(), middle - Vector3.UP * size * 0.05))
		terrain.keep_clear(flat, size * 2.5, size * 1.8)
		var used: Array[Vector4] = []
		for attempt in 90:
			if used.size() >= 11:
				break
			var way := Vector3(_random.randf_range(-1.0, 1.0), _random.randf_range(0.12, 1.0), _random.randf_range(-1.0, 1.0)).normalized()
			var wide := size * _random.randf_range(0.09, 0.34)
			var place := middle + way * Vector3(size * 1.15, size * 1.25, size) * 0.98
			if used.any(func(other: Vector4) -> bool: return place.distance_to(Vector3(other.x, other.y, other.z)) < (wide + other.w) * 1.05):
				continue
			used.append(Vector4(place.x, place.y, place.z, wide))
			_add_eye(place, way, wide)
	PaintKit.add_mesh(self, shapes.take_mesh(), _flesh({&"base_color": Color("6a3a44"), &"deep_color": Color("2c1822"), &"glow_color": BLOOD,
		&"pattern": 0.5, &"throb": 0.05, &"vein_glow": 0.12, &"rim_amount": 0.3}))


func _add_eye(place: Vector3, way: Vector3, size: float) -> void:
	_small_eyes.append(Transform3D(Basis.looking_at(-way.normalized(), Vector3.UP).scaled(Vector3.ONE * size), place))


func _build_small_eyes() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 40
	ball.rings = 28
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.mesh = ball
	swarm.instance_count = _small_eyes.size()
	for index in _small_eyes.size():
		swarm.set_instance_transform(index, _small_eyes[index])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = swarm
	instance.material_override = _eye({&"opens_within": 17.0, &"roll": 0.75, &"blink_pace": 0.16, &"lid_color": Color("6a3a44"),
		&"iris_color": Color("d8c04a"), &"iris_edge": Color("4a1a10"), &"glow": 0.55, &"fill": 0.12})
	add_child(instance)


func _place_lights() -> void:
	# Somebody still tends these.
	add_light(MapLights.Kind.LANTERN, Vector2(3.2, 28.0), 180.0)
	add_light(MapLights.Kind.CAMPFIRE, Vector2(17.0, 23.0))
	for side: float in [-1.0, 1.0]:
		add_light(MapLights.Kind.TORCH, Vector2(side * 3.6, -15.0))
		add_light(MapLights.Kind.TORCH, Vector2(side * 3.6, -24.5))
	add_light(MapLights.Kind.CRYSTAL, TheWakingLand.ALTAR + Vector2(-3.4, 2.2))
	add_light(MapLights.Kind.CRYSTAL, TheWakingLand.ALTAR + Vector2(3.6, 1.6))
	# These beat with the heart.
	for spot: Vector2 in [TheWakingLand.HEART + Vector2(1.7, 1.9), TheWakingLand.HEART + Vector2(-1.4, -2.0), TheWakingLand.MAW + Vector2(-8.5, 0.5), TheWakingLand.MAW + Vector2(5.5, -6.5)]:
		add_light(MapLights.Kind.CRYSTAL, spot, 0.0, BLOOD)
		var one: MapLights.Lit = lights.lit[lights.lit.size() - 1]
		_red.append(one)
		_red_energy.append(one.energy)
