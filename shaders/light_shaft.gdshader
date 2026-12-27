shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
// A slanting beam of daylight, seen in dusty air. It turns to face the viewer around its own length.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.8, 0.9, 1.0);
uniform vec3 lean = vec3(0.2, 1.0, 0.1); // From the foot toward the opening.
uniform float reach = 9.0; // Metres from foot to opening.
uniform float width = 3.0;
uniform float strength = 0.16;

varying float near_fade;

void vertex() {
	vec3 along = (VIEW_MATRIX * vec4(normalize(lean), 0.0)).xyz;
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + along * (1.0 - UV.y) * reach;
	vec3 across = normalize(cross(along, middle));
	VERTEX = middle + across * (UV.x - 0.5) * width * mix(1.5, 0.8, 1.0 - UV.y);
	near_fade = smoothstep(1.0, 5.0, length(middle));
}

void fragment() {
	float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
	float streaks = texture(noise, vec2(UV.x * 0.35 + TIME * 0.006, UV.y * 0.02 + TIME * 0.004)).r;
	float body = smoothstep(0.0, 0.7, edge) * (0.35 + 1.3 * smoothstep(0.35, 0.65, streaks));
	ALBEDO = color * body * strength * near_fade * smoothstep(0.0, 0.3, 1.0 - UV.y) * mix(1.0, 0.7, UV.y);
}
