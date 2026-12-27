shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
// Sparks that drift up from a fire or a crystal and fade.

uniform vec3 color : source_color = vec3(1.0, 0.5, 0.15);
uniform float rise = 2.6; // Metres they climb.
uniform float spread = 0.25;
uniform float energy = 5.0;

varying float fade;

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;
	float age = fract(TIME * (0.16 + luck.x * 0.2) + luck.y);
	float angle = luck.z * 6.283 + age * (luck.w - 0.5) * 7.0;
	vec3 place = MODEL_MATRIX[3].xyz;
	place += vec3(cos(angle), 0.0, sin(angle)) * spread * (0.4 + age * 2.4) + vec3(0.0, age * rise * (0.5 + luck.w), 0.0);
	place.x += sin(age * 9.0 + luck.x * 30.0) * 0.12 * age;
	fade = smoothstep(0.0, 0.08, age) * (1.0 - age) * (1.0 - age);
	vec4 seen = VIEW_MATRIX * vec4(place, 1.0);
	seen.xy += (UV - 0.5) * vec2(1.0, -1.0) * max(0.035, -seen.z * 0.004);
	VERTEX = seen.xyz;
}

void fragment() {
	ALBEDO = color * smoothstep(1.0, 0.3, length(UV - 0.5) * 2.0) * fade * energy;
}
