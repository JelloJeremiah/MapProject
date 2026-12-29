shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Thin clear glass around the crystals.

#include "res://shaders/gun_build.gdshaderinc"

varying float there;

void vertex() {
	int part = int(round(UV.x));
	there = smoothstep(0.6, 1.0, grown_at(part));
	VERTEX = assemble(VERTEX, part, NORMAL);
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.75, 0.74, 0.66);
	ALPHA = (0.1 + edge * 0.35) * there;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
