class_name ShotBeam
extends MeshInstance3D
## What lightning and light leave in the air between the gun and the target. Drawn by shaders/shot_beam.gdshader.

const SHADER: Shader = preload("res://shaders/shot_beam.gdshader")
const BOLT_LIFE: float = 0.34
const RAY_LIFE: float = 0.55
## Lightning is drawn anew this many times while it lasts.
const FLICKERS: int = 4

var _age: float = 0.0
var _life: float = 1.0


static func draw(world: Node3D, element: ShotElement, from: Vector3, to: Vector3) -> void:
	var beam := ShotBeam.new()
	var crooked := element.key == &"lightning"
	beam._life = BOLT_LIFE if crooked else RAY_LIFE
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if crooked:
		for flicker in FLICKERS:
			_add_bolt(tool, from, to, flicker)
	else:
		_add_strip(tool, PackedVector3Array([from, from.lerp(to, 0.5), to]), 1.0, 1.0, 0)
	beam.mesh = tool.commit()
	beam.material_override = PaintKit.bare_material(SHADER, {&"edge": element.color, &"width": 0.42 if crooked else 0.30,
			&"flickers": float(FLICKERS) if crooked else 1.0})
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.layers = WaterMirror.UNREFLECTED
	beam.extra_cull_margin = 2.0
	beam.top_level = true
	world.add_child(beam)
	beam.global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	set_instance_shader_parameter(&"age", minf(_age / _life, 1.0))
	_age += delta
	if _age > _life:
		queue_free()


## A crooked line with side branches. Every flicker takes a somewhat different way.
static func _add_bolt(tool: SurfaceTool, from: Vector3, to: Vector3, flicker: int) -> void:
	var far := from.distance_to(to)
	var main := _crooked(from, to, minf(far * 0.055, 1.1), 7 if far > 18.0 else 6)
	_add_strip(tool, main, 1.0, 0.75, flicker)
	for branch in 4:
		var start := randi_range(main.size() / 6, main.size() * 5 / 6)
		var away := Vector3(randf_range(-1.0, 1.0), randf_range(-0.8, 1.0), randf_range(-1.0, 1.0)).normalized()
		var ahead := (to - from).normalized()
		_add_strip(tool, _crooked(main[start], main[start] + (ahead + away * 0.8) * minf(far * randf_range(0.05, 0.16), 3.2), 0.22, 4), 0.45, 0.05, flicker)


## Bends a straight line again and again, half as far each time.
static func _crooked(from: Vector3, to: Vector3, bend: float, times: int) -> PackedVector3Array:
	var points := PackedVector3Array([from, to])
	for time in times:
		var finer := PackedVector3Array([points[0]])
		for index in points.size() - 1:
			var middle := points[index].lerp(points[index + 1], randf_range(0.4, 0.6))
			finer.append(middle + Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * bend)
			finer.append(points[index + 1])
		points = finer
		bend *= 0.52
	return points


static func _add_strip(tool: SurfaceTool, points: PackedVector3Array, first: float, last: float, flicker: int) -> void:
	for index in points.size() - 1:
		for corner: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1)]:
			var at := index + corner.x
			var along := (points[mini(at + 1, points.size() - 1)] - points[maxi(at - 1, 0)]).normalized()
			var share := float(at) / (points.size() - 1)
			tool.set_normal(along)
			tool.set_uv(Vector2(corner.y, share))
			tool.set_uv2(Vector2(lerpf(first, last, share), flicker))
			tool.add_vertex(points[at])
