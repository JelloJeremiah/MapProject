shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
// A soft pool of light around a glowing mark. Bloom alone floods the picture up close and
// vanishes far away, so this keeps marks glowing evenly at any distance.

uniform vec3 color : source_color = vec3(0.3, 0.9, 1.0);
uniform float size = 1.4; // Metres from the middle to the edge.
uniform float strength = 0.35;

varying float reach;

void vertex() {
	vec4 seen = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float away = length(seen.xyz);
	seen.xyz *= 1.0 - min(0.4 / away, 0.5); // In front of the stone it is carved in.
	seen.xy += (UV - 0.5) * vec2(2.0, -2.0) * max(size, away * 0.045);
	reach = mix(0.6, 2.1, smoothstep(4.0, 45.0, away)) * smoothstep(0.8, 3.0, away);
	VERTEX = seen.xyz;
}

void fragment() {
	float edge = max(1.0 - length(UV - 0.5) * 2.0, 0.0);
	ALBEDO = color * (edge * edge * 0.6 + pow(edge, 6.0) * 0.6) * strength * reach;
}
