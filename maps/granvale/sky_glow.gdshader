shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light of a whole city, caught in the smoke and dust above it. A wide, soft glow without an edge.

uniform vec3 low_color : source_color = vec3(1.0, 0.56, 0.24);
uniform vec3 high_color : source_color = vec3(0.4, 0.42, 0.62);
uniform float strength = 0.0;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float glow = max(1.0 - length(vec2(at.x, at.y * 1.05)), 0.0);
	glow *= glow;
	ALBEDO = mix(high_color, low_color, clamp(glow * 1.6, 0.0, 1.0)) * glow * strength * 2.0;
}
