class_name Gun
extends Node3D
## A gun a character can summon. Its middle is where the hand holds it, and the barrel points along -Z.
## The models come from art/characters/jericho/gun/export_game.py. [GunPose] puts it in the hand.

const GUN: Shader = preload("res://shaders/ink_gun.gdshader")
const ENERGY: Shader = preload("res://shaders/gun_energy.gdshader")
const GEM: Shader = preload("res://shaders/gun_gem.gdshader")
const DUST: Shader = preload("res://shaders/gun_dust.gdshader")
const GLASS: Shader = preload("res://shaders/gun_glass.gdshader")

@export var model: PackedScene
## 1 is the size it was modeled at.
@export_range(0.5, 1.5, 0.01) var size: float = 0.78
@export_group("Look")
## Brightens the metal so it reads clearly in the painted world.
@export_range(0.5, 4.0, 0.05) var brightness: float = 1.35
## Color strength. 1 is as made.
@export_range(0.0, 1.5, 0.05) var vividness: float = 0.95
## How strongly the metal mirrors the sky and catches the light.
@export_range(0.0, 1.5, 0.05) var metal_shine: float = 1.0
## Brightness of the energy in the barrel.
@export_range(0.0, 4.0, 0.05) var energy: float = 1.15
## Brightness of the crystals in the drum.
@export_range(0.0, 3.0, 0.05) var crystals: float = 0.75
@export_group("Summoning")
## Seconds the gun takes to gather from dust and come together.
@export_range(0.3, 6.0, 0.1) var summon_time: float = 3.4
## Seconds it takes to fall apart into dust again.
@export_range(0.1, 3.0, 0.1) var leave_time: float = 0.9
## Brightness of the warm light around it meanwhile.
@export_range(0.0, 4.0, 0.1) var summon_light: float = 0.3
## How long parts float before the gun pulls them in, as a share of the whole.
@export_range(0.05, 0.25, 0.01) var float_time: float = 0.17
## How far the gun jumps in the hand when a part snaps onto it, in millimetres.
@export_range(0.0, 8.0, 0.1) var knock: float = 2.0
@export_group("Hands")
## Where the right wrist is.
@export var wrist: Vector3 = Vector3(0.033, -0.003, 0.076)
## How far the right hand points down along the grip, in degrees.
@export_range(0.0, 45.0, 1.0) var hand_tilt: float = 25.0

const FORM: float = 0.11 ## How long a part takes to form, as in shaders/gun_build.gdshaderinc.

## How much of it is there: 0 is nothing, 1 is the whole gun. See shaders/gun_build.gdshaderinc.
var built: float = 0.0

var _leaving: bool = false
var _drawn: Array[GeometryInstance3D] = []
var _dust: MultiMeshInstance3D
var _lamp: OmniLight3D
var _body: Node3D
var _locks := PackedFloat32Array() # When each part snaps on.
var _ways := PackedVector3Array() # The way it comes from.
var _lists: Dictionary[StringName, Variant] = {}


func _ready() -> void:
	var body := model.instantiate() as Node3D
	body.scale = Vector3.ONE * size
	_body = body
	add_child(body)
	var drawn := body.find_children("*", "MeshInstance3D", true, false)
	_read_parts(drawn[0].get_meta(&"extras"), body)
	for part: MeshInstance3D in drawn:
		_drawn.append(part)
		for surface in part.mesh.get_surface_count():
			part.set_surface_override_material(surface, _look(part.mesh.surface_get_material(surface).resource_name))
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0.0, 0.28, -0.4) * size # Away from the hand, or it turns white.
	_lamp.light_color = Color(1.0, 0.66, 0.3)
	_lamp.omni_range = 2.2
	_lamp.omni_attenuation = 0.6
	add_child(_lamp)
	_show_built()


func _process(delta: float) -> void:
	if built >= 1.0 and not _leaving:
		set_process(false)
		return
	built = move_toward(built, 0.0 if _leaving else 1.0, delta / (leave_time if _leaving else summon_time))
	_show_built()
	if _leaving and built <= 0.0:
		queue_free()


## Falls apart into dust, then is gone.
func leave() -> void:
	_leaving = true
	set_process(true)


func _show_built() -> void:
	for thing in _drawn:
		thing.set_instance_shader_parameter(&"built", built)
	var push := Vector3.ZERO
	if not _leaving:
		for index in _locks.size():
			var since := (built - _locks[index]) * summon_time
			if since >= 0.0 and since < 0.12:
				push -= _ways[index] * (1.0 - since / 0.12) * cos(since * 60.0)
	_body.position = push.limit_length(2.0) * knock * 0.001
	_dust.visible = built < 1.0
	_lamp.visible = built > 0.0 and built < 1.0
	_lamp.light_energy = summon_light * smoothstep(0.0, 0.3, built) * (1.0 - smoothstep(0.85, 1.0, built))


## The model's lists of its parts, and the grains that become them. Lengths are in tenths of a millimetre, angles and times in thousandths.
func _read_parts(extras: Dictionary, body: Node3D) -> void:
	var numbers: Array = extras["parts"]
	var middles := PackedVector4Array()
	var drifts := PackedVector4Array()
	for index in range(0, numbers.size(), 8):
		middles.append(Vector4(numbers[index] * 0.0001, numbers[index + 1] * 0.0001, numbers[index + 2] * 0.0001, numbers[index + 3] * 0.001))
		drifts.append(Vector4(numbers[index + 4] * 0.0001, numbers[index + 5] * 0.0001, numbers[index + 6] * 0.0001, numbers[index + 7] * 0.001))
	for index in middles.size():
		var way := Vector3(drifts[index].x, drifts[index].y, drifts[index].z)
		_ways.append(way.normalized())
		# Not quite one after another, or it sounds and looks like a machine.
		_locks.append(middles[index].w + FORM + float_time * (0.85 + 0.3 * fposmod(index * 0.618, 1.0)))
	_lists = {&"parts": middles, &"drifts": drifts, &"locks": _locks}
	var spots: Array = extras["grains"]
	var count := spots.size() / 4
	var buffer := PackedFloat32Array()
	buffer.resize(count * 16)
	for index in count:
		var at := index * 16
		buffer[at] = 1.0
		buffer[at + 5] = 1.0
		buffer[at + 10] = 1.0
		for axis in 3:
			buffer[at + 12 + axis] = spots[index * 4 + axis] * 0.0001
		buffer[at + 15] = spots[index * 4 + 3]
	var grains := MultiMesh.new()
	grains.transform_format = MultiMesh.TRANSFORM_3D
	grains.use_custom_data = true
	grains.mesh = QuadMesh.new()
	grains.instance_count = count
	grains.buffer = buffer
	grains.custom_aabb = AABB(Vector3(-0.9, -1.0, -1.2), Vector3(1.8, 1.9, 1.8))
	_dust = MultiMeshInstance3D.new()
	_dust.multimesh = grains
	_dust.material_override = PaintKit.bare_material(DUST, _lists)
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.layers = WaterMirror.UNREFLECTED
	body.add_child(_dust)
	_drawn.append(_dust)


func _look(part: String) -> Material:
	var look := _paint(part)
	for list: StringName in _lists:
		look.set_shader_parameter(list, _lists[list])
	return look


func _paint(part: String) -> ShaderMaterial:
	match part:
		"GamePhase":
			return PaintKit.bare_material(ENERGY, {&"noise": PaintKit.NOISE, &"power": energy})
		"GameGem":
			return PaintKit.bare_material(GEM, {&"power": crystals})
		"GameGlow":
			return PaintKit.bare_material(GEM, {&"power": 1.0, &"clear": 0.0})
		"GameGlass":
			return PaintKit.bare_material(GLASS)
	return PaintKit.material(GUN, {
		&"picture_brightness": brightness, &"picture_lift": 0.9, &"hatch_amount": 0.0, &"metal_shine": metal_shine, &"cel": 1.0,
		&"vividness": 1.1 if part == "GameStrip" else vividness, &"shadow_hue": Color(0.86, 0.82, 0.86), &"shadow_light": 0.42, &"shadow_richness": 0.35, &"rim_amount": 0.7,
		&"hangs": 1.0 if part == "GameStrip" else 0.0})
