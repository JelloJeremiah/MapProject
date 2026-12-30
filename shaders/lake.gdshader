shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// A lake out to the horizon (MapLake): the same water as in rivers, but still, and ruffled by the wind in patches.

#define LAKE
#include "res://shaders/river_surface.gdshaderinc"
