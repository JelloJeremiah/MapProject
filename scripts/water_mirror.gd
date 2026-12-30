class_name WaterMirror
extends SubViewport
## Reflections on a flat stretch of water: a second camera, mirrored in the surface,
## draws the world above the water into a picture that the water shader lays over itself.
## It draws at a lower resolution, skips small things, and rests when no water is in view.
## Resting must never be seen: it wakes before any water comes into the picture, and fades out with distance.

## Things on this layer are seen by players but not in reflections.
const UNREFLECTED: int = 2
## Things on this layer are only seen in reflections.
const ONLY_REFLECTED: int = 4
## Settings that follow the current mood.
const SHARED: Array[StringName] = [
	&"ambient_light_color", &"ambient_light_energy", &"fog_light_color", &"fog_density",
	&"fog_height", &"fog_height_density",
]

var plane: Plane
## How far off water still mirrors the world, in metres. A lake is seen from much farther than a stream.
var sight: float = 110.0

var _look: ShaderMaterial
var _spots: PackedVector3Array # Together these cover all the water. If none is in view, there is nothing to draw.
var _reaches: PackedFloat32Array # How far the water around each spot belongs to it.
var _camera := Camera3D.new()
var _air: Environment
var _sharpness: float = 0.5
var _strength: float = 1.0


func build(surface: Plane, look: ShaderMaterial, spots: PackedVector3Array, reaches: PackedFloat32Array) -> void:
	plane = surface
	_look = look
	_spots = spots
	_reaches = reaches
	use_hdr_2d = true # Keeps bright things bright, as the water needs them.
	msaa_3d = Viewport.MSAA_DISABLED
	mesh_lod_threshold = 4.0
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	process_priority = 100 # After the player's camera has moved.
	_camera.cull_mask = 0xFFFFF & ~UNREFLECTED
	add_child(_camera)
	_camera.current = true
	add_to_group(&"mirrors")
	_look.set_shader_parameter(&"reflection", get_texture())
	_look.set_shader_parameter(&"reflection_amount", 0.0)


## `sharpness` is a share of the main picture's height. 0 turns reflections off.
func set_mirror(sharpness: float, strength: float) -> void:
	_sharpness = sharpness
	_strength = strength


func _process(_delta: float) -> void:
	var eye := get_parent().get_viewport().get_camera_3d()
	if eye == null:
		return
	eye.cull_mask &= ~ONLY_REFLECTED
	var near := _nearness(eye.global_position) if _sharpness > 0.0 and _strength > 0.0 and plane.is_point_over(eye.global_position) else 0.0
	var active := near > 0.0 and _in_view(eye)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	_look.set_shader_parameter(&"reflection_amount", _strength * near if active else 0.0)
	if not active:
		return
	var screen := eye.get_viewport().get_visible_rect().size
	var window := eye.get_window().size
	var tall := maxi(roundi(window.y * eye.get_viewport().scaling_3d_scale * _sharpness), 64)
	var wanted := Vector2i(maxi(roundi(tall * screen.x / screen.y), 64), tall)
	if size != wanted:
		size = wanted
	_match_air()
	_camera.fov = eye.fov
	_camera.near = eye.near
	_camera.far = eye.far
	_camera.global_transform = mirrored(eye.global_transform)


## The same view from below the surface. It comes out flipped left to right, and the shader flips it back.
func mirrored(view: Transform3D) -> Transform3D:
	var up := plane.normal
	var turn := view.basis.orthonormalized()
	var origin := view.origin - up * 2.0 * plane.distance_to(view.origin)
	return Transform3D(Basis(-_flip(turn.x, up), _flip(turn.y, up), _flip(turn.z, up)), origin)


func _flip(direction: Vector3, up: Vector3) -> Vector3:
	return direction - up * 2.0 * direction.dot(up)


## 1 near the water, falling to 0 where it is too far off to mirror anything.
func _nearness(from: Vector3) -> float:
	var nearest := INF
	for index in _spots.size():
		nearest = minf(nearest, from.distance_to(_spots[index]) - _reaches[index])
	return 1.0 - smoothstep(sight * 0.65, sight, nearest)


## Whether any water could be in the picture, or is about to be.
func _in_view(eye: Camera3D) -> bool:
	var sides := eye.get_frustum()
	for index in _spots.size():
		var spot := _spots[index]
		var spare := _reaches[index] + 1.0 + eye.global_position.distance_to(spot) * 0.08
		var seen := true
		for side in sides: # They face outward.
			if side.distance_to(spot) > spare:
				seen = false
				break
		if seen:
			return true
	return false


## The mirrored view has the same sky and haze, without the costly extras. The main view adds the final color.
func _match_air() -> void:
	var shared := _camera.get_world_3d().environment
	if shared == null:
		return
	if _air == null:
		_air = shared.duplicate()
		_air.volumetric_fog_enabled = false
		_air.ssao_enabled = false
		_air.glow_enabled = false
		_air.adjustment_enabled = false
		_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_air.tonemap_exposure = 1.0
		_air.sky = shared.sky
		_camera.environment = _air
	for key in SHARED:
		_air.set(key, shared.get(key))
