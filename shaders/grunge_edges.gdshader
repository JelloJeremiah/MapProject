shader_type spatial;
render_mode cull_disabled;
// The strips along the edges of buildings: chips, cracks, welds, rivets and rust (art/models/town/edges.py).
#define EDGE_STRIP
#include "res://shaders/grunge_surface.gdshaderinc"
