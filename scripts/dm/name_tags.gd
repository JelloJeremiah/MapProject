class_name NameTags
extends Control
## Names floating above the creatures. Drawn on the screen and not in the world, so they stay sharp and unpainted.

const SIZE: int = 17

var creatures: Array[Creature] = []
var picked: Array[Creature] = []
var party: Array[Player] = []
## The player chosen as a piece, if any.
var piece: Player
## The box being drawn around several, on the screen.
var box := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	if box.has_area():
		draw_rect(box, Color(0.45, 0.70, 1.0, 0.16))
		draw_rect(box, Color(0.75, 0.88, 1.0, 0.9), false, 2.0)
	for creature in creatures:
		var words := creature.title + ("  (hidden)" if creature.secret else ("  (waiting)" if creature.waiting else ""))
		_draw_name(eye, words, creature.global_position + Vector3.UP * (creature.tall + 0.25), creature.ring_color(), creature in picked)
	for player in party:
		_draw_name(eye, player.model().scene_file_path.get_file().get_basename().capitalize() + "  (player)", player.global_position + Vector3.UP * 2.05, Combat.PARTY_COLOR, player == piece)


func _draw_name(eye: Camera3D, words: String, top: Vector3, tint: Color, is_chosen: bool) -> void:
	var away := eye.global_position.distance_to(top)
	if eye.is_position_behind(top) or away > 90.0:
		return
	var font := get_theme_default_font()
	var size := SIZE + (4 if is_chosen else 0)
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var spot := eye.unproject_position(top) - Vector2(width * 0.5, 0.0)
	var color := tint.lerp(Color.WHITE, 0.6)
	color.a = 1.0 - smoothstep(60.0, 90.0, away)
	draw_string_outline(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(0.1, 0.08, 0.15, 0.8 * color.a))
	draw_string(font, spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
