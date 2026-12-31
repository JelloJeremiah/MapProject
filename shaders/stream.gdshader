shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Streams that wind and fall in any direction (MapStreams): the same water as in rivers, with rapids.
// COLOR: red is depth in metres, green is foam from stones, blue is still water, alpha fades out where it joins other water.
// UV is metres across and downstream. CUSTOM0: current east and south in metres per second, how much of a rapid it is, and metres it falls per metre.

#define STREAM
#include "res://shaders/river_surface.gdshaderinc"
