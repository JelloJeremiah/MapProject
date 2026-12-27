class_name WakingShapes
extends RefCounted
## Collects smooth, grown shapes, such as tubes and lumps, into one mesh.
## Tubes carry what flesh.gdshader needs: UV is around and along, UV2 is length in thicknesses and metres.

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _lengths := PackedVector2Array()
var _indices := PackedInt32Array()


## Rounds off a rough path. `rough` holds a place in x, y, z and a thickness in w.
static func smooth(rough: PackedVector4Array, steps: int) -> PackedVector4Array:
	var result := PackedVector4Array()
	var last := rough.size() - 1
	for index in last:
		for step in steps:
			result.append(rough[index].cubic_interpolate(
				rough[index + 1], rough[maxi(index - 1, 0)], rough[mini(index + 2, last)], step / float(steps)))
	result.append(rough[last])
	return result


## A tube through every place in `path`, with rounded-off ends.
func tube(path: PackedVector4Array, sides: int, color: Color = Color.WHITE, facing: Vector3 = Vector3.UP) -> void:
	var tint := color.srgb_to_linear()
	var side := Vector3.ZERO
	var metres := 0.0
	var thicknesses := 0.0
	var count := path.size()
	for index in count:
		var here := _place(path[index])
		var ahead := (_place(path[mini(index + 1, count - 1)]) - _place(path[maxi(index - 1, 0)])).normalized()
		if index == 0:
			side = facing if absf(facing.dot(ahead)) < 0.95 else Vector3.RIGHT
		else:
			var gone := here.distance_to(_place(path[index - 1]))
			metres += gone
			thicknesses += gone / maxf(path[index].w, 0.02)
		side = (side - ahead * side.dot(ahead)).normalized()
		_ring(here, side, ahead.cross(side), path[index].w, sides, tint, index / float(count - 1), Vector2(thicknesses, metres), index > 0)
	# Close both ends with a point.
	for end: int in [0, count - 1]:
		var way := (_place(path[end]) - _place(path[1 if end == 0 else count - 2])).normalized()
		var first := _points.size() - (count - end) * (sides + 1) - (0 if end == 0 else 1)
		_add(_place(path[end]) + way * path[end].w * 0.6, way, tint, Vector2(0.0, end / float(count - 1)), Vector2(thicknesses if end > 0 else 0.0, metres if end > 0 else 0.0))
		var tip := _points.size() - 1
		for step in sides:
			_indices.append_array([first + step, first + step + 1, tip] if end == 0 else [first + step + 1, first + step, tip])


## A rounded lump, uneven by `rough` metres.
func lump(middle: Vector3, size: Vector3, rough: float, noise: FastNoiseLite, detail: int = 24, color: Color = Color.WHITE, turn: Basis = Basis.IDENTITY) -> void:
	var tint := color.srgb_to_linear()
	var first := _points.size()
	var sides := detail * 2
	for row in detail + 1:
		var down := PI * row / detail
		for step in sides + 1:
			var around := TAU * (step % sides) / sides
			var way := Vector3(sin(down) * cos(around), cos(down), sin(down) * sin(around))
			var bump := noise.get_noise_3dv(way * size) * rough if noise != null else 0.0
			_add(middle + turn * (way * (size + Vector3.ONE * bump)), Vector3.ZERO, tint, Vector2(step / float(sides), row / float(detail)), Vector2.ZERO)
	var gathered := PackedVector3Array()
	gathered.resize((detail + 1) * (sides + 1))
	for row in detail:
		for step in sides:
			var a := row * (sides + 1) + step
			var c := a + sides + 1
			for three: Array in [[a, c, a + 1], [a + 1, c, c + 1]]:
				var face := (_points[first + three[2]] - _points[first + three[0]]).cross(_points[first + three[1]] - _points[first + three[0]])
				for corner: int in three:
					gathered[corner] += face
					_indices.append(first + corner)
	for row in detail + 1:
		# The two edges of the seam, and all the points that meet at a pole, must agree.
		var start := row * (sides + 1)
		var both := gathered[start] + gathered[start + sides]
		gathered[start] = both
		gathered[start + sides] = both
		if row == 0 or row == detail:
			for step in sides + 1:
				gathered[start + step] = turn * (Vector3.UP if row == 0 else Vector3.DOWN)
	for index in gathered.size():
		_normals[first + index] = gathered[index].normalized()


func take_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _lengths
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_points = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	_uvs = PackedVector2Array()
	_lengths = PackedVector2Array()
	_indices = PackedInt32Array()
	return mesh


## Makes a tube solid, up to `height` metres: nobody reaches higher.
static func add_solid(body: CollisionObject3D, path: PackedVector4Array, height: float) -> void:
	for index in path.size() - 1:
		var from := _place(path[index])
		var to := _place(path[index + 1])
		if minf(from.y, to.y) > height or from.distance_to(to) < 0.01:
			continue
		var shape := CapsuleShape3D.new()
		shape.radius = (path[index].w + path[index + 1].w) * 0.5
		shape.height = from.distance_to(to) + shape.radius * 2.0
		var up := (to - from).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
		PaintKit.add_shape(body, shape, Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5))


static func _place(point: Vector4) -> Vector3:
	return Vector3(point.x, point.y, point.z)


func _ring(middle: Vector3, right: Vector3, up: Vector3, thick: float, sides: int, tint: Color, share: float, lengths: Vector2, joined: bool) -> void:
	for step in sides + 1:
		var angle := TAU * step / sides
		var way := right * cos(angle) + up * sin(angle)
		_add(middle + way * thick, way, tint, Vector2(step / float(sides), share), lengths)
		if joined and step < sides:
			var c := _points.size() - 1
			var a := c - sides - 1
			_indices.append_array([a, c, a + 1, a + 1, c, c + 1])


func _add(point: Vector3, normal: Vector3, tint: Color, uv: Vector2, lengths: Vector2) -> void:
	_points.append(point)
	_normals.append(normal)
	_colors.append(tint)
	_uvs.append(uv)
	_lengths.append(lengths)
