class_name ElementRow
extends Control
## The eight elements at the lower edge of the screen while a gun is out, drawn as small signs. The chosen one is larger and lit.

const STEP: float = 46.0
const SMALL: float = 11.0
const LARGE: float = 17.0
const INK := Color(0.07, 0.06, 0.10)
const PAPER := Color(0.97, 0.94, 0.87)

## Whether a gun is out.
var shown: bool = false
var chosen: int = 0

var _there: float = 0.0
var _fresh: float = 0.0 # 1 right after choosing.
var _sizes := PackedFloat32Array()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sizes.resize(ShotElement.ORDER.size())


func choose(index: int) -> void:
	if index != chosen:
		_fresh = 1.6
	chosen = index


func _process(delta: float) -> void:
	var goal := 1.0 if shown else 0.0
	if _there == 0.0 and goal == 0.0:
		return
	_there = move_toward(_there, goal, delta / 0.25)
	_fresh = maxf(_fresh - delta, 0.0)
	for index in _sizes.size():
		_sizes[index] = lerpf(_sizes[index], 1.0 if index == chosen else 0.0, 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _draw() -> void:
	if _there <= 0.01:
		return
	var elements := ShotElement.all()
	var middle := Vector2(size.x * 0.5, size.y - 54.0 + 20.0 * (1.0 - _there))
	var font := get_theme_default_font()
	for index in elements.size():
		var big := _sizes[index]
		var at := middle + Vector2((index - (elements.size() - 1) * 0.5) * STEP, -4.0 * big)
		var radius := lerpf(SMALL, LARGE, big)
		var fade := _there * lerpf(0.55, 1.0, big)
		var color := elements[index].color
		draw_circle(at, radius + 5.0, Color(INK, 0.62 * fade), true, -1.0, true)
		if big > 0.02:
			draw_arc(at, radius + 5.0, 0.0, TAU, 48, Color(color, fade * big), 2.2, true)
		_sign(ShotElement.ORDER[index], at, radius * 0.78, Color(PAPER.lerp(color, 0.55 + 0.25 * big), fade))
		if big > 0.5 or _fresh > 0.0:
			_title(font, elements[index].title if index == chosen else str(index + 1), at + Vector2(0.0, radius + 21.0), Color(PAPER, fade))


func _title(font: Font, words: String, at: Vector2, color: Color) -> void:
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14).x
	draw_string_outline(font, at - Vector2(wide * 0.5, 0.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, 4, Color(INK, color.a * 0.7))
	draw_string(font, at - Vector2(wide * 0.5, 0.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, color)


func _shape(points: Array[Vector2], at: Vector2, r: float, color: Color) -> void:
	var placed := PackedVector2Array()
	for point in points:
		placed.append(at + point * r)
	draw_colored_polygon(placed, color)
	placed.append(placed[0])
	draw_polyline(placed, color, 1.0, true)


func _sign(key: String, at: Vector2, r: float, color: Color) -> void:
	var thin := maxf(r * 0.17, 1.4)
	match key:
		"fire":
			_shape([Vector2(0.05, -1.05), Vector2(0.35, -0.45), Vector2(0.62, -0.62), Vector2(0.78, 0.15), Vector2(0.5, 0.78), Vector2(0.0, 1.0), Vector2(-0.5, 0.78), Vector2(-0.78, 0.15), Vector2(-0.45, -0.3), Vector2(-0.2, -0.15)], at, r, color)
			_shape([Vector2(0.02, 0.0), Vector2(0.32, 0.5), Vector2(0.0, 0.82), Vector2(-0.32, 0.5)], at, r, Color(INK, color.a * 0.8))
		"earth":
			_shape([Vector2(-1.0, 0.8), Vector2(-0.3, -0.55), Vector2(0.05, 0.05), Vector2(0.35, -0.95), Vector2(1.0, 0.8)], at, r, color)
		"ice":
			for spoke in 6:
				var way := Vector2.UP.rotated(spoke * PI / 3.0)
				draw_line(at, at + way * r, color, thin, true)
				for side: float in [-0.7, 0.7]:
					draw_line(at + way * r * 0.55, at + way * r * 0.55 + way.rotated(side) * r * 0.36, color, thin * 0.8, true)
		"air":
			for line in 3:
				var high := (line - 1) * 0.55
				var far: float = [0.45, 0.8, 0.3][line]
				draw_line(at + Vector2(-0.95, high) * r, at + Vector2(far - 0.1, high) * r, color, thin, true)
				draw_arc(at + Vector2(far - 0.1, high - 0.22 if line < 2 else high + 0.22) * r, 0.22 * r, -PI * 0.9 if line < 2 else -PI * 0.5, PI * 0.5 if line < 2 else PI * 0.9, 14, color, thin, true)
		"lightning":
			_shape([Vector2(0.35, -1.05), Vector2(-0.6, 0.15), Vector2(-0.05, 0.15), Vector2(-0.35, 1.05), Vector2(0.62, -0.25), Vector2(0.08, -0.25)], at, r, color)
		"light":
			draw_circle(at, r * 0.42, color, true, -1.0, true)
			for ray in 8:
				var way := Vector2.UP.rotated(ray * PI / 4.0)
				draw_line(at + way * r * 0.62, at + way * r * (1.05 if ray % 2 == 0 else 0.88), color, thin, true)
		"dark":
			var moon: Array[Vector2] = []
			for step in 15:
				moon.append(Vector2.from_angle(lerpf(-2.35, 2.35, step / 14.0) + PI) * 0.95)
			for step in 11:
				moon.append(Vector2(0.38, 0.0) + Vector2.from_angle(lerpf(1.94, -1.94, step / 10.0) + PI) * 0.73)
			_shape(moon, at, r, color)
		"poison":
			var drop: Array[Vector2] = [Vector2(0.0, -1.05)]
			for step in 13:
				drop.append(Vector2(0.0, 0.32) + Vector2.from_angle(lerpf(-0.45, PI + 0.45, step / 12.0)) * 0.66)
			_shape(drop, at, r, color)
			draw_circle(at + Vector2(-0.2, 0.28) * r, r * 0.17, Color(INK, color.a * 0.8), true, -1.0, true)
			draw_circle(at + Vector2(0.24, 0.5) * r, r * 0.12, Color(INK, color.a * 0.8), true, -1.0, true)
