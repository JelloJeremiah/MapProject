shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// A bolt far away. UV.x runs across it.

uniform float brightness = 0.0;

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.3, 0.1, across) * 7.0;
	float halo = pow(1.0 - across, 3.0) * 0.6;
	ALBEDO = (vec3(0.85, 0.9, 1.0) * core + vec3(0.45, 0.5, 1.0) * halo) * brightness * COLOR.r;
}
