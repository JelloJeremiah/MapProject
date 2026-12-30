shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
// A soft pool of light around a glowing mark. Bloom alone floods the picture up close and
// vanishes far away, so this keeps marks glowing evenly at any distance.

uniform vec3 color : source_color = vec3(0.3, 0.9, 1.0);
uniform float size = 1.4; // Metres from the middle to the edge.
uniform float strength = 0.35;
global uniform float clean_lights; // `clean_lights` in Surroundings: far lights are small, clear points instead of wide smudges.

varying float reach;

void vertex() {
	vec4 seen = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float away = length(seen.xyz);
	seen.xyz *= 1.0 - min(0.4 / away, 0.5); // In front of the stone it is carved in.
	seen.xy += (UV - 0.5) * vec2(2.0, -2.0) * mix(max(size, away * 0.045), max(size * mix(1.0, 0.45, smoothstep(8.0, 40.0, away)), away * 0.009), clean_lights);
	reach = mix(0.6, 2.1, smoothstep(4.0, 45.0, away)) * smoothstep(0.8, 3.0, away);
	reach = mix(reach, mix(0.6, 1.5, smoothstep(6.0, 60.0, away)) * smoothstep(0.8, 3.0, away), clean_lights);
	VERTEX = seen.xyz;
}

void fragment() {
	float edge = max(1.0 - length(UV - 0.5) * 2.0, 0.0);
	// A clean light has a bright heart and very little around it.
	float glow = mix(edge * edge * 0.6 + pow(edge, 6.0) * 0.6, edge * edge * edge * 0.3 + pow(edge, 9.0) * 1.5, clean_lights);
	ALBEDO = color * glow * strength * reach;
}
