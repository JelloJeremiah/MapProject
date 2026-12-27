shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
// A painted flame: a few flat bands of color with licking, ragged edges. It always faces the viewer.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(0.5, 0.9); // Metres.
uniform vec3 edge_color : source_color = vec3(0.95, 0.3, 0.06);
uniform vec3 middle_color : source_color = vec3(1.0, 0.6, 0.14);
uniform vec3 heart_color : source_color = vec3(1.0, 0.9, 0.55);
uniform float energy = 1.8;
uniform float luck = 0.0;

void vertex() {
	vec4 seen = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	seen.xyz += vec3(1.0, 0.0, 0.0) * (UV.x - 0.5) * size.x + up * (1.0 - UV.y) * size.y;
	VERTEX = seen.xyz;
}

void fragment() {
	float up = 1.0 - UV.y;
	float across = (UV.x - 0.5) * 2.0;
	float broad = texture(noise, vec2(across * 0.09 + luck, up * 0.16 - TIME * 0.42)).r - 0.5;
	float fine = texture(noise, vec2(across * 0.22 + luck * 3.0, up * 0.34 - TIME * 0.8)).r - 0.5;
	across += (broad * 2.2 + fine * 0.8) * up;
	float wide = 0.72 * sqrt(clamp(up * 5.0, 0.0, 1.0)) * pow(1.0 - up, 0.75);
	float body = wide - abs(across) + fine * 0.5 * up;
	float outer = smoothstep(0.02, 0.07, body);
	float middle = smoothstep(0.17, 0.23, body - up * 0.1);
	float heart = smoothstep(0.34, 0.4, body);
	ALBEDO = mix(mix(edge_color, middle_color, middle), heart_color, heart) * energy * (0.8 + 0.5 * heart);
	ALPHA = outer * smoothstep(0.0, 0.06, up);
}
