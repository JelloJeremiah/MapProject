class_name GraphicPlants
extends GraphicTree
## Bushes, ferns, broad leaves and flowers in the style of the graphic trees: a few clear shapes, lit the same way.
## MapUndergrowth plants them in place of the pack's models when a map has `graphic_plants`.

enum Plant { BUSH, FLOWER_BUSH, FERN, BROAD, DAISY, BELLS }

## Sunlit, middle, shade and deepest shade of each, unless the map's own color is used.
const FERN_TONES: Array = ["93cf58", "559f45", "7dbf62", "4f9458"]
const BROAD_TONES: Array = ["a3cf55", "63a344", "88c062", "589a58"]


## The shape of one plant. Bushes are about 1.2 metres wide at size 1, ferns 1.6, flowers stand 0.5 metres tall.
static func shape(plant: Plant, plant_seed: int) -> ArrayMesh:
	var maker := GraphicPlants.new()
	maker._random.seed = plant_seed * 13 + plant
	var mesh: ArrayMesh
	match plant:
		Plant.BUSH, Plant.FLOWER_BUSH: mesh = maker._bush(plant == Plant.FLOWER_BUSH)
		Plant.FERN: mesh = maker._fronds(9, 0.95, 0.62, 0.17, true)
		Plant.BROAD: mesh = maker._fronds(6, 0.55, 0.48, 0.15, false)
		Plant.DAISY: mesh = maker._daisy()
		Plant.BELLS: mesh = maker._bells()
	maker.free()
	return mesh


static func look(plant: Plant, leaf: Color, blossom: Color) -> ShaderMaterial:
	var tones: Array
	if plant <= Plant.FLOWER_BUSH:
		if leaf.h < 0.14 or leaf.h > 0.9:
			# Autumn bushes are dry and russet. The bright orange belongs to the trees, and a low sun adds its own.
			leaf = Color.from_hsv(lerpf(leaf.h, 0.115, 0.5) if leaf.h < 0.5 else leaf.h, leaf.s * 0.62, leaf.v * 0.86)
		tones = GraphicTree.tones_for(leaf, Species.OAK)
	else:
		tones = (FERN_TONES if plant == Plant.FERN else BROAD_TONES).map(func(code: String) -> Color: return Color(code))
	for index in [2, 3]: # They stand low, among grass, where less of the sky reaches them.
		tones[index] = (tones[index] as Color).darkened(0.24)
	var result := GraphicTree.leaf_look(tones, Vector4(0.0, 0.3, 0.0, 0.6))
	result.set_shader_parameter(&"blossom_color", blossom)
	result.set_shader_parameter(&"give", 0.15 if plant <= Plant.FLOWER_BUSH else (0.6 if plant <= Plant.BROAD else 1.0))
	return result


func _bush(flowering: bool) -> ArrayMesh:
	var turn := _random.randf() * TAU
	_clumps.append(_ball(Vector3(0.0, 0.42, 0.0), 0.52))
	for side in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn + side * TAU / 3.0 + _random.randf_range(-0.3, 0.3))
		_clumps.append(_ball(out * _random.randf_range(0.38, 0.52) + Vector3.UP * _random.randf_range(0.2, 0.32), _random.randf_range(0.3, 0.4)))
	var tool := _start_leaves()
	for index in _clumps.size():
		var clump := _clumps[index]
		var middle := Vector3(clump.x, clump.y, clump.z)
		var tone := _random.randf()
		tool.set_uv(Vector2.ZERO)
		_add_core(tool, clump, 0.93, tone)
		var count := int(620.0 * clump.w * clump.w)
		for leaf in count:
			var height := 1.0 - 1.75 * (leaf + 0.5) / count
			var angle := leaf * 2.39996 + _random.randf_range(-0.35, 0.35)
			var flat := sqrt(1.0 - height * height)
			var out := Vector3(cos(angle) * flat, height, sin(angle) * flat)
			var place := middle + _swell(out, clump) * _random.randf_range(0.93, 1.06)
			if place.y < 0.02 or _is_buried(place, index):
				continue
			var blooms := flowering and _random.randf() < 0.13 and height > -0.2
			var reach := _random.randf_range(0.06, 0.1)
			var color := Color(_random.randf(), tone, _openness(place, index), _random.randf())
			var spin := _random.randf() * TAU
			var sides := 5 if blooms else 4
			for side in sides:
				for corner: Vector2 in [Vector2.ZERO, Vector2.from_angle(spin + side * TAU / sides), Vector2.from_angle(spin + (side + 1) * TAU / sides)]:
					var from := corner * reach
					if not blooms: # A pointed leaf.
						from = Vector2(corner.dot(Vector2.from_angle(spin)) * 1.6, corner.dot(Vector2.from_angle(spin).orthogonal()) * 0.7).rotated(spin) * reach
					tool.set_normal(out)
					tool.set_color(color)
					tool.set_custom(0, Color(clump.x, clump.y, clump.z, clump.w))
					tool.set_uv(Vector2(1.0 if blooms else 0.0, 0.0))
					tool.set_uv2(from)
					tool.add_vertex(place + (out * 0.02 if blooms else Vector3.ZERO))
					tool.add_index(_corners)
					_corners += 1
	return tool.commit()


## Leaves that rise from one root and arch over. Ferns have teeth along both sides.
func _fronds(count: int, reach: float, high: float, wide: float, toothed: bool) -> ArrayMesh:
	var tool := _start_leaves()
	var clump := Vector4(0.0, high * 0.3, 0.0, 0.05)
	for frond in count:
		var angle := frond * 2.39996 + _random.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var across := out.cross(Vector3.UP)
		var long := reach * _random.randf_range(0.75, 1.1)
		var tall := high * _random.randf_range(0.8, 1.2)
		var color := Color(_random.randf(), _random.randf(), _random.randf_range(0.6, 1.0), _random.randf())
		var steps := 12 if toothed else 5
		var spine: Array[Vector3] = []
		var edge := PackedFloat32Array()
		for step in steps + 1:
			var share := step / float(steps)
			spine.append(out * long * share + Vector3.UP * tall * (2.35 * share - 1.75 * share * share))
			var full := sin(PI * minf(share * 0.86 + 0.14, 1.0)) if not toothed else (1.0 - share) * minf(share * 7.0, 1.0)
			edge.append(wide * full * ((1.0 if step % 2 == 1 else 0.38) if toothed else 1.0))
		for step in steps:
			for side: float in [-1.0, 1.0]:
				var fold := Vector3.UP * -0.25
				var a := spine[step] + (across * side + fold) * edge[step]
				var b := spine[step + 1] + (across * side + fold) * edge[step + 1]
				var normal := (Vector3.UP + across * side * 0.45 + out * 0.3 * (step / float(steps))).normalized()
				for point: Vector3 in [spine[step], a, spine[step + 1], a, b, spine[step + 1]]:
					_add_corner(tool, clump, point, normal, color)
	return tool.commit()


## Three to five open flowers on thin stems, of different heights.
func _daisy() -> ArrayMesh:
	var tool := _start_leaves()
	for flower in _random.randi_range(3, 5):
		var out := Vector3.RIGHT.rotated(Vector3.UP, flower * 2.39996)
		var top := out * _random.randf_range(0.05, 0.26) + Vector3.UP * _random.randf_range(0.32, 0.56)
		_stem(tool, out * 0.02, top)
		var facing := (Vector3.UP + out * 0.35).normalized()
		var side := facing.cross(Vector3.FORWARD).normalized()
		var other := facing.cross(side)
		var size := _random.randf_range(0.06, 0.085)
		var color := Color(_random.randf(), _random.randf(), 1.0, _random.randf())
		for petal in 6:
			var angle := petal * TAU / 6.0
			var way := side * cos(angle) + other * sin(angle)
			var wide := (other * cos(angle) - side * sin(angle)) * size * 0.42
			_blossom(tool, [top, top + way * size * 0.7 + wide + facing * 0.012, top + way * size * 1.15, top, top + way * size * 1.15, top + way * size * 0.7 - wide + facing * 0.012], facing, color, 1.0)
		var heart := facing * 0.014
		_blossom(tool, [top + heart + side * 0.02, top + heart - side * 0.012 + other * 0.018, top + heart - side * 0.012 - other * 0.018], facing, color, 2.0)
	return tool.commit()


## Spires with bells that grow smaller toward the tip.
func _bells() -> ArrayMesh:
	var tool := _start_leaves()
	for spire in _random.randi_range(2, 3):
		var out := Vector3.RIGHT.rotated(Vector3.UP, spire * 2.39996)
		var root := out * 0.07
		var top := out * _random.randf_range(0.08, 0.2) + Vector3.UP * _random.randf_range(0.55, 0.8)
		_stem(tool, root, top)
		var color := Color(_random.randf(), _random.randf(), 1.0, _random.randf())
		for bell in 13:
			var share := bell / 12.0
			var way := Vector3.RIGHT.rotated(Vector3.UP, bell * 2.39996)
			var place := root.lerp(top, lerpf(0.42, 1.0, share))
			var size := lerpf(0.075, 0.028, share)
			var side := way.cross(Vector3.UP)
			var tip := place + way * size - Vector3.UP * size * 0.5
			_blossom(tool, [place, tip + side * size * 0.6, tip - side * size * 0.6, place, tip - side * size * 0.6, place + way * size * 0.75 + Vector3.UP * size * 0.35,
				place, place + way * size * 0.75 + Vector3.UP * size * 0.35, tip + side * size * 0.6], (way + Vector3.UP * 0.5).normalized(), color, 1.0)
	return tool.commit()


func _stem(tool: SurfaceTool, from: Vector3, to: Vector3) -> void:
	for side: Vector3 in [Vector3.RIGHT * 0.007, Vector3.BACK * 0.007]:
		for point: Vector3 in [from - side, from + side, to, from - side, to, to - side]:
			tool.set_uv(Vector2.ZERO)
			_add_corner(tool, Vector4(0.0, 0.1, 0.0, 0.05), point, Vector3.UP, Color(0.5, 0.5, 0.8, 0.5))
	# A few leaves at the foot.
	for leaf in 3:
		var way := Vector3.RIGHT.rotated(Vector3.UP, leaf * 2.1 + from.x * 40.0)
		var wide := way.cross(Vector3.UP) * 0.022
		for point: Vector3 in [from + wide, from - wide, from + way * 0.16 + Vector3.UP * 0.16]:
			_add_corner(tool, Vector4(0.0, 0.1, 0.0, 0.05), point, Vector3.UP, Color(0.5, 0.5, 0.8, 0.5))


## `kind` 1 is a petal and 2 the golden heart of a flower.
func _blossom(tool: SurfaceTool, points: Array[Vector3], normal: Vector3, color: Color, kind: float) -> void:
	for point in points:
		tool.set_uv(Vector2(kind, 0.0))
		_add_corner(tool, Vector4(0.0, 0.1, 0.0, 0.05), point, normal, color)
	tool.set_uv(Vector2.ZERO)
