class_name WallFit
extends RefCounted
## Tells plaster where a building's timber, windows, corners and floors are, so it can chip, gap and gather dirt there.
## Every plastered side of a wall gets a small picture (red: metres to the nearest timber or opening, green: to the
## wall's end, blue: height above its foot, alpha: dark where rain runs down from a sill). All sit side by side in one
## picture per building, which `paint_surface.gdshaderinc` reads as `fit_map`.

const DOT: float = 0.06 # Metres per dot.
const NEAR: float = 0.5 # Metres that red and green reach. The same as FIT_NEAR in the shader.
const HIGH: float = 2.5 # Metres that blue reaches. FIT_HIGH in the shader.
const DRIP: float = 1.0 # How far down stains run.
const WIDE: int = 1024
const TALL: int = 1024 # Fixed, because corners are placed in it before the last wall is known.


## One side of a wall. `frame` stands at its lower left corner: x along it, y up, z out of it.
class WallSide:
	var frame: Transform3D
	var size: Vector2
	var dots: Vector2i
	var spot: Vector2i
	var sills: Array[Rect2] = [] # Left end, height and width.


var _sides: Array[WallSide] = []
var _things: Array[Array] = []
var _next := Vector2i(2, 0) # The first dots stay blank, for plaster nobody described.
var _row: int = 2


## Gives nothing once the picture is full (over 100 walls): those stay plain in the middle and at their edges.
func add_side(frame: Transform3D, size: Vector2) -> WallSide:
	var side := WallSide.new()
	side.frame = frame
	side.size = size
	side.dots = Vector2i((size / DOT).ceil()).clamp(Vector2i(2, 2), Vector2i(WIDE - 2, 4096))
	if _next.x + side.dots.x > WIDE:
		_next = Vector2i(0, _next.y + _row)
		_row = 0
	if _next.y + side.dots.y > TALL:
		push_warning("A building has more plaster than fits in its picture; the rest gets no wear at its edges")
		return null
	side.spot = _next
	_next.x += side.dots.x
	_row = maxi(_row, side.dots.y)
	_sides.append(side)
	return side


## Something plaster may meet: a beam, a frame, a floor.
func add_thing(place: Transform3D, plan: Vector3) -> void:
	_things.append([place, plan * 0.5])


## Where a point of a wall lies in the picture.
func uv_of(side: WallSide, point: Vector3) -> Vector2:
	var at := side.frame.affine_inverse() * point
	var share := (Vector2(at.x, at.y) / side.size).clampf(0.0, 1.0)
	return (Vector2(side.spot) + Vector2(0.5, 0.5) + share * Vector2(side.dots - Vector2i.ONE)) / Vector2(WIDE, TALL)


func blank() -> Vector2:
	return Vector2(1.0, 1.0) / Vector2(WIDE, TALL)


func is_empty() -> bool:
	return _sides.is_empty()


func make_picture() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(WIDE * TALL * 4)
	data.fill(255)
	for side in _sides:
		_draw_side(side, data)
	return ImageTexture.create_from_image(Image.create_from_data(WIDE, TALL, false, Image.FORMAT_RGBA8, data))


func _draw_side(side: WallSide, data: PackedByteArray) -> void:
	var scale := side.size / Vector2(side.dots - Vector2i.ONE)
	for y in side.dots.y:
		var at := ((side.spot.y + y) * WIDE + side.spot.x) * 4
		var up := mini(int(y * scale.y / HIGH * 255.0), 255)
		for x in side.dots.x:
			data[at + 1] = mini(int(minf(x * scale.x, side.size.x - x * scale.x) / NEAR * 255.0), 255)
			data[at + 2] = up
			at += 4
	var into := side.frame.affine_inverse()
	for thing in _things:
		var place: Transform3D = into * (thing[0] as Transform3D)
		var half: Vector3 = thing[1]
		var deep := absf(place.basis.x.z) * half.x + absf(place.basis.y.z) * half.y + absf(place.basis.z.z) * half.z
		if place.origin.z + deep < 0.005 or place.origin.z - deep > 0.03:
			continue
		# Two of its three ways lie along the wall. The third goes into it.
		var out := Vector3(place.basis.x.z, place.basis.y.z, place.basis.z.z).abs().max_axis_index()
		var one := (out + 1) % 3
		var two := (out + 2) % 3
		var a := Vector2(place.basis[one].x, place.basis[one].y).normalized()
		var b := Vector2(place.basis[two].x, place.basis[two].y).normalized()
		_draw_box(side, data, scale, Vector2(place.origin.x, place.origin.y), a, b, half[one], half[two])
	for sill in side.sills:
		var from := Vector2i(((sill.position - Vector2(0.12, DRIP)) / scale).ceil()).maxi(0)
		var to := Vector2i(((sill.position + Vector2(sill.size.x + 0.12, 0.0)) / scale).floor()).min(side.dots - Vector2i.ONE)
		for y in range(from.y, to.y + 1):
			var strong := 1.0 - (sill.position.y - y * scale.y) / DRIP
			for x in range(from.x, to.x + 1):
				var edge := minf(x * scale.x - sill.position.x + 0.12, sill.end.x + 0.12 - x * scale.x)
				# Most runs off at the two ends of the sill.
				var share := strong * clampf(edge / 0.1, 0.0, 1.0) * lerpf(1.0, 0.45, clampf((edge - 0.2) / 0.25, 0.0, 1.0))
				data[((side.spot.y + y) * WIDE + side.spot.x + x) * 4 + 3] = int((1.0 - share) * 255.0)


func _draw_box(side: WallSide, data: PackedByteArray, scale: Vector2, middle: Vector2, a: Vector2, b: Vector2, half_a: float, half_b: float) -> void:
	var reach := (a * half_a).abs() + (b * half_b).abs() + Vector2.ONE * NEAR
	var from := Vector2i(((middle - reach) / scale).ceil()).maxi(0)
	var to := Vector2i(((middle + reach) / scale).floor()).min(side.dots - Vector2i.ONE)
	for y in range(from.y, to.y + 1):
		var at := ((side.spot.y + y) * WIDE + side.spot.x + from.x) * 4
		for x in range(from.x, to.x + 1):
			var away := Vector2(x * scale.x, y * scale.y) - middle
			var past_a := maxf(absf(away.dot(a)) - half_a, 0.0)
			var past_b := maxf(absf(away.dot(b)) - half_b, 0.0)
			var far := int(sqrt(past_a * past_a + past_b * past_b) / NEAR * 255.0)
			if far < data[at]:
				data[at] = far
			at += 4
