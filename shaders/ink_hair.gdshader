shader_type spatial;
render_mode cull_disabled;
// Hair made of solid painted locks, in watercolor and pencil. The strands are only painted on. UV2.x is how deep among
// the locks a place lies, UV2.y a number of its own for each lock.

#define HAIR
#include "res://shaders/ink_surface.gdshaderinc"
