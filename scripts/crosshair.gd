class_name Crosshair
extends Control
## A small ring in the middle of the screen while aiming.

## 0 is hidden, 1 is fully there.
var strength: float = 0.0:
	set(value):
		if value != strength:
			strength = value
			queue_redraw()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if strength <= 0.01:
		return
	var middle := size * 0.5
	var around := lerpf(16.0, 8.0, strength)
	draw_arc(middle, around, 0.0, TAU, 40, Color(0.08, 0.06, 0.12, 0.45 * strength), 4.0, true)
	draw_arc(middle, around, 0.0, TAU, 40, Color(1.0, 0.97, 0.9, 0.9 * strength), 1.6, true)
	draw_circle(middle, 1.6, Color(1.0, 0.97, 0.9, 0.9 * strength), true, -1.0, true)
