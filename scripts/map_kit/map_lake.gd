class_name MapLake
extends Node3D
## Draws the lake a map describes in its LakeShape, out to the horizon, with everything around it mirrored in the water.

const STEP: float = 4.0
const FAR: float = 5000.0
## Rows of buoys and the like can lie this far from the middle and still be mirrored.
const SIGHT: float = 4000.0

## Width of the patches that say whether any of the lake is in view, in metres.
const PATCH: float = 24.0

## The fine sheet that follows the camera: its width, points across, and the steps it moves in, so its points never slide over the waves.
const FINE: float = 96.0
const FINE_POINTS: int = 128
const FINE_STEP: float = 3.0

var _fine: MeshInstance3D
var _land: MapLand
var _look: ShaderMaterial
var _depth_picture: Image


func build(map: GameMap) -> void:
	_land = map.terrain
	_look = PaintKit.material(PaintKit.LAKE, {&"rim_amount": 0.0, &"glint": 1.1, &"murk": map.river_murk, &"choppiness": map.river_ripples,
		&"deep_color": map.colors.water_color})
	_look.render_priority = -100 # After the paint pass (-128), before mist, rain and splashes.
	var water := PaintKit.add_mesh(self, _surface(), _look)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.layers = WaterMirror.UNREFLECTED
	Swell.strength = 0.0
	if map.waves > 0.0:
		_add_waves(map.waves)
	var ripples := WaterRipples.new()
	ripples.name = "Ripples"
	add_child(ripples)
	ripples.watch(_look, surface_at)
	var spots := PackedVector3Array()
	var reaches := PackedFloat32Array()
	var half := Vector2(_land.size_x, _land.size_z) * 0.5
	for row in ceili(half.y * 2.0 / PATCH): # Patches without gaps between them, wherever there is any water.
		for column in ceili(half.x * 2.0 / PATCH):
			var spot := (Vector2(column, row) + Vector2.ONE * 0.5) * PATCH - half
			if _land.lake.from_shore(spot.x, spot.y) < PATCH * 0.8:
				spots.append(Vector3(spot.x, _land.lake.level, spot.y))
				reaches.append(PATCH * 0.75)
	for ring: float in ([] if _land.lake.is_pond else [320.0, 600.0, 1100.0, 1900.0, 3400.0]): # The great sheets beyond the map.
		for spoke in 24:
			var spot := Vector2.from_angle(spoke * TAU / 24.0) * ring
			if _land.height_at(spot.x, spot.y) < _land.lake.level:
				spots.append(Vector3(spot.x, _land.lake.level, spot.y))
				reaches.append(ring * 0.3)
	var mirror := WaterMirror.new()
	mirror.name = "Mirror"
	mirror.sight = 150.0 if _land.lake.is_pond else SIGHT
	add_child(mirror)
	mirror.build(_land.lake.plane(), _look, spots, reaches)


func _add_waves(strength: float) -> void:
	Swell.strength = strength
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * FINE
	plane.subdivide_width = FINE_POINTS - 1
	plane.subdivide_depth = FINE_POINTS - 1
	plane.custom_aabb = AABB(Vector3(-FINE * 0.5, -0.5, -FINE * 0.5), Vector3(FINE, 1.0, FINE))
	_fine = PaintKit.add_mesh(self, plane, _look, Transform3D(Basis(), Vector3.UP * _land.lake.level))
	_fine.name = "FineWater"
	_fine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fine.layers = WaterMirror.UNREFLECTED
	_fine.set_instance_shader_parameter(&"is_fine", 1.0)
	_look.set_shader_parameter(&"waves", strength)
	_look.set_shader_parameter(&"land_size", Vector2(_land.size_x, _land.size_z))
	_look.set_shader_parameter(&"depth_beyond", -9.0 if _land.lake.is_pond else 5.0)
	_look.set_shader_parameter(&"depths", ImageTexture.create_from_image(_depth_picture))
	_look.set_shader_parameter(&"fine_area", Vector4(0.0, 0.0, FINE * 0.5, 0.0))


func _process(delta: float) -> void:
	Swell.now += delta
	if _fine == null:
		return
	_look.set_shader_parameter(&"swell_now", Swell.now)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position - camera.global_basis.z * FINE * 0.3 # Mostly ahead of the eye.
	var spot := Vector2(eye.x, eye.z).snapped(Vector2.ONE * FINE_STEP)
	if spot != Vector2(_fine.position.x, _fine.position.z):
		_fine.position = Vector3(spot.x, _fine.position.y, spot.y)
		_look.set_shader_parameter(&"fine_area", Vector4(spot.x, spot.y, FINE * 0.5, 0.0))


## How far the waves lift something that floats here.
static func swell_under(land: MapLand, at: Vector3) -> float:
	return Swell.height_at(at.x, at.z, land.lake.level - land.height_at(at.x, at.z)) if Swell.strength > 0.0 else 0.0


## Height of the water here, or WaterRipples.DRY on land.
func surface_at(x: float, z: float) -> float:
	return _land.lake.level if _land.lake.from_shore(x, z) < 1.0 else WaterRipples.DRY


## Squares wherever there is water on the map, and four great sheets beyond it. The colors are those of river.gdshader:
## red is depth, blue says that the water stands still. UV2.x keeps it far from any waterfall.
func _surface() -> ArrayMesh:
	var level := _land.lake.level
	var half := Vector2(_land.size_x, _land.size_z) * 0.5
	var columns := ceili(half.x * 2.0 / STEP)
	var rows := ceili(half.y * 2.0 / STEP)
	var step := Vector2(half.x * 2.0 / columns, half.y * 2.0 / rows)
	var depths := PackedFloat32Array()
	depths.resize((columns + 1) * (rows + 1))
	for index in depths.size():
		var spot := Vector2(index % (columns + 1), index / (columns + 1)) * step - half
		var is_beyond := _land.lake.is_pond and _land.lake.from_shore(spot.x, spot.y) > STEP * 1.5
		depths[index] = -9.0 if is_beyond else level - _land.height_at(spot.x, spot.y)
	_depth_picture = Image.create_from_data(columns + 1, rows + 1, false, Image.FORMAT_RF, depths.to_byte_array())
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_uv2(Vector2(50.0, 0.0))
	for row in rows:
		for column in columns:
			var at := row * (columns + 1) + column
			var corners: Array[int] = [at, at + 1, at + columns + 1, at + 1, at + columns + 2, at + columns + 1]
			if corners.all(func(corner: int) -> bool: return depths[corner] < -0.6):
				continue
			for corner in corners:
				_point(tool, Vector2(corner % (columns + 1), corner / (columns + 1)) * step - half, depths[corner], level)
	for side in (0 if _land.lake.is_pond else 4):
		var turn := side * PI * 0.5
		var near: Array[Vector2] = []
		var far: Array[Vector2] = []
		for end: float in [-1.0, 1.0]:
			var corner := Vector2(1.0, end).rotated(turn).round()
			near.append(corner * half)
			far.append(corner * FAR)
		for point: Vector2 in [near[0], far[0], far[1], near[0], far[1], near[1]]:
			_point(tool, point, 5.0, level)
	return tool.commit()


func _point(tool: SurfaceTool, at: Vector2, deep: float, level: float) -> void:
	tool.set_color(Color(clampf(deep, 0.0, 1.0), 0.0, 1.0, 0.0))
	tool.set_uv(at)
	tool.add_vertex(Vector3(at.x, level, at.y))
