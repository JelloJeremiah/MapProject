class_name MapMirror
extends ReflectionProbe
## One picture of the surroundings for metal, glass and puddles to reflect. It is drawn once, and again only when
## the mood has changed the light. Maps add it with `GameMap.add_mirror`.

var _seen_light := Color.BLACK
var _wait: float = 0.0


func _init() -> void:
	blend_distance = 10.0
	max_distance = 220.0
	ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	update_mode = ReflectionProbe.UPDATE_ONCE


func _process(delta: float) -> void:
	_wait -= delta
	var air := get_world_3d().environment
	if _wait > 0.0 or air == null or air.ambient_light_color.is_equal_approx(_seen_light):
		return
	_wait = 2.0 # A mood takes a while to arrive, so the picture is not drawn anew in every frame of it.
	_seen_light = air.ambient_light_color
	position.y += 0.002 # Moving it is what makes it draw again.
