class_name NameTags
extends Control
## Names floating above the creatures. Drawn on the screen and not in the world, so they stay sharp and unpainted.

const SIZE: int = 17

var creatures: Array[Creature] = []
var picked: Array[Creature] = []
var party: Array[Player] = []
## The player chosen as a piece, if any.
var piece: Player
## Whether a fight is on, so everybody shows their HP and MP, and whether the DM is looking, who alone sees the numbers of NPCs.
var fighting: bool = false
var is_dm: bool = true
## Whoever has the turn, if turns are being taken.
var turn: Node3D
## Whether somebody guards. Turns knows.
var guards: Callable
## The box being drawn around several, on the screen.
var box := Rect2()


const BARS: Array[Color] = [Color("e5534b"), Color("4f8ff0"), Color("e0a93b")]
const BAR_BACK := Color(0.06, 0.05, 0.09, 0.85)
## Seconds a number floats up from somebody.
const POP: float = 2.2

var _pops: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## A number or word that floats up from somebody.
func pop(who: Node3D, words: String, color: Color) -> void:
	var waits := 0.0
	for one in _pops:
		if one["who"] == who:
			waits = maxf(waits, POP * 0.2 - float(one["time"]))
	_pops.append({"who": who, "words": words, "color": color, "time": -waits})


func _process(delta: float) -> void:
	for one in _pops:
		one["time"] += delta
	_pops = _pops.filter(func(one: Dictionary) -> bool: return one["time"] < POP and is_instance_valid(one["who"]))
	queue_redraw()


func _draw() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	if box.has_area():
		draw_rect(box, Color(0.45, 0.70, 1.0, 0.16))
		draw_rect(box, Color(0.75, 0.88, 1.0, 0.9), false, 2.0)
	for creature in creatures:
		if not creature.visible:
			continue
		var words := creature.title + ("  (hidden)" if creature.secret else ("  (waiting)" if creature.waiting else ""))
		_draw_name(eye, words, creature.global_position + Vector3.UP * (creature.tall + 0.25), creature.ring_color(), creature in picked, creature)
	for player in party:
		_draw_name(eye, player.model().scene_file_path.get_file().get_basename().capitalize() + ("" if fighting else "  (player)"), player.global_position + Vector3.UP * 2.05, Combat.PARTY_COLOR, player == piece, player)
	for one in _pops:
		_draw_pop(eye, one)


func _draw_name(eye: Camera3D, words: String, top: Vector3, tint: Color, is_chosen: bool, who: Node3D) -> void:
	var away := eye.global_position.distance_to(top)
	var limit := 160.0 if fighting else 90.0
	if eye.is_position_behind(top) or away > limit:
		return
	var font := get_theme_default_font()
	var size := SIZE + (4 if is_chosen else 0)
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var spot := eye.unproject_position(top) - Vector2(width * 0.5, 0.0)
	var color := tint.lerp(Color.WHITE, 0.6)
	color.a = 1.0 - smoothstep(limit * 0.67, limit, away)
	if fighting:
		spot.y = _draw_bars(eye, top, who, color.a) - 4.0
	draw_string_outline(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(0.1, 0.08, 0.15, 0.8 * color.a))
	draw_string(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	if not fighting:
		return
	var states: Array = DmScreen.sheet_of(who).statuses.duplicate()
	if guards.is_valid() and guards.call(who):
		states.push_front("guard")
	if DmScreen.sheet_of(who).hp() <= 0:
		states = ["down"]
	var middle := spot.x + width * 0.5
	var over := spot.y - size
	if not states.is_empty():
		var text := "  ".join(states)
		var long := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(font, Vector2(middle - long * 0.5, over), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 6, Color(0.1, 0.08, 0.15, 0.85 * color.a))
		draw_string(font, Vector2(middle - long * 0.5, over), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Turns.GOLD, color.a))
		over -= 16.0
	if who == turn: # An arrow that bobs gently.
		var tip := Vector2(middle, over - 2.0 + sin(Time.get_ticks_msec() * 0.005) * 4.0)
		draw_colored_polygon([tip + Vector2(0.0, 3.0), tip + Vector2(-15.0, -20.0), tip + Vector2(15.0, -20.0)], Color(0.1, 0.08, 0.15, 0.9))
		draw_colored_polygon([tip - Vector2(0.0, 1.0), tip + Vector2(-11.0, -17.5), tip + Vector2(11.0, -17.5)], Turns.GOLD)


## HP, MP and, for players, IP, one above the other. Returns the height above them.
func _draw_bars(eye: Camera3D, top: Vector3, who: Node3D, alpha: float) -> float:
	var sheet := DmScreen.sheet_of(who)
	var foot := eye.unproject_position(top)
	var square := foot.distance_to(eye.unproject_position(top + eye.global_basis.x * CombatGrid.SQUARE))
	var wide := clampf(square * 1.2, 52.0, 120.0)
	var has_numbers := is_dm or who is Player
	var tall := 13.0 if has_numbers else 6.0
	var rows: Array[Vector2i] = [Vector2i(sheet.hp(), sheet.most_hp()), Vector2i(sheet.mp(), sheet.most_mp())]
	if who is Player: # NPCs carry no Inventory Points.
		rows.append(Vector2i(sheet.ip(), sheet.most_ip()))
	var font := get_theme_default_font()
	var from := foot - Vector2(wide * 0.5, rows.size() * (tall + 2.0))
	for index in rows.size():
		var bar := Rect2(from + Vector2(0.0, index * (tall + 2.0)), Vector2(wide, tall))
		draw_rect(bar.grow(1.0), Color(BAR_BACK, BAR_BACK.a * alpha))
		var share := clampf(float(rows[index].x) / maxi(rows[index].y, 1), 0.0, 1.0)
		draw_rect(Rect2(bar.position, Vector2(wide * share, tall)), Color(BARS[index].darkened(0.12), alpha))
		if has_numbers:
			var text := "%d/%d" % [rows[index].x, rows[index].y]
			var spot := bar.position + Vector2((wide - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) * 0.5, 10.5)
			draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0.05, 0.04, 0.08, 0.9 * alpha))
			draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 1.0, 1.0, alpha))
	return from.y


func _draw_pop(eye: Camera3D, one: Dictionary) -> void:
	var who: Node3D = one["who"]
	var time: float = one["time"]
	var place := who.global_position + Vector3.UP * ((who as Creature).tall if who is Creature else 1.8) * 0.75
	if time < 0.0 or not who.visible or eye.is_position_behind(place):
		return
	var font := get_theme_default_font()
	var size := int(lerpf(46.0, 32.0, smoothstep(0.0, 0.18, time)))
	var spot := eye.unproject_position(place) - Vector2(font.get_string_size(one["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, 46.0 * ease(time / POP, 0.4))
	var alpha := 1.0 - smoothstep(POP * 0.65, POP, time)
	draw_string_outline(font, spot, one["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color(0.08, 0.05, 0.1, 0.9 * alpha))
	draw_string(font, spot, one["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(one["color"] as Color, alpha))
