shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Clear running water: the bed shows through and bends, currents carry ripples and foam,
// and characters leave rings and wakes. Drawn after the paint pass, so it can see the finished land below.
// COLOR: red is depth in metres, green is foam from stones, blue is open pool water, alpha is current northward.
// UV is metres across and downstream. UV2.x is metres from the waterfall, UV2.y is current eastward.

#include "res://shaders/river_surface.gdshaderinc"
