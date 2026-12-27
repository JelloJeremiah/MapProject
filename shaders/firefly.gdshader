shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
// Fireflies wander near the grass and pulse in their own time.

uniform vec3 color : source_color = vec3(0.75, 1.0, 0.35);
uniform float amount = 0.0;

varying float pulse;

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;
	vec3 place = MODEL_MATRIX[3].xyz;
	float t = TIME * (0.25 + luck.x * 0.3);
	place += vec3(sin(t * 1.7 + luck.y * 40.0) + 0.5 * sin(t * 3.1 + luck.z * 20.0), 0.45 * sin(t * 2.3 + luck.w * 30.0), cos(t * 1.4 + luck.x * 50.0) + 0.5 * cos(t * 2.7 + luck.y * 10.0)) * 0.9;
	pulse = pow(0.5 + 0.5 * sin(TIME * (0.9 + luck.y * 0.9) + luck.z * 50.0), 2.5) * step(luck.w, amount) * min(amount * 3.0, 1.0);
	vec4 seen = VIEW_MATRIX * vec4(place, 1.0);
	seen.xy += (UV - 0.5) * vec2(1.0, -1.0) * max(0.3, -seen.z * 0.012);
	VERTEX = seen.xyz;
}

void fragment() {
	float from_middle = length(UV - 0.5) * 2.0;
	float halo = pow(max(1.0 - from_middle, 0.0), 2.5) * 0.45;
	float core = smoothstep(0.2, 0.08, from_middle) * 5.0;
	ALBEDO = color * (halo + core) * pulse;
}
