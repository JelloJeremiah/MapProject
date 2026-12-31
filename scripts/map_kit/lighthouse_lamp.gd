class_name LighthouseLamp
extends Node3D
## The light of a lighthouse: two beams that turn slowly over the water after dark, and a glow that grows as it does.
## Stand it where the lamp is.

const BEAM: Shader = preload("res://shaders/lamp_beam.gdshader")

## Seconds for one full turn.
@export_range(4.0, 60.0, 1.0) var turn_time: float = 22.0
## How strongly its beams show in the night air.
@export_range(0.0, 2.0, 0.05) var beam_strength: float = 0.5

var _look: ShaderMaterial
var _spots: Array[SpotLight3D] = []
var _night: float = 0.0


func _ready() -> void:
	add_to_group(&"vistas") # So that `set_night` is called.
	_look = PaintKit.bare_material(BEAM, {})
	var strip := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var places := PackedVector2Array()
	for step in 16: # The shader spreads them out.
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			points.append(Vector3.ZERO)
			places.append(Vector2(corner.x, (step + corner.y) / 16.0))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	strip.custom_aabb = AABB(Vector3(-160.0, -30.0, -160.0), Vector3(320.0, 60.0, 320.0))
	for side in 2:
		var arm := Node3D.new()
		arm.rotation.y = side * PI
		add_child(arm)
		var beam := PaintKit.add_mesh(arm, strip, _look)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.layers = WaterMirror.UNREFLECTED
		var spot := SpotLight3D.new()
		spot.rotation.x = -0.09
		spot.position.z = -1.6
		spot.spot_range = 130.0
		spot.spot_angle = 9.0
		spot.spot_attenuation = 0.5
		spot.light_color = Color(1.0, 0.88, 0.62)
		spot.light_specular = 0.2
		arm.add_child(spot)
		_spots.append(spot)
	set_night(0.0)


func set_night(stars: float) -> void:
	_night = clampf(stars, 0.0, 1.0)
	visible = _night > 0.02
	set_process(visible)
	_look.set_shader_parameter(&"strength", beam_strength * _night)
	for spot in _spots:
		spot.light_energy = 5.0 * _night


func _process(delta: float) -> void:
	rotation.y = fposmod(rotation.y + delta * TAU / turn_time, TAU)
