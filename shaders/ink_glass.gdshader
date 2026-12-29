shader_type spatial;
render_mode cull_disabled;
// Dark, polished glass nobody can see through, such as a visor. It has no picture: base_color is its tint.

#define METAL
#define GLASS
#include "res://shaders/ink_surface.gdshaderinc"
