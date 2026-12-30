shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;
// Thin ribbons of air that part ahead of a sprinter and stream past. INSTANCE_CUSTOM is (moment, distance, side, luck).

uniform float travel = 0.0; // How far the air has streamed past, in ribbon runs.
uniform float amount = 0.0;
uniform float strength = 0.55;

global uniform vec3 water_sheen;

varying float thick;

// From ahead of the body (0) to well behind it (1). It faces -Z.
vec3 path(float along, vec4 own) {
	float open = mix(0.30, 1.0, smoothstep(0.0, 0.42, along));
	float turn = own.z * TAU + along * (0.7 + own.w * 0.9) * (own.w > 0.5 ? 1.0 : -1.0);
	float out_from = mix(0.42, 1.05, own.y) * open;
	return vec3(cos(turn) * out_from, 1.02 + sin(turn) * out_from * 0.92 - 0.12 * along, mix(-1.35, 3.6, along));
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float len = mix(0.16, 0.42, own.w);
	float head = fract(own.x + travel * mix(0.8, 1.25, own.y)) * (1.0 + len);
	float along = head - UV.x * len;
	vec3 here = (MODEL_MATRIX * vec4(path(along, own), 1.0)).xyz;
	vec3 next = (MODEL_MATRIX * vec4(path(along + 0.02, own), 1.0)).xyz;
	vec3 side = normalize(cross(next - here, INV_VIEW_MATRIX[3].xyz - here) + vec3(0.0, 0.00001, 0.0));
	here += side * (UV.y - 0.5) * mix(0.018, 0.045, own.y) * (0.3 + 0.7 * amount);
	VERTEX = (VIEW_MATRIX * vec4(here, 1.0)).xyz;
	// Each one swells and thins out, and only some of them are there at half speed.
	thick = smoothstep(0.0, 0.10, along) * (1.0 - smoothstep(0.55, 1.0, along)) * sin(clamp(UV.x, 0.0, 1.0) * PI) * smoothstep(own.w * 0.6, own.w * 0.6 + 0.4, amount);
}

void fragment() {
	ALBEDO = vec3(0.10) + water_sheen * 1.8;
	ALPHA = thick * smoothstep(0.0, 0.35, 0.5 - abs(UV.y - 0.5)) * strength;
}
