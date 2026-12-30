class_name GraphicTree
extends StaticBody3D
## A tree in the simple, graphic style: a trunk that flares at the foot, curves and forks, and clear balls of
## leaves with sky between them. The same seed always grows the same tree. This first species is a spreading oak.

const LEAVES: Shader = preload("res://shaders/graphic_leaves.gdshader")
const BARK: Shader = preload("res://shaders/graphic_bark.gdshader")
## Single leaves on each square metre of a clump.
const LEAVES_PER_METRE: float = 19.0
const TRUNK_SIDES: int = 12

## The four tones of the leaves, from full sun to deepest shade. The sky tints the shade blue, so greens here end up teal.
@export var bright_leaf: Color = Color("a9c94e")
@export var middle_leaf: Color = Color("5f9a3e")
@export var shade_leaf: Color = Color("8cbc62")
@export var deep_leaf: Color = Color("5c9858")
@export var bright_bark: Color = Color("a9785a")
@export var middle_bark: Color = Color("825843")
@export var shade_bark: Color = Color("8a6458")

var _random := RandomNumberGenerator.new()
var _wood := SurfaceTool.new()
var _clumps: Array[Vector4] = [] # Middle and size.


## Grows the tree with its foot at the origin, about 8 metres tall at size 1.
func grow(tree_seed: int, size: float = 1.0) -> void:
	_random.seed = tree_seed
	_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_grow_wood()
	_wood.index()
	var holder := Node3D.new()
	holder.name = "Tree"
	holder.scale = Vector3.ONE * size
	add_child(holder)
	PaintKit.add_mesh(holder, _wood.commit(), PaintKit.bare_material(BARK, {
		&"bright_color": bright_bark, &"middle_color": middle_bark, &"shade_color": shade_bark, &"noise": PaintKit.NOISE}))
	var look := PaintKit.bare_material(LEAVES, {
		&"bright_color": bright_leaf, &"middle_color": middle_leaf, &"shade_color": shade_leaf, &"deep_color": deep_leaf,
		&"noise": PaintKit.NOISE, &"see_through": 0.3, &"middle_from": -0.08})
	PaintKit.add_mesh(holder, _leaf_mesh(), look).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Shadows come from slightly smaller, plain balls, so leaves never speckle each other with shade.
	PaintKit.add_mesh(holder, _shadow_mesh(), look).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var shape := CylinderShape3D.new()
	shape.radius = 0.42 * size
	shape.height = 3.0 * size
	PaintKit.add_shape(self, shape, Transform3D(Basis(), Vector3.UP * 1.4 * size))


# --- Wood ---

func _grow_wood() -> void:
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


func _ball(middle: Vector3, size: float) -> Vector4:
	return Vector4(middle.x, middle.y, middle.z, size * _random.randf_range(0.92, 1.08))


func _on_curve(from: Vector3, bend: Vector3, to: Vector3, share: float) -> Vector3:
	return from.lerp(bend, share).lerp(bend.lerp(to, share), share)


## A curved, tapering piece of wood. The trunk (`flares`) spreads into roots at its foot.
func _limb(from: Vector3, bend: Vector3, to: Vector3, thick: float, thin: float, flares: bool = false) -> void:
	var rings := 12 if flares else 7
	var sides := TRUNK_SIDES if flares else 8
	var roots := _random.randf() * TAU
	var side := Vector3.RIGHT
	var tool_from: Array[PackedVector3Array] = []
	var length := from.distance_to(to)
	for ring in rings + 1:
		var share := ring / float(rings)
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
				_wood.set_uv(Vector2(c / float(sides), stretch + r / float(rings) * length))
				_wood.set_color(Color(1.0 - smoothstep(2.6, 4.6, tool_from[r][c].y), 0.0, 0.0))
				_wood.add_vertex(tool_from[r][c])


# --- Leaves ---

func _leaf_mesh() -> ArrayMesh:
	var tool := _start_leaves()
	for index in _clumps.size():
		var clump := _clumps[index]
		var middle := Vector3(clump.x, clump.y, clump.z)
		var tone := _random.randf()
		_add_core(tool, clump, 0.93, tone)
		var count := int(LEAVES_PER_METRE * 4.0 * PI * clump.w * clump.w * 0.9)
		for leaf in count:
			# Evenly spread over the ball, with a little disorder.
			var height := 1.0 - 2.0 * (leaf + 0.5) / count
			var angle := leaf * 2.39996 + _random.randf_range(-0.35, 0.35)
			var flat := sqrt(1.0 - height * height)
			var out := Vector3(cos(angle) * flat, height, sin(angle) * flat)
			var place := middle + _swell(out, clump) * _random.randf_range(0.93, 1.05)
			if _is_buried(place, index):
				continue
			var reach := _random.randf_range(0.085, 0.17) * lerpf(0.8, 1.1, clump.w / 1.5)
			var color := Color(_random.randf(), tone, _openness(place, index), _random.randf())
			var spin := _random.randf() * TAU
			var first := -1
			for corner in 6:
				tool.set_normal(out)
				tool.set_color(color)
				tool.set_custom(0, Color(middle.x, middle.y, middle.z, clump.w))
				tool.set_uv2(Vector2.from_angle(spin + corner * TAU / 6.0) * reach)
				tool.add_vertex(place)
			first = _corners
			for corner in 4:
				tool.add_index(first)
				tool.add_index(first + corner + 1)
				tool.add_index(first + corner + 2)
			_corners += 6
	return tool.commit()


func _shadow_mesh() -> ArrayMesh:
	var tool := _start_leaves()
	for clump in _clumps:
		_add_core(tool, clump, 0.84, 0.5)
	return tool.commit()


var _corners: int = 0


func _start_leaves() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	_corners = 0
	return tool


## The solid inside of a clump.
func _add_core(tool: SurfaceTool, clump: Vector4, share: float, tone: float) -> void:
	var middle := Vector3(clump.x, clump.y, clump.z)
	var rows := 9
	var columns := 16
	for row in rows + 1:
		for column in columns + 1:
			var out := Vector3.UP.rotated(Vector3.RIGHT, row * PI / rows).rotated(Vector3.UP, column % columns * TAU / columns)
			tool.set_normal(out)
			tool.set_color(Color(0.5, tone, 0.75, 0.5))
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
