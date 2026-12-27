class_name AirLife
extends Node3D
## Small signs of life: leaves on the wind, distant birds and fireflies.

const BIRDS: Shader = preload("res://shaders/birds.gdshader")
const FIREFLY: Shader = preload("res://shaders/firefly.gdshader")
const LEAVES: int = 170
const FIREFLIES: int = 110
const FIREFLY_REACH: float = 24.0

@export var leaf_colors: Array[Color] = [Color("c98a3a"), Color("b9543a"), Color("8fa04a"), Color("d8b050")]
## Each flock: middle of its circle, and the circle's radius.
@export var flocks: Array[Vector4] = [
	Vector4(35.0, 34.0, -150.0, 45.0), Vector4(-70.0, 60.0, -270.0, 80.0), Vector4(40.0, 42.0, -40.0, 38.0)]

var _leaves: MultiMeshInstance3D
var _leaf_look: ShaderMaterial
var _fireflies: MultiMeshInstance3D
var _firefly_look: ShaderMaterial
var _firefly_homes := PackedVector3Array()
var _next_firefly: int = 0
var _bird_looks: Array[ShaderMaterial] = []
var _flock_nodes: Array[MultiMeshInstance3D] = []
var _travelled := Vector3.ZERO
var _wind: float = 1.0
var _middle := Vector3.ZERO
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	_leaf_look = PaintKit.bare_material(WeatherEffects.FALLING, {
		&"kind": 2, &"box": Vector3(36.0, 13.0, 36.0), &"piece": Vector2(0.085, 0.15), &"noise": PaintKit.NOISE})
	_leaves = WeatherEffects.make_swarm(self, QuadMesh.new(), LEAVES, _leaf_look, leaf_colors)
	_leaves.layers = WaterMirror.UNREFLECTED

	_firefly_look = PaintKit.bare_material(FIREFLY)
	_fireflies = WeatherEffects.make_swarm(self, QuadMesh.new(), FIREFLIES, _firefly_look)
	_firefly_homes.resize(FIREFLIES)
	_firefly_homes.fill(Vector3.ONE * 9999.0)
	for index in FIREFLIES:
		_fireflies.multimesh.set_instance_transform(index, Transform3D(Basis(), Vector3.DOWN * 9999.0))

	var bird := _bird_mesh()
	for index in flocks.size():
		var flock := flocks[index]
		var look := PaintKit.bare_material(BIRDS, {
			&"center": Vector3(flock.x, flock.y, flock.z), &"radius": flock.w,
			&"pace": (0.13 if index % 2 == 0 else -0.1), &"size": [1.5, 2.6, 1.0][index % 3]})
		_bird_looks.append(look)
		_flock_nodes.append(WeatherEffects.make_swarm(self, bird, [13, 19, 6][index % 3], look))


## All amounts run from 0 (none) to about 1 (plenty).
func show_life(leaves: float, birds: float, fireflies: float, wind: float) -> void:
	_wind = wind
	_leaves.multimesh.visible_instance_count = clampi(int(LEAVES * 0.6 * leaves), 0, LEAVES)
	_leaves.visible = leaves > 0.01
	_firefly_look.set_shader_parameter(&"amount", clampf(fireflies, 0.0, 1.0))
	_fireflies.visible = fireflies > 0.01
	for index in _flock_nodes.size():
		_bird_looks[index].set_shader_parameter(&"amount", clampf(birds, 0.0, 1.0))
		_flock_nodes[index].visible = birds > 0.01


func show_light(light: Color) -> void:
	var tint := light.srgb_to_linear()
	_leaf_look.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b) * 1.3)


func follow(place: Vector3) -> void:
	_middle = place


func _process(delta: float) -> void:
	_travelled += (WeatherEffects.WIND * (0.6 + 2.0 * _wind) + Vector3.DOWN * 0.45) * delta
	_leaf_look.set_shader_parameter(&"travelled", _travelled)


## Gives far-away fireflies a new home near the player, just above whatever ground is there.
func _physics_process(_delta: float) -> void:
	if not _fireflies.visible:
		return
	var space := get_world_3d().direct_space_state
	for attempt in 8:
		_next_firefly = (_next_firefly + 1) % FIREFLIES
		if _firefly_homes[_next_firefly].distance_to(_middle) < FIREFLY_REACH + 4.0:
			continue
		var spread := Vector2.from_angle(_random.randf() * TAU) * lerpf(3.0, FIREFLY_REACH, _random.randf())
		var top := _middle + Vector3(spread.x, 5.0, spread.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 20.0))
		if hit.is_empty():
			continue
		var home: Vector3 = hit["position"] + Vector3.UP * _random.randf_range(0.6, 1.9)
		_firefly_homes[_next_firefly] = home
		_fireflies.multimesh.set_instance_transform(_next_firefly, Transform3D(Basis(), home))


## Two swept wings and a slim body. UV.x runs from wingtip to wingtip, UV.y from tail to beak.
func _bird_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var points: Array[Vector2] = [
			Vector2(0.0, 0.18), Vector2(0.45 * side, 0.26), Vector2(0.0, -0.14),
			Vector2(0.45 * side, 0.26), Vector2(0.5 * side, 0.0), Vector2(0.0, -0.14),
			Vector2(0.45 * side, 0.26), Vector2(side, -0.08), Vector2(0.5 * side, 0.0),
			Vector2(0.0, 0.42), Vector2(0.07 * side, 0.1), Vector2(0.0, -0.5)]
		for point in points:
			tool.set_uv(point)
			tool.add_vertex(Vector3(point.x, 0.0, point.y))
	return tool.commit()
