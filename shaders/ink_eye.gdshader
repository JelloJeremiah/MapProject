shader_type spatial;
render_mode cull_disabled;
// Irises, eye whites, lashes and brows of a built face. The iris lies behind a clear dome, so it drifts as you walk around,
// and the lights on the dome glide the other way. The far eye slips away before only a sliver of it would show past the nose.

#define CUT_OUT
#define EYE
#include "res://shaders/ink_surface.gdshaderinc"
