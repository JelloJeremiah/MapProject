class_name DieIcon
extends Control
## A die drawn flat: black with a gold edge, and a number or its name inside.

const BLACK := Color("121015")
const GOLD := Color("f0bd58")
const DIM := Color("9a7a3c")

var sides: int = 20
var words: String = ""
var words_size: int = 20
var bright: bool = true:
	set(value):
		bright = value
		queue_redraw()


static func of(die_sides: int, text: String, width: float, text_size: int) -> DieIcon:
	var made := DieIcon.new()
	made.sides = die_sides
	made.words = text
	made.words_size = text_size
	made.custom_minimum_size = Vector2(width, width)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


func _draw() -> void:
	var middle := size * 0.5
	var far := minf(size.x, size.y) * 0.5 - 2.0
	var outline := _outline()
	var points := PackedVector2Array()
	for point in outline:
		points.append(middle + point * far)
	var gold := GOLD if bright else DIM
	draw_colored_polygon(points, BLACK)
	points.append(points[0])
	# The edges between its faces, faint.
	var faint := Color(gold, 0.35)
	for line in _creases():
		draw_line(middle + line[0] * far, middle + line[1] * far, faint, 1.0, true)
	draw_polyline(points, gold, maxf(far * 0.06, 1.6), true)
	var font := get_theme_default_font()
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size)
	var spot := middle + Vector2(-wide.x * 0.5, words_size * 0.36 + (far * 0.16 if sides == 4 else 0.0))
	draw_string_outline(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size, 6, BLACK)
	draw_string(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size, gold)


func _outline() -> PackedVector2Array:
	match sides:
		2:
			return _ring(32, 0.0, 0.94)
		4:
			return PackedVector2Array([Vector2(0.0, -0.92), Vector2(0.98, 0.76), Vector2(-0.98, 0.76)])
		6:
			return PackedVector2Array([Vector2(-0.80, -0.80), Vector2(0.80, -0.80), Vector2(0.80, 0.80), Vector2(-0.80, 0.80)])
		8:
			return PackedVector2Array([Vector2(0.0, -1.0), Vector2(0.90, 0.0), Vector2(0.0, 1.0), Vector2(-0.90, 0.0)])
		10, 100:
			return PackedVector2Array([Vector2(0.0, -0.95), Vector2(0.98, -0.12), Vector2(0.98, 0.16), Vector2(0.0, 0.95), Vector2(-0.98, 0.16), Vector2(-0.98, -0.12)])
		12:
			return _ring(10, -PI / 2.0, 0.98)
	return _ring(6, -PI / 2.0, 1.0)


func _creases() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	if sides == 20:
		var outer := _ring(6, -PI / 2.0, 1.0)
		var inner := _ring(3, -PI / 2.0, 0.62)
		for index in 3:
			lines.append(PackedVector2Array([inner[index], inner[(index + 1) % 3]]))
			for step: int in [-1, 0, 1]:
				lines.append(PackedVector2Array([inner[index], outer[posmod(index * 2 + step, 6)]]))
	elif sides == 12:
		var outer := _ring(10, -PI / 2.0, 0.98)
		var inner := _ring(5, -PI / 2.0, 0.64)
		for index in 5:
			lines.append(PackedVector2Array([inner[index], inner[(index + 1) % 5]]))
			lines.append(PackedVector2Array([inner[index], outer[index * 2]]))
	elif sides == 10 or sides == 100:
		for x: float in [-0.56, 0.56]:
			lines.append(PackedVector2Array([Vector2(0.0, -0.95), Vector2(x, 0.24)]))
			lines.append(PackedVector2Array([Vector2(x, 0.24), Vector2(0.0, 0.50)]))
			lines.append(PackedVector2Array([Vector2(x, 0.24), Vector2(signf(x) * 0.98, 0.16)]))
		lines.append(PackedVector2Array([Vector2(0.0, 0.50), Vector2(0.0, 0.95)]))
	return lines


func _ring(count: int, start: float, far: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in count:
		points.append(Vector2.from_angle(start + index * TAU / count) * far)
	return points
