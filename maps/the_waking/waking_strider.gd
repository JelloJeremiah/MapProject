class_name WakingStrider
extends Node3D
## Something far too tall that wades around the island on six legs, slowly, for as long as you watch.

const LEGS: int = 6
const HIP_HEIGHT: float = 92.0
const BONE: float = 82.0
const STANCE: float = 46.0
const SEABED: float = -34.0

## Metres a second.
@export var speed: float = 5.0
## The middle of its walk, and how far from it.
@export var middle: Vector2 = Vector2(0.0, 125.0)
@export var reach: float = 325.0

var _angle: float = -2.35
var _feet: Array[Vector3] = []
var _from: Array[Vector3] = []
var _goal: Array[Vector3] = []
var _stepping: PackedFloat32Array = [] # 0 to 1 while a leg is in the air, or -1.
var _upper: Array[MeshInstance3D] = []
var _lower: Array[MeshInstance3D] = []
var _body: Node3D
var _clock: float = 0.0


func build(skin: Material, hanging: Material, noise: FastNoiseLite) -> void:
	var shapes := WakingShapes.new()
	_body = Node3D.new()
	add_child(_body)
	shapes.lump(Vector3.ZERO, Vector3(17.0, 10.0, 24.0), 9.0, noise, 28)
	shapes.lump(Vector3(0.0, 7.0, 17.0), Vector3(9.0, 8.0, 11.0), 5.0, noise, 18)
	PaintKit.add_mesh(_body, shapes.take_mesh(), skin)
	# Long threads trail in the water below it.
	for index in 11:
		var out := Vector2.from_angle(index * 2.4) * (3.0 + index)
		shapes.tube(WakingShapes.smooth(PackedVector4Array([
			Vector4(out.x, -4.0, out.y, 1.5), Vector4(out.x * 1.2, -35.0, out.y * 1.2, 0.8),
			Vector4(out.x * 1.1, -60.0 - index * 4.0, out.y * 1.3, 0.25)]), 7), 6)
	PaintKit.add_mesh(_body, shapes.take_mesh(), hanging)
	# One mesh for each half of a leg, a metre long, stretched to fit.
	shapes.tube(PackedVector4Array([Vector4(0, 0, 0, 6.0), Vector4(0, 0.3, 0, 3.6), Vector4(0, 0.7, 0, 2.4), Vector4(0, 0.95, 0, 4.0), Vector4(0, 1, 0, 3.4)]), 9)
	var thigh := shapes.take_mesh()
	shapes.tube(PackedVector4Array([Vector4(0, 0, 0, 3.6), Vector4(0, 0.12, 0, 3.0), Vector4(0, 0.6, 0, 1.5), Vector4(0, 1, 0, 0.8)]), 9)
	var shin := shapes.take_mesh()
	for leg in LEGS:
		_upper.append(PaintKit.add_mesh(self, thigh, skin))
		_lower.append(PaintKit.add_mesh(self, shin, skin))
	_place_body()
	for leg in LEGS:
		_feet.append(_home(leg, 0.0))
		_from.append(_feet[leg])
		_goal.append(_feet[leg])
		_stepping.append(-1.0)
	_place_legs()
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	if _body == null:
		return
	_clock += delta
	_angle += speed / reach * delta
	_place_body()
	for leg in LEGS:
		if _stepping[leg] >= 0.0:
			_stepping[leg] += delta / 4.2
			var t := smoothstep(0.0, 1.0, _stepping[leg])
			_feet[leg] = _from[leg].lerp(_goal[leg], t) + Vector3.UP * sin(t * PI) * 30.0
			if _stepping[leg] >= 1.0:
				_feet[leg] = _goal[leg]
				_stepping[leg] = -1.0
		elif _feet[leg].distance_to(_home(leg, 0.0)) > 21.0 and _stepping[(leg + 1) % LEGS] < 0.0 and _stepping[(leg + LEGS - 1) % LEGS] < 0.0:
			_from[leg] = _feet[leg]
			_goal[leg] = _home(leg, 30.0)
			_stepping[leg] = 0.0
	_place_legs()


func _place_body() -> void:
	var spot := middle + Vector2.from_angle(_angle) * reach
	_body.position = Vector3(spot.x, HIP_HEIGHT + sin(_clock * 0.55) * 2.5, spot.y)
	_body.rotation = Vector3(sin(_clock * 0.4) * 0.05, -_angle, sin(_clock * 0.31) * 0.05)


## Where a leg wants its foot, `ahead` metres farther on.
func _home(leg: int, ahead: float) -> Vector3:
	var out := (Vector2.from_angle(_angle + (leg + 0.5) * TAU / LEGS)) * STANCE
	var way := Vector2.from_angle(_angle + PI * 0.5) * ahead
	return Vector3(_body.position.x + out.x + way.x, SEABED, _body.position.z + out.y + way.y)


func _place_legs() -> void:
	for leg in LEGS:
		var foot := _feet[leg]
		var out := Vector3(foot.x - _body.position.x, 0.0, foot.z - _body.position.z).normalized()
		var hip := _body.position + out * 13.0
		var span := foot - hip
		var half := minf(span.length() * 0.5, BONE)
		# The knee rises above the hip, as a spider's does.
		var bent := (out + Vector3.UP * 0.8)
		bent = (bent - span.normalized() * bent.dot(span.normalized())).normalized()
		var knee := hip + span * 0.5 + bent * sqrt(maxf(BONE * BONE - half * half, 0.0))
		_stretch(_upper[leg], hip, knee)
		_stretch(_lower[leg], knee, foot)


func _stretch(bone: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var up := to - from
	var side := up.cross(Vector3.RIGHT if absf(up.normalized().x) < 0.9 else Vector3.BACK).normalized()
	bone.transform = Transform3D(Basis(side, up, side.cross(up.normalized())), from)
