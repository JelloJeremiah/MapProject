class_name Timber
## Beams, boards and poles whose every side knows its own size, so shaders/timber.gdshaderinc can crack the wood, draw
## rings on its cut ends and wear its corners. Use it for anything made from a tree, instead of a plain box or cylinder.
## It also sees to it that wood is never all one brown: `kind` picks the tree, and no two pieces are quite the same.

## Pine, oak, chestnut, silvered by the weather, walnut, honey-colored larch.
const KINDS: Array[Color] = [Color("bd9463"), Color("a07c54"), Color("8f5f40"), Color("a38f70"), Color("765841"), Color("b07f49")]
const ROUND: float = 4000.0 # Added to a width to say that the piece is round. Wider flat pieces than this do not exist.


## Call once on a tool, before its first corner.
static func prepare(tool: SurfaceTool) -> void:
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	tool.set_custom(0, Color(0.0, 0.0, 0.0, 0.0))


## A number from 0 to 1 told from a place, so that every player sees the same wood.
static func number_at(place: Vector3) -> float:
	return fposmod(place.dot(Vector3(12.9898, 78.233, 37.719)), 1.0)


## The wood that a whole house, door or fence is made of. Keeps a hint of the color asked for.
## Painted things (green, blue or gray) keep their paint.
static func kind(color: Color, number: float) -> Color:
	if color.s < 0.12 or (color.h > 0.15 and color.h < 0.97):
		return color
	return color.lerp(KINDS[int(fposmod(number * 7.13, 1.0) * KINDS.size())], 0.75)


## One piece among others: lighter or darker, warmer or grayer. Now and then a newer one has been put in.
static func vary(color: Color, number: float) -> Color:
	var light := lerpf(0.8, 1.22, fposmod(number * 7.31, 1.0)) * (1.3 if fposmod(number * 29.17, 1.0) < 0.12 else 1.0)
	var warm := lerpf(-0.07, 0.07, fposmod(number * 13.73, 1.0))
	return Color(color.r * light * (1.0 + warm), color.g * light, color.b * light * (1.0 - warm), color.a)


## Adds one sawn piece. `grain` is its own axis that the wood grew along: 0, 1 or 2, or -1 for the longest.
## `corners` are its eight corners if it is not a perfect box, numbered by x, then y, then z.
static func add(tool: SurfaceTool, place: Transform3D, size: Vector3, color: Color, grain: int = -1, corners: PackedVector3Array = []) -> void:
	if grain < 0:
		grain = size.max_axis_index()
	var own := fposmod(number_at(place.origin) + size.dot(Vector3(3.1, 5.7, 9.2)), 1.0)
	tool.set_color(vary(color.srgb_to_linear(), own))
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
			var width := minf(floorf(size[two] * 500.0), ROUND - 1.0) + fposmod(own + axis * 0.31 + side * 0.13, 1.0) * 0.98 + 0.01
			for corner: Vector3 in [out - a - b, out + a + b, out + a - b, out - a - b, out - a + b, out + a + b]:
				var at := corner * size * 0.5
				tool.set_custom(0, Color(at[one], at[two], length, width))
				if not corners.is_empty():
					at = corners[(1 if corner.x > 0.0 else 0) + (2 if corner.y > 0.0 else 0) + (4 if corner.z > 0.0 else 0)]
				tool.add_vertex(place * at)
	tool.set_custom(0, Color(0.0, 0.0, 0.0, 0.0)) # What comes next may not be timber.


## A round pole, post, leg or log between two points. `top` is its radius at the far end, if that is different.
static func add_pole(tool: SurfaceTool, from: Vector3, to: Vector3, radius: float, color: Color, sides: int = 8, top: float = -1.0) -> void:
	var end := radius if top < 0.0 else top
	var length := from.distance_to(to)
	var along := (to - from) / maxf(length, 0.0001)
	var a := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := along.cross(a)
	var own := number_at(from + to)
	tool.set_color(vary(color.srgb_to_linear(), own))
	own = own * 0.98 + 0.01
	var around := TAU * maxf(radius, end)
	var skin := minf(floorf(around * 500.0), 3999.0) + ROUND + own
	for side in sides:
		var share := side / float(sides)
		var next := (side + 1) / float(sides)
		var one := a * cos(share * TAU) + b * sin(share * TAU)
		var two := a * cos(next * TAU) + b * sin(next * TAU)
		for corner: Array in [[one, 0, share], [two, 1, next], [two, 0, next], [one, 0, share], [one, 1, share], [two, 1, next]]:
			tool.set_normal(corner[0])
			tool.set_custom(0, Color((corner[1] - 0.5) * length, (corner[2] - 0.5) * around, length * 0.5, skin))
			tool.add_vertex((to + corner[0] * end) if corner[1] == 1 else (from + corner[0] * radius))
		for cap in 2: # The two cut ends.
			var wide := end if cap == 1 else radius
			tool.set_normal(along if cap == 1 else -along)
			for corner: Vector2 in ([Vector2.ZERO, Vector2.from_angle(next * TAU), Vector2.from_angle(share * TAU)] if cap == 1
					else [Vector2.ZERO, Vector2.from_angle(share * TAU), Vector2.from_angle(next * TAU)]):
				tool.set_custom(0, Color(corner.x * wide, corner.y * wide, -maxf(wide, 0.001), minf(floorf(wide * 1000.0), 3999.0) + ROUND + own))
				tool.add_vertex((to if cap == 1 else from) + (a * corner.x + b * corner.y) * wide)
	tool.set_custom(0, Color(0.0, 0.0, 0.0, 0.0))


## A flat thing nailed together from boards: a door, a shutter, the top of a table. `grain` is the axis the boards
## run along and `across` the one they lie side by side on.
static func add_boards(tool: SurfaceTool, place: Transform3D, size: Vector3, color: Color, grain: int, across: int) -> void:
	var own := number_at(place.origin)
	var count := maxi(roundi(size[across] / lerpf(0.14, 0.2, own)), 2)
	var thin := 3 - grain - across
	var back := size # Closes the gaps between the boards.
	back[thin] *= 0.4
	back[across] -= 0.01
	back[grain] -= 0.01
	add(tool, place, back, color.darkened(0.6), grain)
	var edge := -size[across] * 0.5
	for index in count:
		var share := 1.0 + 0.25 * (number_at(place.origin + Vector3(index * 0.37, 0.0, 0.0)) - 0.5)
		var next := size[across] * 0.5 if index == count - 1 else -size[across] * 0.5 + size[across] * (index + share) / count
		var board := size
		board[across] = next - edge - 0.005
		var at := Vector3.ZERO
		at[across] = (edge + next) * 0.5
		at[thin] = (index % 2) * 0.002
		add(tool, place.translated_local(at), board, color, grain)
		edge = next


## One piece as a mesh of its own, for things made of only a few.
static func mesh(size: Vector3, grain: int = -1, color: Color = Color.WHITE) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	prepare(tool)
	add(tool, Transform3D.IDENTITY, size, color, grain)
	return tool.commit()


## An upright pole as a mesh of its own, with its middle at zero.
static func pole(top: float, bottom: float, height: float, sides: int = 8) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	prepare(tool)
	add_pole(tool, Vector3.DOWN * height * 0.5, Vector3.UP * height * 0.5, bottom, Color.WHITE, sides, top)
	return tool.commit()
