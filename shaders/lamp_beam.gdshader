shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
// One beam of a lighthouse, seen in the misty air. Its flat strip turns to face the viewer around its own length,
// starts narrow at the lamp and fades toward its far end.

uniform vec3 color : source_color = vec3(1.0, 0.88, 0.62);
uniform float reach = 150.0;
uniform float width = 15.0; // At the far end.
uniform float strength = 0.0;

varying float near_fade;

void vertex() {
	vec3 along = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + along * UV.y * reach;
	vec3 across = normalize(cross(along, middle));
	VERTEX = middle + across * (UV.x - 0.5) * mix(0.7, width, UV.y);
	near_fade = smoothstep(2.0, 14.0, length(middle));
}

void fragment() {
	float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
	float fade = 1.0 - UV.y;
	ALBEDO = color * strength * edge * edge * fade * fade * near_fade / mix(1.0, 3.0, UV.y);
}
