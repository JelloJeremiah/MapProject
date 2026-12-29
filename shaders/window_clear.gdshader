shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// True glass, for buildings people can enter: only its dust, cracks, frost, drops and shine are drawn.
// Drawn after the paint pass, like the river.

#include "res://shaders/window.gdshaderinc"
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && is_cut_away(world_position, CAMERA_POSITION_WORLD, FRAGCOORD.xy, false)) {
		discard;
	}
#endif
	float pixel = max(length(fwidth(spot)) * 0.6, 0.0002);
	Glass glass = glass_at(pixel);
	float slant = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 4.0);
	float shine = (0.05 + 0.5 * slant + glass.wet * 0.3) * (1.0 - glass.hole);
	float solid = max(glass.cover * 0.85, glass.edge * 0.7);
	ALPHA = max(solid, shine);
	ALBEDO = mix(glass.color, vec3(0.7, 0.8, 0.8), glass.edge);
	EMISSION = water_sheen * (1.0 - glass.cover) * (1.0 - glass.hole);
	ROUGHNESS = 0.08;
	SPECULAR = 0.5 * (1.0 - glass.cover);
	band_jitter = 0.0;
	cloud_shade = 1.0;
}
