class_name GraphicTree
extends StaticBody3D
## A tree in the simple, graphic style: a trunk that flares at the foot, curves and forks, and clear balls of
## leaves with sky between them. The same seed always grows the same tree.

## OAK spreads wide. PINE is tall and bare below, with tufts of needles. SPRUCE is a cone of drooping boughs.
## BIRCH is slender and gray, with a few small balls of leaves on short twigs.
enum Species { OAK, PINE, SPRUCE, BIRCH }

## The tones of each species: sunlit, middle, shade and deepest shade of the leaves, then the same three of the bark.
## The sky tints shade blue, so greens here end up teal.
const TONES: Dictionary[Species, Array] = {
	Species.OAK: ["a9c94e", "5f9a3e", "8cbc62", "5c9858", "a9785a", "825843", "8a6458"],
	Species.PINE: ["8fce5a", "4a9a4c", "74b46c", "468a5a", "b07a56", "8a5a42", "8c6256"],
	Species.SPRUCE: ["7dba62", "468a56", "80b468", "568c54", "86604e", "664838", "745650"],
	Species.BIRCH: ["b4d455", "72ab42", "98c464", "68a25a", "e2dacb", "b8b0a6", "c0bab8"],
}

const LEAVES: Shader = preload("res://shaders/graphic_leaves.gdshader")
const CUT_LEAVES: Shader = preload("res://shaders/graphic_leaves_cut.gdshader")
const SPRAYS: Texture2D = preload("res://art/leaves.png")
## Where each species' spray lies in that picture.
const SPRAY_AT: Dictionary[Species, Vector2] = {Species.OAK: Vector2.ZERO, Species.BIRCH: Vector2(0.5, 0.0), Species.PINE: Vector2(0.0, 0.5), Species.SPRUCE: Vector2(0.5, 0.5)}
## Metres before each species' bark repeats: small is fine bark, large is coarse.
const BARK_WIDTH: Dictionary[Species, float] = {Species.OAK: 1.0, Species.PINE: 1.35, Species.SPRUCE: 0.7, Species.BIRCH: 1.0}
const BARK: Shader = preload("res://shaders/graphic_bark.gdshader")
## Sprays of leaves on each square metre of a clump, up close.
const SPRAYS_PER_METRE: float = 8.5
## Single leaves on each square metre of a clump, farther away.
const LEAVES_PER_METRE: float = 23.0
const TRUNK_SIDES: int = 12
## Beyond this many metres a tree has fewer, larger leaves.
const PLAIN_FROM: float = 42.0

var _random := RandomNumberGenerator.new()
var _wood := SurfaceTool.new()
var _clumps: Array[Vector4] = [] # Middle and size.
var _species := Species.OAK
var _corners: int = 0 # How many the mesh being built has so far.
var _shaded_from: float = 2.6 # Height at which leaves begin to darken the wood.


## Grows the tree with its foot at the origin. At size 1 an oak is about 8 metres tall, a pine 12, a spruce 9 and a birch 8.
## `tones` are other colors, as in TONES. `shapes` keeps what was built, so trees with the same seed and species share it.
func grow(tree_seed: int, size: float = 1.0, species: Species = Species.OAK, tones_used: Array = [], shapes: Dictionary = {}) -> void:
	_species = species
	var key := Vector2i(tree_seed, species)
	if not shapes.has(key):
		shapes[key] = _shape(tree_seed)
	var shape: Dictionary = shapes[key]
	var tones: Array = tones_used if not tones_used.is_empty() else tones_of(species)
	var holder := Node3D.new()
	holder.name = "Tree"
	holder.scale = Vector3.ONE * size
	add_child(holder)
	# Trees of one shape and color share their materials too, so the engine can draw them all at once.
	var dress := [key, tones.map(func(tone: Color) -> String: return tone.to_html())]
	if not shapes.has(dress):
		var plain := leaf_look(tones, shape.crown)
		shapes[dress] = [PaintKit.bare_material(BARK, {
			&"bright_color": tones[4], &"middle_color": tones[5], &"shade_color": tones[6], &"noise": PaintKit.NOISE,
			&"surfaces": PaintKit.SURFACES, &"bumps": PaintKit.BUMPS, &"bark_width": BARK_WIDTH[species], &"papery": species == Species.BIRCH}), plain, cut(plain)]
	var look: ShaderMaterial = shapes[dress][1]
	PaintKit.add_mesh(holder, shape.wood, shapes[dress][0])
	var near := PaintKit.add_mesh(holder, shape.leaves, shapes[dress][2])
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.visibility_range_end = PLAIN_FROM + 0.6 # The two overlap a little and have no margins, or a tree this far away can lose both after the camera jumps.
	# From afar, fewer and larger leaves look the same.
	var far := PaintKit.add_mesh(holder, shape.far_leaves, look)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = PLAIN_FROM - 0.6
	# Shadows come from slightly smaller, plain balls, so leaves never speckle each other with shade.
	PaintKit.add_mesh(holder, shape.shadow, look).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	set_meta(&"struck", "wood")
	var solid := CylinderShape3D.new()
	solid.radius = (0.42 if species in [Species.OAK, Species.PINE] else 0.26) * size
	solid.height = 3.0 * size
	PaintKit.add_shape(self, solid, Transform3D(Basis(), Vector3.UP * 1.4 * size))


## Grows every shape a wood will need at once, on several threads, and keeps them in `shapes` for `grow`.
static func grow_shapes(seeds: Array[int], shapes: Dictionary) -> void:
	var keys: Array[Vector2i] = []
	for tree_seed in seeds:
		for species: Species in Species.values():
			keys.append(Vector2i(tree_seed, species))
	var made: Array[Dictionary] = []
	made.resize(keys.size())
	var work := func(index: int) -> void:
		var maker := GraphicTree.new()
		maker._species = keys[index].y as Species
		made[index] = maker._shape(keys[index].x)
		maker.free()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, keys.size(), LandGrid.THREADS, true))
	for index in keys.size():
		shapes[keys[index]] = made[index]


static func tones_of(species: Species) -> Array:
	return TONES[species].map(func(code: String) -> Color: return Color(code))


## Tones for leaves of any color: greens stay close to the species' own, and autumn colors get a purer, warmer shade.
static func tones_for(leaf: Color, species: Species) -> Array:
	var tones := tones_of(species)
	var green := leaf.h > 0.18 and leaf.h < 0.5
	var own: Array[Color] = [
		Color.from_hsv(fposmod(leaf.h + (0.03 if not green else -0.05), 1.0), leaf.s * 0.92, minf(leaf.v * 1.22, 1.0)), leaf,
		Color.from_hsv(fposmod(leaf.h - (0.015 if not green else -0.03), 1.0), minf(leaf.s * (0.82 if green else 0.92), 1.0), minf(leaf.v * (1.12 if green else 1.28), 1.0)),
		Color.from_hsv(fposmod(leaf.h - (0.035 if not green else -0.06), 1.0), minf(leaf.s * (0.8 if green else 0.92), 1.0), minf(leaf.v * (0.88 if green else 1.08), 1.0))]
	# Fresh greens take after the species. Dull ones, as in a desert, stay as the map wants them.
	var share := lerpf(1.0, 0.3, smoothstep(0.28, 0.4, leaf.s)) if green else 1.0
	for index in 4:
		tones[index] = (tones[index] as Color).lerp(own[index], share)
	return tones


## The same leaves, cut out of the drawn sprays.
static func cut(look: ShaderMaterial) -> ShaderMaterial:
	var result := look.duplicate() as ShaderMaterial
	result.shader = CUT_LEAVES
	result.set_shader_parameter(&"sprays", SPRAYS)
	return result


static func leaf_look(tones: Array, crown: Vector4) -> ShaderMaterial:
	return PaintKit.bare_material(LEAVES, {
		&"bright_color": tones[0], &"middle_color": tones[1], &"shade_color": tones[2], &"deep_color": tones[3],
		&"noise": PaintKit.NOISE, &"see_through": 0.3, &"middle_from": 0.3, &"bright_from": 0.68, &"step_softness": 0.16, &"crown": crown})


func _shape(tree_seed: int) -> Dictionary:
	_random.seed = tree_seed
	var species := _species
	_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	match species:
		Species.OAK: _grow_oak()
		Species.PINE: _grow_pine()
		Species.SPRUCE: _grow_spruce()
		Species.BIRCH: _grow_birch()
	_wood.index()
	var conical := species == Species.SPRUCE
	return {wood = _wood.commit(), leaves = _spruce_mesh(false, true) if conical else _spray_mesh(), far_leaves = _spruce_mesh(false) if conical else _leaf_mesh(true),
		shadow = _spruce_mesh(true) if conical else _shadow_mesh(), crown = _crown()}


## A spruce for whole forests seen from afar: a few ragged skirts, cheap enough for thousands.
static func far_spruce(tree_seed: int) -> ArrayMesh:
	var tree := GraphicTree.new()
	tree._random.seed = tree_seed
	var tool := tree._start_leaves()
	for tier in 6:
		var share := tier / 5.0
		var top := lerpf(2.7, 9.2, share)
		var wide := lerpf(2.2, 0.5, pow(share, 0.85))
		var drop := lerpf(2.3, 1.3, share)
		var clump := Vector4(0.0, top - drop * 0.6, 0.0, maxf(wide, 0.8))
		var tone := tree._random.randf()
		var teeth := 7 if tier < 4 else 5
		for tooth in teeth * 2:
			var points: Array[Vector3] = [Vector3.UP * top]
			for corner in 2:
				var angle := (tooth + corner) * PI / teeth + tier * 0.7
				var long := (tooth + corner) % 2 == 0
				points.append(Vector3(cos(angle), 0.0, sin(angle)) * wide * (1.05 if long else 0.68) + Vector3.UP * (top - drop * (1.08 if long else 0.78)))
			var out := (points[1] + points[2]) * Vector3(1.0, 0.0, 1.0)
			for point in points:
				tree._add_corner(tool, clump, point, (out.normalized() + Vector3.UP * 0.6).normalized(), Color(0.5, tone, 0.8, 0.5))
	tree.free()
	tool.index()
	return tool.commit()


# --- Wood ---

func _grow_oak() -> void:
	var lean := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.15, 0.4)
	var fork := Vector3(lean.x, _random.randf_range(2.0, 2.5), lean.y)
	_limb(Vector3(0.0, -0.5, 0.0), Vector3(-lean.x * 0.5, 1.0, -lean.y * 0.5), fork, 0.42, 0.33, true)
	var first := _random.randf() * TAU
	var limbs := 3
	for index in limbs:
		var angle := first + index * TAU / limbs + _random.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var tall := index == 0 # One limb climbs on and carries the crown.
		var reach := _random.randf_range(0.5, 0.9) if tall else _random.randf_range(1.9, 2.5)
		var top := fork + out * reach + Vector3.UP * (_random.randf_range(3.4, 3.9) if tall else _random.randf_range(1.5, 2.6))
		var bend := fork + out * reach * (0.2 if tall else 0.75) + Vector3.UP * (1.7 if tall else 0.6)
		_limb(fork - Vector3.UP * 0.25, bend, top, 0.27 if tall else 0.22, 0.09)
		_clumps.append(_ball(top + Vector3.UP * 0.35, 1.55 if tall else 1.35))
		# A side branch from halfway, turned to one side, with a smaller ball of its own.
		for side: float in ([-1.0, 1.0] if tall else [1.0 if index == 1 else -1.0]):
			var from := _on_curve(fork, bend, top, 0.55)
			var turned := out.rotated(Vector3.UP, side * _random.randf_range(1.0, 1.4))
			var tip := from + turned * _random.randf_range(1.3, 1.7) + Vector3.UP * _random.randf_range(0.3, 0.9)
			_limb(from, from + turned * 0.8, tip, 0.12, 0.05)
			_clumps.append(_ball(tip + Vector3.UP * 0.15, _random.randf_range(0.8, 1.05)))
	# A small tuft low on the trunk's side, as old trees have.
	var low := Vector3.FORWARD.rotated(Vector3.UP, first + 0.9)
	var knee := fork * 0.72
	_limb(knee, knee + low * 0.6, knee + low * 1.15 + Vector3.UP * 0.35, 0.08, 0.035)
	_clumps.append(_ball(knee + low * 1.25 + Vector3.UP * 0.45, 0.5))


## A thick, tall trunk with broken stubs below and curved branches above, each with a flat tuft of needles.
func _grow_pine() -> void:
	_shaded_from = 7.0
	var lean := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.2, 0.6)
	var foot := Vector3(0.0, -0.5, 0.0)
	var bend := Vector3(-lean.x * 0.7, 5.5, -lean.y * 0.7)
	var top := Vector3(lean.x, 11.2, lean.y)
	_limb(foot, bend, top, 0.46, 0.13, true, 1.7)
	_clumps.append(_ball(top + Vector3.UP * 0.2, 1.25))
	var angle := _random.randf() * TAU
	for index in 8:
		angle += 2.4 + _random.randf_range(-0.3, 0.3)
		var share := lerpf(0.52, 0.93, index / 7.0)
		var from := _on_curve(foot, bend, top, share)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var reach := lerpf(2.3, 1.1, index / 7.0) * _random.randf_range(0.85, 1.15)
		var tip := from + out * reach + Vector3.UP * _random.randf_range(0.5, 0.9)
		_limb(from, from + out * reach * 0.7 - Vector3.UP * 0.1, tip, lerpf(0.13, 0.08, index / 7.0), 0.04)
		_clumps.append(_ball(tip + Vector3.UP * 0.1, lerpf(1.3, 0.95, index / 7.0)))
	for stub in 5:
		angle += 2.0 + _random.randf()
		var from := _on_curve(foot, bend, top, _random.randf_range(0.2, 0.5))
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_limb(from, from + out * 0.45, from + out * _random.randf_range(0.6, 0.85) + Vector3.UP * _random.randf_range(-0.1, 0.25), 0.07, 0.03)


func _grow_spruce() -> void:
	_shaded_from = 0.6
	_limb(Vector3(0.0, -0.5, 0.0), Vector3(0.0, 4.0, 0.0), Vector3(0.0, 8.6, 0.0), 0.24, 0.03, true, 1.7)


## A thin trunk that sways to one side and back, with small balls of leaves far apart.
func _grow_birch() -> void:
	_shaded_from = 5.0
	var lean := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.5, 0.9)
	var foot := Vector3(0.0, -0.5, 0.0)
	var bend := Vector3(-lean.x, 3.6, -lean.y)
	var top := Vector3(lean.x, 7.0, lean.y)
	_limb(foot, bend, top, 0.25, 0.07, true, 1.5)
	_clumps.append(_ball(top + Vector3.UP * 0.35, 1.2))
	var angle := _random.randf() * TAU
	for index in 5:
		angle += 2.4 + _random.randf_range(-0.35, 0.35)
		var from := _on_curve(foot, bend, top, [0.42, 0.54, 0.65, 0.76, 0.86][index])
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var reach: float = [0.9, 1.6, 1.5, 1.35, 1.1][index]
		var tip := from + out * reach + Vector3.UP * _random.randf_range(0.35, 0.8)
		_limb(from, from + out * reach * 0.6, tip, 0.07, 0.03)
		_clumps.append(_ball(tip + Vector3.UP * 0.1, [0.42, 0.85, 0.95, 0.8, 0.7][index]))


func _ball(middle: Vector3, size: float) -> Vector4:
	return Vector4(middle.x, middle.y, middle.z, size * _random.randf_range(0.92, 1.08))


func _on_curve(from: Vector3, bend: Vector3, to: Vector3, share: float) -> Vector3:
	return from.lerp(bend, share).lerp(bend.lerp(to, share), share)


## A curved, tapering piece of wood. The trunk (`flares`) spreads into roots at its foot.
## `crowded` above 1 puts more of its rings near the foot, for tall trunks.
func _limb(from: Vector3, bend: Vector3, to: Vector3, thick: float, thin: float, flares: bool = false, crowded: float = 1.0) -> void:
	var rings := 12 if flares else 7
	var sides := TRUNK_SIDES if flares else 8
	var roots := _random.randf() * TAU
	var repeats := maxi(roundi(PI * (thick + thin) / BARK_WIDTH[_species]), 1)
	var side := Vector3.RIGHT
	var tool_from: Array[PackedVector3Array] = []
	var length := from.distance_to(to)
	for ring in rings + 1:
		var share := pow(ring / float(rings), crowded)
		var along := (bend - from).lerp(to - bend, share).normalized()
		side = (side - along * side.dot(along)).normalized()
		var other := along.cross(side)
		var points := PackedVector3Array()
		for corner in sides + 1:
			var angle := corner % sides * TAU / sides
			var wide := lerpf(thick, thin, share)
			if flares:
				var foot := exp(-maxf(share * length - 0.35, 0.0) * 2.6)
				wide *= 1.0 + foot * (0.55 + 0.4 * cos(angle * 4.0 + roots)) + 0.05 * sin(angle * 3.0 + share * 5.0)
			points.append(_on_curve(from, bend, to, share) + (side * cos(angle) + other * sin(angle)) * wide)
		tool_from.append(points)
	var stretch := _random.randf() * 20.0
	for ring in rings:
		for corner in sides:
			for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var r := ring + step.y
				var c := corner + step.x
				var around := tool_from[r][(c + 1) % sides] - tool_from[r][(c + sides - 1) % sides]
				var up := tool_from[mini(r + 1, rings)][c] - tool_from[maxi(r - 1, 0)][c]
				_wood.set_normal(up.cross(around).normalized() * -1.0)
				_wood.set_uv(Vector2(c * repeats / float(sides), stretch + pow(r / float(rings), crowded) * length))
				_wood.set_color(Color(1.0 - smoothstep(_shaded_from, _shaded_from + 2.0, tool_from[r][c].y), 1.0 - smoothstep(0.0, 1.3, tool_from[r][c].y) if flares else 0.0, 0.0))
				_wood.add_vertex(tool_from[r][c])


# --- Leaves ---

## Clumps covered in cut-out sprays. Between them the dark inside of the clump shows, which gives the crown its depth.
func _spray_mesh() -> ArrayMesh:
	var tool := _start_leaves()
	for index in _clumps.size():
		var clump := _clumps[index]
		var middle := Vector3(clump.x, clump.y, clump.z)
		var tone := _random.randf()
		tool.set_uv(Vector2(-1.0, 0.0))
		_add_core(tool, clump, 0.84, tone, 0.3)
		var count := int(SPRAYS_PER_METRE * 4.0 * PI * clump.w * clump.w * 0.9)
		for spray in count:
			var height := 1.0 - 2.0 * (spray + 0.5) / count
			var angle := spray * 2.39996 + _random.randf_range(-0.35, 0.35)
			var flat := sqrt(1.0 - height * height)
			var out := Vector3(cos(angle) * flat, height, sin(angle) * flat)
			# Now and then a spray sticks out, or crowns look clipped with shears.
			var place := middle + _swell(out, clump) * (_random.randf_range(0.88, 1.03) + (_random.randf_range(0.05, 0.16) if _random.randf() < 0.22 else 0.0))
			if not _is_buried(place, index):
				_add_spray(tool, clump, place, out, _random.randf_range(0.3, 0.42) * lerpf(0.75, 1.1, clump.w / 1.5), SPRAY_AT[_species],
						Color(_random.randf(), tone, _openness(place, index), _random.randf()))
	return tool.commit()


## One square with a drawn spray on it, always turned to the camera.
func _add_spray(tool: SurfaceTool, clump: Vector4, place: Vector3, out: Vector3, reach: float, picture: Vector2, color: Color) -> void:
	var spin := _random.randf() * TAU
	for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		tool.set_normal(out)
		tool.set_color(color)
		tool.set_custom(0, Color(clump.x, clump.y, clump.z, clump.w))
		tool.set_uv(picture + (corner * 0.5 + Vector2(0.5, 0.5)) * 0.5)
		tool.set_uv2(corner.rotated(spin) * reach)
		tool.add_vertex(place)
	for corner: int in [0, 1, 2, 0, 2, 3]:
		tool.add_index(_corners + corner)
	_corners += 4


## `plain` has a third of the leaves, each larger.
func _leaf_mesh(plain: bool = false) -> ArrayMesh:
	var tool := _start_leaves()
	for index in _clumps.size():
		var clump := _clumps[index]
		var middle := Vector3(clump.x, clump.y, clump.z)
		var tone := _random.randf()
		_add_core(tool, clump, 0.93, tone)
		var needles := _species == Species.PINE
		var count := int(LEAVES_PER_METRE * (0.55 if needles else 1.0) * 4.0 * PI * clump.w * clump.w * 0.9 * (0.3 if plain else 1.0))
		for leaf in count:
			# Evenly spread over the ball, with a little disorder.
			var height := 1.0 - 2.0 * (leaf + 0.5) / count
			var angle := leaf * 2.39996 + _random.randf_range(-0.35, 0.35)
			var flat := sqrt(1.0 - height * height)
			var out := Vector3(cos(angle) * flat, height, sin(angle) * flat)
			var place := middle + _swell(out, clump) * _random.randf_range(0.93, 1.05)
			if _is_buried(place, index):
				continue
			var reach := _random.randf_range(0.085, 0.17) * lerpf(0.8, 1.1, clump.w / 1.5) * (1.7 if plain else 1.0)
			var color := Color(_random.randf(), tone, _openness(place, index), _random.randf())
			var spin := _random.randf() * TAU
			var outline := PackedVector2Array()
			if needles:
				# A fan of seven narrow blades.
				for blade in 7:
					var way := Vector2.from_angle(spin + (blade - 3) * 0.42)
					var wide := way.orthogonal() * reach * 0.24
					outline.append_array([wide, -wide, way * reach * (3.3 - absf(blade - 3) * 0.3)])
			else:
				# A leaf with two pointed ends.
				for corner: Vector2 in [Vector2(-1.55, 0.0), Vector2(-0.6, 0.66), Vector2(0.55, 0.62), Vector2(1.55, 0.0), Vector2(0.55, -0.62), Vector2(-0.6, -0.66)]:
					outline.append(corner.rotated(spin) * reach * 0.9)
			for corner in outline:
				tool.set_normal(out)
				tool.set_color(color)
				tool.set_custom(0, Color(middle.x, middle.y, middle.z, clump.w))
				tool.set_uv2(corner)
				tool.add_vertex(place)
			if needles:
				for corner in outline.size():
					tool.add_index(_corners + corner)
			else:
				for corner in 4:
					tool.add_index(_corners)
					tool.add_index(_corners + corner + 1)
					tool.add_index(_corners + corner + 2)
			_corners += outline.size()
	return tool.commit()


## The middle of the whole crown and half its height, for the light.
func _crown() -> Vector4:
	if _species == Species.SPRUCE:
		return Vector4(0.0, 3.6, 0.0, 5.0)
	var box := AABB(Vector3(_clumps[0].x, _clumps[0].y, _clumps[0].z), Vector3.ZERO)
	for clump in _clumps:
		var middle := Vector3(clump.x, clump.y, clump.z)
		box = box.expand(middle + Vector3.ONE * clump.w * 0.8).expand(middle - Vector3.ONE * clump.w * 0.8)
	var heart := box.get_center() - Vector3.UP * box.size.y * 0.12
	return Vector4(heart.x, heart.y, heart.z, box.size.y * 0.5)


func _shadow_mesh() -> ArrayMesh:
	var tool := _start_leaves()
	for clump in _clumps:
		_add_core(tool, clump, 0.84, 0.5)
	return tool.commit()


## Rows of drooping boughs with ragged edges around a solid cone. Shadows need only the cones.
## `cut_out` draws each bough with the picture of one instead.
func _spruce_mesh(only_shadow: bool, cut_out: bool = false) -> ArrayMesh:
	var tool := _start_leaves()
	var tiers := 9
	for tier in tiers:
		var share := tier / float(tiers - 1)
		var top := lerpf(2.5, 9.1, share)
		var wide := lerpf(2.15, 0.42, pow(share, 0.85))
		var drop := lerpf(1.55, 1.0, share)
		var clump := Vector4(0.0, top - drop * 0.6, 0.0, maxf(wide, 0.8))
		tool.set_uv(Vector2(-1.0, 0.0) if cut_out else Vector2.ZERO)
		_add_skirt(tool, clump, top, wide * 0.72, drop * 0.8)
		if only_shadow:
			continue
		var tone := _random.randf()
		var boughs := roundi(lerpf(12.0, 6.0, share))
		for layer in 2:
			for bough in boughs:
				var angle := (bough + layer * 0.5) * TAU / boughs + tier * 0.7 + _random.randf_range(-0.12, 0.12)
				var reach := wide * _random.randf_range(0.85, 1.12) * (1.0 - layer * 0.18)
				(_add_drawn_bough if cut_out else _add_bough).call(tool, clump, top + layer * 0.16, Vector3(cos(angle), 0.0, sin(angle)), reach, drop, reach * PI / boughs * 1.25, tone)
	return tool.commit()


func _add_skirt(tool: SurfaceTool, clump: Vector4, top: float, wide: float, drop: float) -> void:
	for side in 12:
		var a := Vector3(cos(side * TAU / 12.0), 0.0, sin(side * TAU / 12.0))
		var b := Vector3(cos((side + 1) * TAU / 12.0), 0.0, sin((side + 1) * TAU / 12.0))
		for point: Vector3 in [Vector3.UP * top, a * wide + Vector3.UP * (top - drop), b * wide + Vector3.UP * (top - drop)]:
			_add_corner(tool, clump, point, (a + b + Vector3.UP * 0.5).normalized(), Color(0.5, 0.5, 0.0, 0.5))


## One bough: it hangs down from the trunk, lifts a little at its tip, and has teeth along both edges.
func _add_bough(tool: SurfaceTool, clump: Vector4, top: float, out: Vector3, reach: float, drop: float, half: float, tone: float) -> void:
	var steps := 8
	var across := out.cross(Vector3.UP)
	var normal := (out + Vector3.UP * 0.55).normalized()
	var color := Color(_random.randf(), tone, _random.randf_range(0.45, 1.0), _random.randf())
	var spine: Array[Vector3] = []
	var edge: Array[Vector3] = []
	for step in steps + 1:
		var share := step / float(steps)
		spine.append(out * reach * share + Vector3.UP * (top - drop * (1.35 * share - 0.35 * share * share * share)))
		var full := sin(minf(share * 1.25 + 0.12, 1.0) * PI * 0.5) * (1.0 - share * share * 0.9)
		var wide := half * full * (1.0 if step % 2 == 1 else 0.6) if step < steps else 0.0
		edge.append(across * wide + (out * 0.07 - Vector3.UP * 0.16) * (wide / maxf(half, 0.01)))
	for step in steps:
		for side: float in [-1.0, 1.0]:
			var near_edge := spine[step] + edge[step] if side > 0.0 else spine[step] + _mirrored(edge[step], across)
			var far_edge := spine[step + 1] + edge[step + 1] if side > 0.0 else spine[step + 1] + _mirrored(edge[step + 1], across)
			for point: Vector3 in [spine[step], near_edge, spine[step + 1], near_edge, far_edge, spine[step + 1]]:
				_add_corner(tool, clump, point, normal, color)


## The same bough with its twigs and needles cut out of the picture.
func _add_drawn_bough(tool: SurfaceTool, clump: Vector4, top: float, out: Vector3, reach: float, drop: float, half: float, tone: float) -> void:
	var steps := 5
	var across := out.cross(Vector3.UP)
	var normal := (out + Vector3.UP * 0.55).normalized()
	var color := Color(_random.randf(), tone, _random.randf_range(0.45, 1.0), _random.randf())
	var picture := SPRAY_AT[Species.SPRUCE]
	for step in steps:
		for side: float in [-1.0, 1.0]:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var share := (step + corner.y) / steps
				var spine := out * reach * 1.1 * share + Vector3.UP * (top - drop * (1.35 * share - 0.35 * share * share * share))
				var edge := (across * side + (out * 0.07 - Vector3.UP * 0.2)) * half * 1.35 * corner.x
				tool.set_uv(picture + Vector2(0.25 + corner.x * side * 0.245, 0.495 - share * 0.49))
				_add_corner(tool, clump, spine + edge, normal, color)


func _mirrored(offset: Vector3, across: Vector3) -> Vector3:
	return offset - across * offset.dot(across) * 2.0


func _add_corner(tool: SurfaceTool, clump: Vector4, point: Vector3, normal: Vector3, color: Color) -> void:
	tool.set_normal(normal)
	tool.set_color(color)
	tool.set_custom(0, Color(clump.x, clump.y, clump.z, clump.w))
	tool.set_uv2(Vector2.ZERO)
	tool.add_vertex(point)


func _start_leaves() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	_corners = 0
	return tool


## The solid inside of a clump.
func _add_core(tool: SurfaceTool, clump: Vector4, share: float, tone: float, open: float = 0.75) -> void:
	var middle := Vector3(clump.x, clump.y, clump.z)
	var rows := 7 # Leaves hide most of it, so it need not be perfectly round.
	var columns := 12
	for row in rows + 1:
		for column in columns + 1:
			var out := Vector3.UP.rotated(Vector3.RIGHT, row * PI / rows).rotated(Vector3.UP, column % columns * TAU / columns)
			tool.set_normal(out)
			tool.set_color(Color(0.5, tone, open, 0.5))
			tool.set_custom(0, Color(middle.x, middle.y, middle.z, clump.w))
			tool.set_uv2(Vector2.ZERO)
			tool.add_vertex(middle + _swell(out, clump) * share)
	for row in rows:
		for column in columns:
			var a := _corners + row * (columns + 1) + column
			for corner: int in [a, a + 1, a + columns + 1, a + 1, a + columns + 2, a + columns + 1]:
				tool.add_index(corner)
	_corners += (rows + 1) * (columns + 1)


## A clump is a ball, a little flat below and lumpy.
func _swell(out: Vector3, clump: Vector4) -> Vector3:
	var lump := sin(out.x * 4.0 + clump.x * 3.0) * sin(out.y * 3.6 + clump.y) * sin(out.z * 4.2 + clump.z * 2.0)
	return out * Vector3(1.0, 0.84 if out.y > 0.0 else 0.66, 1.0) * clump.w * (1.0 + lump * 0.16)


func _is_buried(place: Vector3, but: int) -> bool:
	for index in _clumps.size():
		var other := _clumps[index]
		if index != but and place.distance_to(Vector3(other.x, other.y, other.z)) < other.w * 0.62:
			return true
	return false


## 1 out in the open, less where another clump sits close above.
func _openness(place: Vector3, but: int) -> float:
	var open := 1.0
	for index in _clumps.size():
		if index == but:
			continue
		var other := _clumps[index]
		var way := Vector3(other.x, other.y, other.z) - place
		if way.y > 0.0:
			open -= 0.6 * smoothstep(other.w * 1.7, other.w * 0.8, way.length())
	return maxf(open, 0.0)
