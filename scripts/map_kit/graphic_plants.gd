class_name GraphicPlants
extends GraphicTree
## Bushes, ferns, broad leaves and flowers in the style of the graphic trees: a few clear shapes, lit the same way.
## MapUndergrowth plants them in place of the pack's models when a map has `graphic_plants`.

enum Plant { BUSH, FLOWER_BUSH, FERN, BROAD, DAISY, BELLS, REEDS, LILY, BRAMBLE }

## Sunlit, middle, shade and deepest shade of each, unless the map's own color is used.
const FERN_TONES: Array = ["93cf58", "559f45", "7dbf62", "4f9458"]
const REED_TONES: Array = ["c3c566", "8f9f4a", "8aa463", "5f8456"]
const LILY_TONES: Array = ["8fc860", "4f9a52", "5fa468", "3f8058"]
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
		Plant.REEDS: mesh = maker._reeds()
		Plant.LILY: mesh = maker._lily()
		Plant.BRAMBLE: mesh = maker._bramble()
	maker.free()
	return mesh


static func is_bush(plant: Plant) -> bool:
	return plant <= Plant.FLOWER_BUSH or plant == Plant.BRAMBLE


static func look(plant: Plant, leaf: Color, blossom: Color) -> ShaderMaterial:
	var tones: Array
	if is_bush(plant):
		if plant == Plant.BRAMBLE: # Darker and duller than the bushes around it, with dark berries.
			leaf = Color.from_hsv(leaf.h, leaf.s * 0.8, leaf.v * 0.8)
			blossom = Color("8c2f4e")
		if leaf.h < 0.14 or leaf.h > 0.9:
			# Autumn bushes are dry and russet. The bright orange belongs to the trees, and a low sun adds its own.
			leaf = Color.from_hsv(lerpf(leaf.h, 0.115, 0.5) if leaf.h < 0.5 else leaf.h, leaf.s * 0.62, leaf.v * 0.86)
		tones = GraphicTree.tones_for(leaf, Species.OAK)
	else:
		tones = _tones_of(plant).map(func(code: String) -> Color: return Color(code))
	for index in [2, 3]: # They stand low, among grass, where less of the sky reaches them.
		tones[index] = (tones[index] as Color).darkened(0.24)
	var result := GraphicTree.leaf_look(tones, Vector4(0.0, 0.3, 0.0, 0.6))
	result.set_shader_parameter(&"blossom_color", blossom)
	result.set_shader_parameter(&"give", 0.15 if is_bush(plant) else (0.6 if plant <= Plant.BROAD else 1.0))
	return GraphicTree.cut(result) if is_bush(plant) else result


static func _tones_of(plant: Plant) -> Array:
	match plant:
		Plant.FERN: return FERN_TONES
		Plant.REEDS: return REED_TONES
		Plant.LILY: return LILY_TONES
	return BROAD_TONES


## A stand of reeds about a metre across and two tall, a few with dark seed heads. They root under water.
func _reeds() -> ArrayMesh:
	var tool := _start_leaves()
	for blade in 26:
		var spot := Vector2.from_angle(blade * 2.39996) * sqrt(blade / 26.0) * 0.55
		var root := Vector3(spot.x, -0.3, spot.y)
		var lean := Vector3(spot.x, 0.0, spot.y) * _random.randf_range(0.2, 0.7) + Vector3(_random.randf_range(-0.1, 0.1), 0.0, _random.randf_range(-0.1, 0.1))
		var tall := _random.randf_range(1.1, 2.0)
		var side := Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU)
		var color := Color(_random.randf(), _random.randf(), _random.randf_range(0.6, 1.0), _random.randf())
		var wide := _random.randf_range(0.016, 0.026)
		var before := root
		for step in 3:
			var share := (step + 1) / 3.0
			var next := root + Vector3.UP * (tall + 0.3) * share + lean * share * share
			var a := side * wide * (1.0 - step / 3.0 * 0.6)
			var b := side * wide * (1.0 - share * 0.95)
			for point: Vector3 in [before - a, before + a, next + b, before - a, next + b, next - b]:
				tool.set_uv(Vector2.ZERO)
				_add_corner(tool, Vector4(0.0, 0.5, 0.0, 0.3), point, (Vector3.UP + lean).normalized(), color)
			before = next
		if blade % 4 == 0: # A seed head.
			for turn in 3:
				var out := Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 3.0) * 0.022
				var other := Vector3.RIGHT.rotated(Vector3.UP, (turn + 1) * TAU / 3.0) * 0.022
				_blossom(tool, [before + out, before + other, before + other + Vector3.UP * 0.2, before + out, before + other + Vector3.UP * 0.2, before + out + Vector3.UP * 0.2],
					(out + other).normalized(), color, 1.0)
	return tool.commit()


## Round leaves that lie on the water, and one or two open flowers.
func _lily() -> ArrayMesh:
	var tool := _start_leaves()
	for leaf in 7:
		var spot := Vector2.from_angle(leaf * 2.39996) * sqrt(leaf / 7.0) * 0.8
		var middle := Vector3(spot.x, 0.02 + leaf * 0.002, spot.y)
		var size := _random.randf_range(0.17, 0.3)
		var open := _random.randf() * TAU
		var color := Color(_random.randf(), _random.randf(), 1.0, _random.randf())
		for side in 11: # The twelfth slice is missing, as on real ones.
			var a := Vector3.RIGHT.rotated(Vector3.UP, open + side * TAU / 12.0) * size
			var b := Vector3.RIGHT.rotated(Vector3.UP, open + (side + 1) * TAU / 12.0) * size
			for point: Vector3 in [middle, middle + b + Vector3.UP * 0.008, middle + a + Vector3.UP * 0.008]:
				tool.set_uv(Vector2.ZERO)
				_add_corner(tool, Vector4(0.0, 0.0, 0.0, 0.3), point, Vector3.UP, color)
	for flower in _random.randi_range(1, 2):
		var place := Vector3(_random.randf_range(-0.5, 0.5), 0.04, _random.randf_range(-0.5, 0.5))
		var color := Color(_random.randf(), _random.randf(), 1.0, _random.randf())
		for ring in 2:
			for petal in 8:
				var way := Vector3.RIGHT.rotated(Vector3.UP, (petal + ring * 0.5) * TAU / 8.0)
				var across := way.cross(Vector3.UP) * 0.03
				var tip := place + way * (0.13 - ring * 0.05) + Vector3.UP * (0.06 + ring * 0.06)
				var half := place.lerp(tip, 0.55)
				_blossom(tool, [place, half + across, tip, place, tip, half - across], (Vector3.UP + way * 0.4).normalized(), color, 1.0)
		_blossom(tool, [place + Vector3(0.03, 0.07, 0.0), place + Vector3(-0.02, 0.07, 0.026), place + Vector3(-0.02, 0.07, -0.026)], Vector3.UP, color, 2.0)
	return tool.commit()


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
		tool.set_uv(Vector2(-1.0, 0.0))
		_add_core(tool, clump, 0.84, tone, 0.4)
		var count := int(170.0 * clump.w * clump.w)
		for leaf in count:
			var height := 1.0 - 1.75 * (leaf + 0.5) / count
			var angle := leaf * 2.39996 + _random.randf_range(-0.35, 0.35)
			var flat := sqrt(1.0 - height * height)
			var out := Vector3(cos(angle) * flat, height, sin(angle) * flat)
			var place := middle + _swell(out, clump) * _random.randf_range(0.9, 1.04)
			if place.y < 0.02 or _is_buried(place, index):
				continue
			var color := Color(_random.randf(), tone, _openness(place, index), _random.randf())
			_add_spray(tool, clump, place, out, _random.randf_range(0.15, 0.2), SPRAY_AT[Species.BIRCH], color)
			if flowering and _random.randf() < 0.4 and height > -0.2:
				var reach := _random.randf_range(0.06, 0.09)
				var spin := _random.randf() * TAU
				for side in 5:
					for corner: Vector2 in [Vector2.ZERO, Vector2.from_angle(spin + side * TAU / 5.0), Vector2.from_angle(spin + (side + 1) * TAU / 5.0)]:
						tool.set_normal(out)
						tool.set_color(color)
						tool.set_custom(0, Color(clump.x, clump.y, clump.z, clump.w))
						tool.set_uv(Vector2(3.0, 0.0))
						tool.set_uv2(corner * reach)
						tool.add_vertex(place + out * 0.05)
						tool.add_index(_corners)
						_corners += 1
	return tool.commit()


## A low, tangled mound of canes that arch out and root again where they touch the ground, with berries.
## About 2 metres wide.
func _bramble() -> ArrayMesh:
	_clumps.append(_ball(Vector3(0.0, 0.2, 0.0), 0.46))
	for side in 2:
		_clumps.append(_ball(Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU) * 0.42 + Vector3.UP * 0.14, 0.32))
	var tool := _start_leaves()
	for clump in _clumps:
		tool.set_uv(Vector2(-1.0, 0.0))
		_add_core(tool, clump, 0.8, 0.3, 0.25)
	var clump := _clumps[0]
	for cane in 15:
		var out := Vector3.RIGHT.rotated(Vector3.UP, cane * 2.39996 + _random.randf_range(-0.3, 0.3))
		var across := out.cross(Vector3.UP)
		var root := out * _random.randf_range(0.0, 0.25)
		var long := _random.randf_range(0.6, 1.15)
		var tall := _random.randf_range(0.5, 0.95)
		var sway := across * _random.randf_range(-0.3, 0.3)
		var tone := _random.randf()
		var before := root
		for step in 11:
			var share := (step + 1) / 11.0
			var next := root + out * long * share + sway * share * share + Vector3.UP * tall * (3.4 * share - 3.25 * share * share)
			for side: Vector3 in [across * 0.009, Vector3.UP * 0.009]:
				for point: Vector3 in [before - side, before + side, next, before - side, next, next - side]:
					tool.set_uv(Vector2(-1.0, 0.0))
					_add_corner(tool, clump, point, (out + Vector3.UP).normalized(), Color(0.3, tone, 0.6, 0.5))
					tool.add_index(_corners)
					_corners += 1
			var color := Color(_random.randf(), tone, lerpf(0.55, 1.0, clampf(next.y / 0.7, 0.0, 1.0)), _random.randf())
			var aside := across * (0.07 if step % 2 == 0 else -0.07)
			_add_spray(tool, clump, next + aside, (out * 0.5 + Vector3.UP + aside * 4.0).normalized(), _random.randf_range(0.1, 0.15), SPRAY_AT[Species.BIRCH], color)
			if share > 0.35 and _random.randf() < 0.3: # A little cluster of berries.
				for berry in 3:
					var spin := _random.randf() * TAU
					var middle := next - aside * 0.6 + Vector3(_random.randf_range(-0.03, 0.03), 0.03, _random.randf_range(-0.03, 0.03))
					for side in 5:
						for corner: Vector2 in [Vector2.ZERO, Vector2.from_angle(spin + side * TAU / 5.0), Vector2.from_angle(spin + (side + 1) * TAU / 5.0)]:
							tool.set_uv(Vector2(3.0, 0.0))
							tool.set_normal((out + Vector3.UP).normalized())
							tool.set_color(color)
							tool.set_custom(0, Color(clump.x, clump.y, clump.z, clump.w))
							tool.set_uv2(corner * 0.022)
							tool.add_vertex(middle)
							tool.add_index(_corners)
							_corners += 1
			before = next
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
