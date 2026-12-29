class_name Timber
## Beams and boards whose every side knows its own size, so shaders/timber.gdshaderinc can crack the wood, draw rings on
## its cut ends and wear its corners. Use it for anything sawn from a tree, instead of a plain box.


## Call once on a tool, before its first corner.
static func prepare(tool: SurfaceTool) -> void:
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	tool.set_custom(0, Color(0.0, 0.0, 0.0, 0.0))


## Adds one piece. `grain` is its own axis that the wood grew along: 0, 1 or 2, or -1 for the longest.
## Color and UV are whatever the tool was last given.
static func add(tool: SurfaceTool, place: Transform3D, size: Vector3, grain: int = -1) -> void:
	if grain < 0:
		grain = size.max_axis_index()
	# Told from where it stands, so that every player sees the same cracks.
	var own := fposmod(place.origin.dot(Vector3(12.9898, 78.233, 37.719)) + size.dot(Vector3(3.1, 5.7, 9.2)), 1.0)
	var mirrored := place.basis.determinant() < 0.0
	for axis in 3:
		var one := grain if axis != grain else (axis + 1) % 3
		var two := 3 - axis - one
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var a := Vector3.ZERO
			a[(axis + 1) % 3] = 1.0
			var b := Vector3.ZERO
			b[(axis + 2) % 3] = -side if mirrored else side # Keeps every side facing outward.
			tool.set_normal((place.basis * out).normalized())
			var length := size[one] * (-0.5 if axis == grain else 0.5)
			var width := floorf(size[two] * 500.0) + fposmod(own + axis * 0.31 + side * 0.13, 1.0) * 0.98 + 0.01
			for corner: Vector3 in [out - a - b, out + a + b, out + a - b, out - a - b, out - a + b, out + a + b]:
				var at := corner * size * 0.5
				tool.set_custom(0, Color(at[one], at[two], length, width))
				tool.add_vertex(place * at)
	tool.set_custom(0, Color(0.0, 0.0, 0.0, 0.0)) # What comes next may not be timber.


## One piece as a mesh of its own, for things made of only a few.
static func mesh(size: Vector3, grain: int = -1) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	prepare(tool)
	tool.set_color(Color.WHITE)
	add(tool, Transform3D.IDENTITY, size, grain)
	return tool.commit()
