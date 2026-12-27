class_name WakingCrowd
extends Node3D
## Stone worshippers. They never move while anyone is looking.

const KINDS: int = 3
## Within this many metres they turn toward you. Farther away they go back to their prayers.
const NOTICE: float = 26.0

## Whether they have woken.
var awake: bool = false

var _places: Array[Vector3] = []
var _facing: PackedFloat32Array = [] # Where each one looks now, in radians.
var _devotion: PackedFloat32Array = [] # Where it belongs.
var _sizes: PackedFloat32Array = []
var _swarms: Array[MultiMesh] = []
var _until_look: float = 0.0


## `spots` holds x, z and the direction each one faces.
func build(map: GameMap, spots: Array[Vector3], noise: FastNoiseLite) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = map.map_seed + 300
	var body := StaticBody3D.new()
	add_child(body)
	for spot in spots:
		var place := map.terrain.ground(Vector2(spot.x, spot.y)) - Vector3.UP * 0.08
		var size := random.randf_range(0.9, 1.22)
		_places.append(place)
		_facing.append(spot.z + random.randf_range(-0.08, 0.08))
		_devotion.append(_facing[_facing.size() - 1])
		_sizes.append(size)
		var shape := CylinderShape3D.new()
		shape.radius = 0.42 * size
		shape.height = 3.0
		PaintKit.add_shape(body, shape, Transform3D(Basis(), place + Vector3.UP * 1.4))
		map.terrain.keep_clear(Vector2(spot.x, spot.y), 1.5, 0.8)
	var look := PaintKit.paint(Color.WHITE)
	for kind in KINDS:
		var swarm := MultiMesh.new()
		swarm.transform_format = MultiMesh.TRANSFORM_3D
		swarm.mesh = _figure(kind, map.colors.stone_color, noise)
		swarm.instance_count = ceili((_places.size() - kind) / float(KINDS))
		_swarms.append(swarm)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = swarm
		instance.material_override = look
		add_child(instance)
	for index in _places.size():
		_show(index)


## Call every frame with whoever they should turn toward.
func watch(prey: Vector3, delta: float) -> void:
	_until_look -= delta
	if not awake or _until_look > 0.0:
		return
	_until_look = 0.15
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var right := camera.global_basis.x
	for index in _places.size():
		var place := _places[index]
		var seen := false
		for height: float in [0.0, 1.1, 2.4]:
			for side: float in [-1.6, 0.0, 1.6]: # A margin, so nobody catches one at the edge of the picture.
				seen = seen or camera.is_position_in_frustum(place + Vector3.UP * height + right * side)
		if seen:
			continue
		var way := prey - place
		var goal := atan2(-way.x, -way.z) if way.length() < NOTICE else _devotion[index]
		if absf(angle_difference(_facing[index], goal)) > 0.06:
			_facing[index] = goal
			_show(index)


func _show(index: int) -> void:
	_swarms[index % KINDS].set_instance_transform(index / KINDS,
		Transform3D(Basis(Vector3.UP, _facing[index]).scaled(Vector3.ONE * _sizes[index]), _places[index]))


## A hooded robe with a blank face, looking along -Z. Kinds: praying, reaching up, and bowed.
func _figure(kind: int, stone: Color, noise: FastNoiseLite) -> ArrayMesh:
	var shapes := WakingShapes.new()
	var robe := stone.lightened(0.04 * kind)
	var bow := 0.42 if kind == 2 else 0.0
	var head := Vector3(0.0, 1.66 - bow * 0.55, -0.16 - bow)
	shapes.tube(WakingShapes.smooth(PackedVector4Array([
		Vector4(0.0, -0.25, 0.04, 0.5), Vector4(0.0, 0.05, 0.03, 0.46), Vector4(0.0, 0.7, 0.05, 0.31),
		Vector4(0.0, 1.25 - bow * 0.2, 0.02 - bow * 0.3, 0.29), Vector4(0.0, 1.47 - bow * 0.4, -0.03 - bow * 0.65, 0.2)]), 4), 11, robe, Vector3.FORWARD)
	# The hood, the darkness in it, and what looks out.
	shapes.lump(head + Vector3(0.0, 0.05, 0.05), Vector3(0.21, 0.27, 0.24), 0.05, noise, 10, robe.darkened(0.08))
	shapes.tube(WakingShapes.smooth(PackedVector4Array([
		Vector4(0.0, head.y + 0.02, head.z + 0.06, 0.215), Vector4(0.0, head.y + 0.23, head.z + 0.1, 0.15),
		Vector4(0.0, head.y + 0.4, head.z + 0.2, 0.07), Vector4(0.0, head.y + 0.45, head.z + 0.34, 0.015)]), 3), 9, robe.darkened(0.08), Vector3.FORWARD)
	shapes.lump(head + Vector3(0.0, 0.0, -0.105), Vector3(0.145, 0.2, 0.12), 0.0, null, 8, Color(0.02, 0.02, 0.03))
	shapes.lump(head + Vector3(0.0, -0.01, -0.15), Vector3(0.095, 0.145, 0.09), 0.0, null, 8, Color(0.74, 0.7, 0.62))
	for hole: Vector3 in [Vector3(-0.036, 0.02, -0.222), Vector3(0.036, 0.02, -0.222), Vector3(0.0, -0.075, -0.212)]:
		shapes.lump(head + hole, Vector3(0.017, 0.034, 0.02), 0.0, null, 5, Color(0.01, 0.01, 0.01))
	for side: float in [-1.0, 1.0]:
		var hand := Vector3(side * 0.05, 1.12, -0.36)
		var elbow := Vector3(side * 0.34, 1.02, -0.12)
		if kind == 1:
			hand = Vector3(side * 0.42, 2.25, -0.32)
			elbow = Vector3(side * 0.42, 1.6, -0.1)
		elif kind == 2:
			hand = Vector3(side * 0.14, 0.62, -0.62)
			elbow = Vector3(side * 0.3, 0.85, -0.3)
		shapes.tube(WakingShapes.smooth(PackedVector4Array([
			Vector4(side * 0.2, 1.36 - bow * 0.3, -0.02 - bow * 0.5, 0.12), Vector4(elbow.x, elbow.y, elbow.z, 0.11),
			Vector4(hand.x, hand.y, hand.z, 0.1 if kind != 1 else 0.075)]), 4), 7, robe.darkened(0.05))
		shapes.lump(hand + (hand - elbow).normalized() * 0.1, Vector3(0.05, 0.09, 0.05), 0.0, null, 6, Color(0.5, 0.47, 0.44))
	return shapes.take_mesh()
