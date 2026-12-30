shader_type spatial;
render_mode cull_disabled;
// The ground of maps with a calm meadow: plain patches of color under the grass, real materials everywhere else.

#define CALM_MEADOW
#include "res://shaders/paint_surface.gdshaderinc"
