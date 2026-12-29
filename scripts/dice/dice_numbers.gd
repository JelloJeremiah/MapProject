class_name DiceNumbers
extends Control
## The result of every die, rising out of it in a small beam of light once it lies still.
## Drawn on the screen and not in the world, so the numbers stay sharp and nothing stands in front of them.

const GOLD := Color("ffdc8c")
const SECRET := Color("d9c4ff")
const EDGE := Color(0.08, 0.05, 0.1)
## Seconds a number takes to rise.
const RISE: float = 0.4
## Seconds a number takes to fade, when the dice go.
const FADE: float = 0.5
const SMALLEST: float = 34.0
const LARGEST: float = 68.0

var dice: DiceTable
## Shows the total. No number goes behind it.
var panel: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or dice == null or not dice.visible:
		return
	var screen := get_viewport_rect().size
	var font := get_theme_default_font()
	var taken: Array[Rect2] = []
	if panel != null and panel.is_visible_in_tree():
		taken.append(panel.get_global_rect().grow(4.0))
	var all := dice.shown()
	for one in all:
		var time: float = one["time"]
		var places: Array = one["places"]
		if time <= 0.0 or places.any(func(place: Vector3) -> bool: return eye.is_position_behind(place)):
			continue
		var feet: Array = places.map(func(place: Vector3) -> Vector2: return eye.unproject_position(place))
		var foot := Vector2.ZERO
		for each: Vector2 in feet:
			foot += each / feet.size()
		var first: Vector3 = places[0]
		var wide := (feet[0] as Vector2).distance_to(eye.unproject_position(first + eye.global_basis.x * dice.size()))
		var risen := clampf(time / RISE, 0.0, 1.0)
		var grown := 1.0 + 2.2 * pow(risen - 1.0, 3.0) + 1.2 * pow(risen - 1.0, 2.0) # A little too far, and back.
		var alpha := clampf(risen * 3.0, 0.0, 1.0) * (1.0 - clampf((time - DiceTable.STAY) / FADE, 0.0, 1.0))
		var full := clampf(wide * 1.7, SMALLEST, LARGEST) * lerpf(1.0, 0.72, clampf((all.size() - 3) / 6.0, 0.0, 1.0))
		var words := str(one["result"])
		# Where it ends up is found for its full size, so nothing jumps about while it grows.
		var most := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(full))
		var room := Rect2(foot - Vector2(most.x * 0.5 + 4.0, wide * 1.2 + full), Vector2(most.x + 8.0, full * 0.84))
		if Rect2(Vector2.ZERO, screen).has_point(foot): # A die that can be seen keeps its whole number on the screen.
			room.position = room.position.clamp(Vector2.ONE * 6.0, screen - room.size - Vector2.ONE * 6.0)
		room = _free_near(room, taken)
		taken.append(room)
		var letters := maxi(int(full * lerpf(0.35, 1.0, grown)), 1)
		var long := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)
		var middle := foot.lerp(room.get_center(), grown)
		var color := SECRET if dice.is_secret else GOLD
		for each: Vector2 in feet:
			var narrow := wide * 0.3
			var broad := maxf(long.x * 0.6, narrow)
			var bright := Color(color, 0.5 * alpha)
			var gone := Color(color, 0.0)
			draw_polygon([each + Vector2(-narrow, 0.0), middle + Vector2(-broad, 0.0), middle + Vector2(broad, 0.0), each + Vector2(narrow, 0.0)], [bright, gone, gone, bright])
		var spot := middle + Vector2(-long.x * 0.5, letters * 0.36)
		draw_string_outline(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 12, Color(EDGE, 0.9 * alpha))
		draw_string(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(color.lerp(Color.WHITE, 1.0 - risen), alpha))


## The closest place where a number covers no other: beside its own, or a little higher.
func _free_near(room: Rect2, taken: Array[Rect2]) -> Rect2:
	var best := room
	var least := INF
	for up in 5:
		for aside in range(-6, 7):
			var moved := Rect2(room.position + Vector2(aside * 0.34, -up * 0.52) * room.size.y, room.size)
			var far := moved.position.distance_to(room.position)
			if far < least and not taken.any(func(rect: Rect2) -> bool: return rect.intersects(moved)):
				best = moved
				least = far
	return best
