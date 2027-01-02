class_name CutAway
extends RefCounted
## Opens up whatever stands between the eye and a fight: a hole around everybody who is hidden, and under a roof the
## whole roof and the walls in front, like a doll's house. `shaders/cutaway.gdshaderinc` draws it. Change both together.

const MOST: int = 8 # Holes at a time: the fighters nearest to the middle of the view.

## Everything solid that is not a person or a creature. New shaders for walls belong here too.
const SHADERS: Array[String] = ["res://shaders/paint.gdshader", "res://shaders/fabric.gdshader", "res://shaders/window.gdshader",
	"res://shaders/window_clear.gdshader", "res://shaders/leaves.gdshader", "res://shaders/graphic_leaves.gdshader",
	"res://shaders/graphic_leaves_cut.gdshader",
	"res://shaders/graphic_bark.gdshader", "res://shaders/graphic_ground.gdshader", "res://shaders/grunge.gdshader", "res://shaders/grunge_edges.gdshader",
	"res://shaders/sand_ground.gdshader", "res://shaders/cliff.gdshader"]
const SWITCH: String = "\n#define CUTAWAY\n"

var _fighters: Array[Vector4] = []
var _roof := Vector4.ZERO
var _middle := Vector4.ZERO


## Makes the shaders able to open up, or fast again. Only those in use are touched, and only in memory, never on disk.
func prepare(ready: bool) -> void:
	for path in SHADERS:
		if not ResourceLoader.has_cached(path):
			continue
		var shader := load(path) as Shader
		if shader.code.contains(SWITCH) != ready:
			var line := shader.code.find(";") + 1 # After "shader_type spatial;".
			shader.code = shader.code.insert(line, SWITCH) if ready else shader.code.replace(SWITCH, "")
	if not ready:
		close()


## `roof` is Combat.roof. `ahead` is the way the camera looks.
func open_up(roof: Vector3, area: Vector3, ahead: Vector3, aim: Vector3, fighters: Array[Node3D]) -> void:
	var flat := Vector2(ahead.x, ahead.z).normalized()
	_middle = Vector4(area.x, area.z, flat.x, flat.y)
	_roof = Vector4(roof.x, roof.y, roof.z, maxf(area.y, 1.0)) if roof.z > 0.0 else Vector4.ZERO
	fighters.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(aim) < b.global_position.distance_squared_to(aim))
	_fighters.clear()
	for one in fighters.slice(0, MOST):
		var tall: float = (one as Creature).tall if one is Creature else 1.8
		var body: Vector3 = one.global_position + Vector3.UP * tall * 0.5
		_fighters.append(Vector4(body.x, body.y, body.z, maxf(Combat.width_of(one) * 0.75, tall * 0.5) + 0.35))
	_send()


func close() -> void:
	if _fighters.is_empty() and _roof == Vector4.ZERO:
		return
	_fighters.clear()
	_roof = Vector4.ZERO
	_send()


## Whether something at this place is not drawn, so a click goes through it.
func is_gone(place: Vector3, eye: Vector3) -> bool:
	if _roof.w > 0.0:
		var from_middle := Vector2(place.x - _middle.x, place.z - _middle.y)
		var back := smoothstep(0.3, 0.95, from_middle.dot(Vector2(_middle.z, _middle.w)) / _roof.w)
		if place.y > lerpf(_roof.x, _roof.y, back) and from_middle.length() < _roof.z:
			return true
	for fighter in _fighters:
		var toward := Vector3(fighter.x, fighter.y, fighter.z) - eye
		var along := (place - eye).dot(toward.normalized())
		if along <= toward.length() - fighter.w * 0.8 and place.y >= fighter.y and (place - eye - toward.normalized() * along).length() < fighter.w:
			return true
	return false


func _send() -> void:
	RenderingServer.global_shader_parameter_set(&"fight_roof", _roof)
	RenderingServer.global_shader_parameter_set(&"fight_middle", _middle)
	RenderingServer.global_shader_parameter_set(&"fight_count", _fighters.size())
	for index in MOST:
		RenderingServer.global_shader_parameter_set("fighter_%d" % index, _fighters[index] if index < _fighters.size() else Vector4.ZERO)
