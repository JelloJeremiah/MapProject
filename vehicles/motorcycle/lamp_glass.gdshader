shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Thin clear glass over the headlamp and the dials.

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.75, 0.74, 0.66);
	ALPHA = 0.1 + edge * 0.35;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
