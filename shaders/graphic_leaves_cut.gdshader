shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Leaves cut out of the drawn sprays in art/leaves.png, for trees and bushes up close.

#define CUT_LEAVES
#include "res://shaders/graphic_leaves.gdshaderinc"
