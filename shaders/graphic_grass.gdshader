shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Grass of a calm meadow: every tuft has the one plain color of the patch it grows from.

#define CALM_MEADOW
#include "res://shaders/grass.gdshaderinc"
