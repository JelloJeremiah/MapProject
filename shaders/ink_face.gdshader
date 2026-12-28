shader_type spatial;
render_mode cull_disabled;
// Skin of a built face. The features are painted in (face_form.png), and face_light.png says when each spot falls into
// shade as a light moves around the head, so shadows have clean, chosen shapes. tools/character_kit/face_maps.py makes both.

#define FACE
#include "res://shaders/ink_surface.gdshaderinc"
