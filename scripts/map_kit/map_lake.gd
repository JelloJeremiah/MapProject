class_name MapLake
extends Node3D
## Draws the lake a map describes in its LakeShape, out to the horizon, with everything around it mirrored in the water.

const STEP: float = 4.0
const FAR: float = 5000.0
## Rows of buoys and the like can lie this far from the middle and still be mirrored.
const SIGHT: float = 4000.0

## Width of the patches that say whether any of the lake is in view, in metres.
const PATCH: float = 24.0

var _land: MapLand
var _look: ShaderMaterial


func build(map: GameMap) -> void:
	_land = map.terrain
	_look = PaintKit.material(PaintKit.LAKE, {&"rim_amount": 0.0, &"glint": 1.1, &"murk": map.river_murk, &"choppiness": map.river_ripples,
		&"deep_color": map.colors.water_color})
	_look.render_priority = -100 # After the paint pass (-128), before mist, rain and splashes.
	var water := PaintKit.add_mesh(self, _surface(), _look)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.layers = WaterMirror.UNREFLECTED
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
