shader_type spatial;
render_mode cull_disabled;
// Natural rock: cliffs, ledges, boulders and fallen pieces. Its breaks come from the same picture that shaped it (see rock_form.gd).

#define CLIFF
#include "res://shaders/paint_surface.gdshaderinc"
