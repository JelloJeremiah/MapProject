shader_type spatial;
render_mode cull_disabled;
// Ground that a wheel has pressed. The same materials as the ground around it, plus tread marks.
// CUSTOM0 holds metres along the track, place across it (-1 to 1 inside the groove) and half its width.

#define SAND
#define TIRE_TRACK
#include "res://shaders/paint_surface.gdshaderinc"
