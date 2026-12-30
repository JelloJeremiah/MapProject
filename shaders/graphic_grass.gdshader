shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Grass of a calm meadow: roots have the color of the ground they grow from, and tips catch the light.

#define CALM_MEADOW
#include "res://shaders/grass.gdshaderinc"
