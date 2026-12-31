class_name ShotBolt
extends MeshInstance3D
## The streak of a fast shot: a hot tip and the trail behind it, from the gun to wherever the tip is. Drawn by shaders/shot_bolt.gdshader.
## After the hit it stays for as long as its trail hangs in the air, and then frees itself.

const SHADER: Shader = preload("res://shaders/shot_bolt.gdshader")
const NOISE: Texture2D = preload("res://art/soft_noise.tres")
const PIECES: int = 48

static var _line: ArrayMesh

var _ended: float = -1.0
var _life: float = 0.5


static func draw(world: Node3D, element: ShotElement, from: Vector3, ahead: Vector3) -> ShotBolt:
	var bolt := ShotBolt.new()
	if _line == null:
		_line = _make_line()
	bolt.mesh = _line
	bolt._life = element.trail_life
	bolt.material_override = PaintKit.bare_material(SHADER, {&"noise": NOISE, &"edge": element.color, &"smoke_color": element.trail_color,
			&"smoke": element.trail_smoke, &"hole": 1.0 if element.swallows else 0.0, &"width": element.bolt_width,
			&"bolt": element.bolt_length, &"speed": element.speed, &"life": element.trail_life})
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.layers = WaterMirror.UNREFLECTED
	bolt.custom_aabb = AABB(from, Vector3.ZERO).expand(from + ahead * Shot.FARTHEST).grow(2.0)
	bolt.top_level = true
	world.add_child(bolt)
	bolt.global_transform = Transform3D.IDENTITY
	bolt.set_instance_shader_parameter(&"start", from)
	bolt.reach(from)
	return bolt


static func forget() -> void:
	_line = null


func reach(tip: Vector3) -> void:
	set_instance_shader_parameter(&"tip", tip)


func end() -> void:
	_ended = 0.0


func _process(delta: float) -> void:
	if _ended < 0.0:
		return
	_ended += delta
	set_instance_shader_parameter(&"ended", _ended)
	if _ended > _life:
		queue_free()


static func _make_line() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in PIECES:
		for corner: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1)]:
			var share := float(piece + corner.x) / PIECES
			tool.set_uv(Vector2(corner.y, 1.0 - (1.0 - share) * (1.0 - share))) # Closer together toward the tip.
			tool.add_vertex(Vector3.ZERO)
	return tool.commit()
