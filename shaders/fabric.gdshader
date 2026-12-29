shader_type spatial;
render_mode cull_disabled;
// The same as paint.gdshader for things made of cloth, with real threads and the light on them. See PaintKit.fabric.

#define FABRIC
#include "res://shaders/paint_surface.gdshaderinc"
