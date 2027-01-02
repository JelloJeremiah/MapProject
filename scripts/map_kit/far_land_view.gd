class_name FarLandView
extends Node3D
## Draws a grown landscape (FarLand) around a map: the land itself, and forests standing exactly where its rules let them grow.
## Near trees stand one by one. Farther off, a patch of forest is one thing with many treetops, so whole mountainsides
## can be wooded without a gap.

const LAND: Shader = preload("res://shaders/far_land.gdshader")
const FOREST: Shader = preload("res://shaders/far_forest.gdshader")
const SHADE: Shader = preload("res://shaders/mountain_shade.gdshader")
const SLICES: int = 16
const SPOKES: int = 80 # In each slice.
const RINGS: int = 230
## Each kind of forest: from and to how many metres, metres between patches, trees in each, sides of each tree, how much larger they are.
const FORESTS: Array[Array] = [
	[90.0, 290.0, 8.5, 1, 9, 1.0],
	[290.0, 640.0, 8.5, 1, 6, 1.0],
	[640.0, 1500.0, 21.0, 8, 5, 1.12],
	[1500.0, 3900.0, 38.0, 15, 4, 1.45],
]

## How far hedgerows reach, and the size of the fields between them.
const HEDGES_TO: float = 1500.0
const FIELD := Vector2(74.0, 104.0)

var _map: GameMap
var _land: MapLand
var _far: FarLand
var _shade: SubViewport
var _shaded_for := Vector3.ZERO
var _looks: Array[ShaderMaterial] = []
var _random := RandomNumberGenerator.new()


## `towns` are places the forest leaves open.
func build(map: GameMap, towns: Array[Vector2]) -> void:
	_map = map
	_land = map.terrain
	_far = _land.far_land
	_random.seed = map.map_seed + 47
	add_to_group(&"vistas")
	add_to_group(&"far_land") # Atmosphere then gives everything else the same air.
	_prepare_shade()
	_draw_land(towns)
	if map.far_forests > 0.0:
		for kind in FORESTS:
			_grow(kind, towns)


## A picture of where the mountains' shadows lie, drawn again only when the sun has moved.
func _prepare_shade() -> void:
	_shade = SubViewport.new()
	_shade.size = Vector2i.ONE * _far.size
	_shade.disable_3d = true
	_shade.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := ColorRect.new()
	sheet.size = _shade.size
	var look := ShaderMaterial.new()
	look.shader = SHADE
	look.set_shader_parameter(&"heights", _far.heights_picture)
	look.set_shader_parameter(&"reach", _far.reach)
	look.set_shader_parameter(&"turn", _far.turn)
	sheet.material = look
	_shade.add_child(sheet)
	add_child(_shade)


## Atmosphere says where the sun stands.
func set_sun(way: Vector3) -> void:
	if not way.is_equal_approx(_shaded_for):
		_shaded_for = way
		_shade.render_target_update_mode = SubViewport.UPDATE_ONCE


## The air between here and there: its color, and how thick it is.
func set_air(color: Color, thick: float) -> void:
	for look in _looks:
		look.set_shader_parameter(&"air_color", color)
		look.set_shader_parameter(&"air", thick)


func set_night(_night: float) -> void:
	pass


func _look(shader: Shader, more: Dictionary[StringName, Variant]) -> ShaderMaterial:
	var settings := _about()
	settings.merge(more)
	var look := PaintKit.bare_material(shader, settings)
	_looks.append(look)
	return look


## Lets the shadows of the mountains fall on a material that includes far_air.gdshaderinc.
func shade(look: ShaderMaterial) -> void:
	look.set_shader_parameter(&"on_far_land", true)
	var about := _about()
	for key in about:
		look.set_shader_parameter(key, about[key])


func _about() -> Dictionary[StringName, Variant]:
	return {&"noise": PaintKit.NOISE, &"heights": _far.heights_picture, &"mountain_shade": _shade.get_texture(), &"ground": _far.ground_picture,
		&"growth": _far.growth_picture, &"reach": _far.reach, &"turn": _far.turn, &"base": _land.far_base(), &"snowline": _far.snowline,
		&"snow_color": _map.colors.snow_color, &"pine_color": _map.colors.pine_color}


func _draw_land(towns: Array[Vector2]) -> void:
	var points := PackedVector3Array()
	var corners := PackedInt32Array()
	# Rings lie closer together near the map. The shader lifts every point to its height.
	for ring in RINGS + 1:
		var away := FarLand.DRAWN_FROM * pow(_far.reach * 0.985 / FarLand.DRAWN_FROM, ring / float(RINGS))
		for spoke in SPOKES + 1:
			var angle := spoke * TAU / (SLICES * SPOKES)
			points.append(Vector3(cos(angle) * away, 0.0, sin(angle) * away))
	for ring in RINGS:
		for spoke in SPOKES:
			var a := ring * (SPOKES + 1) + spoke
			var c := a + SPOKES + 1
			corners.append_array([a, c, a + 1, a + 1, c, c + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(0.0, _land.far_base() - 60.0, 0.0), Vector3(_far.reach, 2200.0, _far.reach * 0.5))
	var fields := PackedVector2Array(towns)
	fields.resize(4)
	for index in range(towns.size(), 4):
		fields[index] = Vector2(1e6, 1e6)
	var colors := _map.colors
	var look := _look(LAND, {&"rock_color": colors.far_mountain_color.lerp(colors.cliff_color, 0.6), &"grass_color": colors.grass_color,
		&"high_color": colors.grass_color.lerp(colors.dry_grass_color, 0.55), &"water_color": colors.dry_grass_color.lightened(0.12) if _far.dry else Color("4d7fa0"), &"towns": fields, &"crag_form": RockForm.FORM, &"crag_lean": RockForm.LEAN, &"crag_kind": _map.rock_kind, &"crag_dip": _map.rock_dip,
		&"soil_color": colors.earth_color.lerp(colors.dry_grass_color, 0.5)})
	for patch in colors.patches():
		look.set_shader_parameter(patch, colors.patches()[patch])
	if _map.calm_meadow:
		look.set_shader_parameter(&"painted_fields", _map.painted_fields)
		look.set_shader_parameter(&"field_picture", PaintKit.FIELD)
	var mirrored: ShaderMaterial = null
	if _land.lake != null and not _land.lake.is_pond:
		mirrored = look.duplicate()
		mirrored.set_shader_parameter(&"mirrored", true)
		_looks.append(mirrored)
	for slice in SLICES:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.rotation.y = -slice * TAU / SLICES
		part.material_override = look
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.layers = WaterMirror.UNREFLECTED
		add_child(part)
		if mirrored != null: # A lake mirrors the mountains. What lies under water must not hide them from below.
			var copy := part.duplicate() as MeshInstance3D
			copy.material_override = mirrored
			copy.layers = WaterMirror.ONLY_REFLECTED
			add_child(copy)


# --- Forests ---

func _grow(kind: Array, towns: Array[Vector2]) -> void:
	var from: float = kind[0]
	var to: float = kind[1]
	var step: float = kind[2]
	var near := int(kind[3]) == 1
	var base := _land.far_base()
	var has_city := _map.building_style != null and _map.building_style.town != ""
	var clear := MapVistas.CITY_CLEAR if has_city else 130.0
	var patches: Dictionary[Vector2i, Array] = {} # Shape and slice of the horizon.
	var side := ceili(to / step)
	for row in range(-side, side + 1):
		for column in range(-side, side + 1):
			# Every spot of the grid is tried, moved about a little. Nothing is left to luck, so forests have no holes.
			var x := (column + _random.randf_range(-0.42, 0.42)) * step
			var z := (row + _random.randf_range(-0.42, 0.42)) * step
			var luck := _random.randf()
			var away := sqrt(x * x + z * z)
			if away < from or away >= to:
				continue
			var cover := _far.forest(x, z)
			var hedge := _map.open_country > 0.0 and away < HEDGES_TO and _in_hedge(x, z, step * 0.5, luck)
			if (cover * _map.far_forests < 0.3 + luck * 0.4 and not hedge) or (not near and not _far.is_seen(x, z)):
				continue
			var spot := Vector2(x, z)
			if towns.any(func(town: Vector2) -> bool: return (town == towns[0] or not has_city) and town.distance_squared_to(spot) < clear * clear):
				continue
			var height := _land.height_at(x, z) if away < _land.blend_to else base + _far.height(x, z)
			if height < base + 1.5:
				continue
			# Only the detailed ground of the map itself is kept free. Beyond it, forest may stand right below the edge.
			var on_map := absf(x) < _land.size_x * 0.5 + 6.0 and absf(z) < _land.size_z * 0.5 + 6.0
			if away < _land.blend_to and ((on_map and _land.edge_distance(x, z) < 1.2) or absf(_land.from_drop(x, z)) < 14.0
					or absf(_land.height_at(x + 2.0, z) - height) > 2.4):
				continue
			# Trees grow lower and thinner at the edge of a forest and toward the treeline.
			var deep := smoothstep(0.25, 0.85, _far.depth(x, z))
			var high := smoothstep(_far.treeline * 0.7, _far.treeline * 1.15, height - base)
			var size := lerpf(0.62, 1.12, deep) * lerpf(1.0, 0.6, high) * lerpf(0.88, 1.14, luck)
			# Broad leaves like low, open and damp land. Conifers take the rest.
			var broad := _land.detail_noise(x * 0.12 + 900.0, z * 0.12) + (0.55 - deep) * 0.5 - (height - base) / 260.0 > 0.02
			var shape := (3 if broad else 0) + absi(hash(Vector2i(column, row))) % 3
			var slice := int(fposmod(atan2(z, x), TAU) / TAU * 12.0)
			var place := Transform3D(Basis(Vector3.UP, luck * 40.0).scaled(Vector3(size, size * lerpf(0.9, 1.2, luck), size)), Vector3(x, height - 0.5, z))
			patches.get_or_add(Vector2i(shape, slice), []).append([place, Color(luck, high, deep, float(broad))])
	var shapes: Array[ArrayMesh] = []
	for shape in 6:
		shapes.append(_patch_mesh(kind, shape >= 3))
	var colors := _map.colors
	var look := _look(FOREST, {&"leaf_color": colors.leaf_colors[0], &"autumn_color": colors.leaf_colors[1 % colors.leaf_colors.size()], &"is_patch": not near})
	for patch in patches:
		var places := patches[patch]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = shapes[patch.x]
		multimesh.instance_count = places.size()
		for index in places.size():
			multimesh.set_instance_transform(index, places[index][0])
			multimesh.set_instance_custom_data(index, places[index][1])
		var trees := MultiMeshInstance3D.new()
		trees.multimesh = multimesh
		trees.material_override = look
		trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _land.lake == null:
			trees.layers = WaterMirror.UNREFLECTED
		add_child(trees)


## Whether a tree of the open country stands here: in a row along the edge of a field, in a copse, or alone.
func _in_hedge(x: float, z: float, half: float, luck: float) -> bool:
	var bend := Vector2(_land.detail_noise(x * 0.11, z * 0.11 + 500.0), _land.detail_noise(x * 0.11 + 500.0, z * 0.11)) * 60.0
	var at := (Vector2(x, z).rotated(0.4) + bend) / FIELD
	var cell := at.floor()
	var within := (at - cell) * FIELD
	# Every edge is there or not as a whole, and has gaps.
	if within.x < half * 1.4 and fposmod(hash(Vector3(cell.x, cell.y, 1.0)) * 0.001, 1.0) < 0.62 * _map.open_country:
		return luck < 0.86
	if within.y < half * 1.4 and fposmod(hash(Vector3(cell.x, cell.y, 2.0)) * 0.001, 1.0) < 0.62 * _map.open_country:
		return luck < 0.86
	if _land.detail_noise(x * 0.35 + 90.0, z * 0.35) > 0.62 - _map.open_country * 0.2:
		return true
	return luck < 0.012 * _map.open_country


## A patch of forest: many treetops of different heights, close together. One tree near the map.
func _patch_mesh(kind: Array, broad: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = kind[3]
	var sides: int = kind[4]
	var wide := float(kind[2]) * 0.62
	for tree in count:
		# Spread like seeds of a sunflower: even, but never in rows.
		var out := Vector2.from_angle(tree * 2.39996 + _random.randf_range(-0.4, 0.4)) * sqrt((tree + 0.3) / count) * wide if count > 1 else Vector2.ZERO
		var foot := Vector3(out.x, 0.0, out.y)
		var size := float(kind[5]) * _random.randf_range(0.72, 1.2)
		var tone := _random.randf()
		if broad and count == 1:
			# Up close a crown is several clumps of leaves, never one ball.
			var turn := _random.randf() * TAU
			_leafy(tool, foot + Vector3.UP * 2.6 * size, size * 0.72, sides, tone)
			for clump in 4:
				var way := Vector3.RIGHT.rotated(Vector3.UP, turn + clump * TAU / 4.0 + _random.randf_range(-0.4, 0.4))
				_leafy(tool, foot + (way * _random.randf_range(2.2, 3.1) + Vector3.UP * _random.randf_range(0.4, 2.6)) * size, size * _random.randf_range(0.46, 0.62), sides - 1, tone)
		elif broad:
			_leafy(tool, foot, size, sides, tone)
		else:
			if count == 1:
				_spruce(tool, foot, size, sides, tone, 9 if sides > 6 else 5)
			else:
				_conifer(tool, foot, size, sides, tone, 2 if sides > 4 else 1)
	tool.index() # Or the card would work out every corner up to three times.
	return tool.commit()


## A spruce for the near forest: whorls of single boughs that hang and end in points, with sky between them and a trunk below.
func _spruce(tool: SurfaceTool, foot: Vector3, size: float, boughs: int, tone: float, whorls: int) -> void:
	var tall := 15.5 * size
	var turn := _random.randf() * TAU
	for side in 4: # The trunk, seen only at the foot and through gaps.
		var a := Vector3.RIGHT.rotated(Vector3.UP, side * TAU / 4.0) * 0.26 * size
		var b := Vector3.RIGHT.rotated(Vector3.UP, (side + 1) * TAU / 4.0) * 0.26 * size
		for point: Vector3 in [a, b, Vector3.UP * tall * 0.8]:
			tool.set_normal((a + b).normalized())
			tool.set_color(Color(tone, 0.06, 0.0))
			tool.add_vertex(foot + point)
	for whorl in whorls:
		var share := whorl / float(whorls - 1)
		var from := tall * lerpf(0.20, 0.93, pow(share, 0.92))
		var reach := lerpf(3.4, 0.55, pow(share, 0.85)) * size * _random.randf_range(0.86, 1.1)
		var hang := reach * lerpf(0.85, 1.25, share)
		var count := boughs if share < 0.7 else maxi(boughs - 3, 4)
		for bough in count:
			var angle := turn + whorl * 1.9 + (bough + _random.randf_range(-0.25, 0.25)) * TAU / count
			var out := Vector3.RIGHT.rotated(Vector3.UP, angle)
			var beside := out.cross(Vector3.UP) * reach * TAU / count * 0.58
			var long := reach * _random.randf_range(0.78, 1.16)
			var root := Vector3.UP * (from + hang * 0.55)
			var tip := out * long + Vector3.UP * (from - hang * _random.randf_range(0.3, 0.6))
			var middle := out * long * 0.55 + Vector3.UP * (from + hang * 0.10)
			for side: float in [-1.0, 1.0]:
				var wing := middle + beside * side - Vector3.UP * hang * 0.34
				for corner: Array in [[root, 0.0], [wing, side], [middle, 0.0], [middle, 0.0], [wing, side], [tip, 0.0]]:
					var point: Vector3 = corner[0]
					tool.set_normal((out + beside.normalized() * float(corner[1]) * 0.7 + Vector3.UP * 0.6).normalized())
					# The inside of the crown lies in shade, the tips in the light.
					tool.set_color(Color(tone, clampf(point.y / tall * 0.6 + Vector2(point.x, point.z).length() / (3.6 * size) * 0.45, 0.0, 1.0), 0.0))
					tool.add_vertex(foot + point)


func _conifer(tool: SurfaceTool, foot: Vector3, size: float, sides: int, tone: float, tiers: int) -> void:
	var tall := 15.0 * size
	var turn := _random.randf() * TAU
	for tier in tiers:
		var low := tall * (0.08 + 0.27 * tier)
		var top := tall * (1.0 if tier == tiers - 1 else 0.62 + 0.2 * tier)
		var half := 3.3 * size * (1.0 - 0.27 * tier)
		for side in sides:
			var a := Vector3.RIGHT.rotated(Vector3.UP, turn + side * TAU / sides)
			var b := Vector3.RIGHT.rotated(Vector3.UP, turn + (side + 1) * TAU / sides)
			for corner: Array in [[a * half + Vector3.UP * low, a], [b * half + Vector3.UP * low, b], [Vector3.UP * top, (a + b).normalized()]]:
				var point: Vector3 = corner[0]
				tool.set_normal(((corner[1] as Vector3) + Vector3.UP * 0.55).normalized())
				tool.set_color(Color(tone, point.y / tall, 0.0))
				tool.add_vertex(foot + point)


func _leafy(tool: SurfaceTool, foot: Vector3, size: float, sides: int, tone: float) -> void:
	var middle := foot + Vector3.UP * 6.4 * size
	var half := Vector3(4.6, 4.4, 4.6) * size
	var turn := _random.randf() * TAU
	var rings: Array[float] = [-0.75, 0.1, 0.72]
	var count := sides + 1
	for side in count:
		var ways: Array[Vector3] = []
		for ring in rings:
			for next in 2:
				var angle := turn + (side + next) * TAU / count
				var flat := cos(ring)
				ways.append(Vector3(cos(angle) * flat, sin(ring), sin(angle) * flat))
		for corner: Vector3 in [ways[0], ways[1], ways[2], ways[2], ways[1], ways[3], ways[2], ways[3], ways[4], ways[4], ways[3], ways[5], ways[4], ways[5], Vector3.UP]:
			tool.set_normal(corner)
			tool.set_color(Color(tone, corner.y * 0.5 + 0.5, 1.0))
			tool.add_vertex(middle + corner * half)
