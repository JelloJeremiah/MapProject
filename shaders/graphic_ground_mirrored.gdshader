shader_type spatial;
render_mode cull_disabled;
// The same ground as reflections see it (see paint_mirrored.gdshader).

#define CALM_MEADOW
#define CUT_BELOW_WATER
#include "res://shaders/paint_surface.gdshaderinc"
