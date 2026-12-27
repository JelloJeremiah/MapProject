shader_type spatial;
render_mode cull_disabled;
// Painted ground as reflections see it: everything below the water is cut away,
// because the mirrored camera looks up from underneath.

#define CUT_BELOW_WATER
#include "res://shaders/paint_surface.gdshaderinc"
