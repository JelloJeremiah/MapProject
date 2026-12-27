shader_type spatial;
render_mode cull_disabled;
// The same, for pictures with see-through parts such as lashes and brows.

#define CUT_OUT
#include "res://shaders/ink_surface.gdshaderinc"
