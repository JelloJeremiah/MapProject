class_name BlowingDust
extends Node3D
## Veils of dust that streak low over the ground around the viewer, and a few dust devils that wander over the map.
## `blowing_dust` on a map turns it on.

var _map: GameMap
var _veil: GPUParticles3D
var _devils: Array[GPUParticles3D] = []
var _time: float = 0.0


func build(map: GameMap, amount: float) -> void:
	_map = map
	var spot := GradientTexture2D.new()
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	spot.width = 64
	spot.height = 64
	spot.gradient = Gradient.new()
	spot.gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.35), Color(1.0, 1.0, 1.0, 0.0)])
	spot.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	# Veils of sand that streak low over the ground.
	var veil := _emitter(int(90 * amount), 5.0, Vector3(34.0, 1.2, 34.0), Color(0.87, 0.66, 0.46, 0.085), 5.0)
	_soften(veil, spot, Vector3(5.0, 0.1, 1.6), 5.5)
	_veil = veil
	for devil in 3:
		var swirl := _emitter(int(70 * amount), 3.6, Vector3(0.6, 0.2, 0.6), Color(0.84, 0.62, 0.42, 0.16), 3.2)
		_soften(swirl, spot, Vector3(0.0, 1.0, 0.0), 4.2)
		var how := swirl.process_material as ParticleProcessMaterial
		how.orbit_velocity_min = 0.35
		how.orbit_velocity_max = 0.6
		how.radial_velocity_min = 0.35
		how.radial_velocity_max = 0.9
		swirl.visibility_aabb = AABB(Vector3(-9.0, -2.0, -9.0), Vector3(18.0, 24.0, 18.0))
		_devils.append(swirl)


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_veil.global_position = camera.global_position + Vector3.DOWN
	for index in _devils.size():
		var turn := _time * 0.018 + index * 2.4
		_devils[index].position = _map.terrain.ground(Vector2(cos(turn) * (150.0 + index * 45.0), sin(turn * 1.3 + index) * (170.0 + index * 20.0)))


## Soft, slowly fading puffs instead of specks.
func _soften(puffs: GPUParticles3D, picture: Texture2D, way: Vector3, speed: float) -> void:
	var how := puffs.process_material as ParticleProcessMaterial
	how.direction = way.normalized()
	how.spread = 8.0
	how.gravity = Vector3.ZERO
	how.initial_velocity_min = speed * 0.6
	how.initial_velocity_max = speed * 1.2
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	how.color_ramp = fade
	var look := (puffs.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = picture
	look.vertex_color_use_as_albedo = true
	look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 1.5
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 1.0
	look.distance_fade_max_distance = 6.0
	puffs.visibility_aabb = AABB(Vector3(-50.0, -10.0, -50.0), Vector3(100.0, 24.0, 100.0))


func _emitter(count: int, life: float, spread: Vector3, color: Color, size: float) -> GPUParticles3D:
	var made := GPUParticles3D.new()
	made.amount = maxi(count, 1)
	made.lifetime = life
	made.randomness = 0.5
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = spread
	how.scale_min = 0.5
	how.scale_max = 1.3
	made.process_material = how
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE * size
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.albedo_color = color
	speck.material = look
	made.draw_pass_1 = speck
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.layers = WaterMirror.UNREFLECTED
	add_child(made)
	return made
