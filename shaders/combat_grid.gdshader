shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;
// The squares of a fight, drawn on the ground. Drawn after the paint pass, so the lines stay thin and clean.
// UV is the place within a square, and UV2.x how many metres it lies from the middle of the fight.

uniform vec3 line_color : source_color = vec3(1.0, 0.95, 0.82);
uniform vec3 point_color : source_color = vec3(1.0, 0.82, 0.45);
uniform float strength = 0.6;
uniform float square = 1.5; // Metres.
uniform float reach = 20.0; // Metres from the middle to the farthest square.
uniform float shown = 0.0; // 0 to 1: spreads outward from the middle.
uniform vec4 pointed = vec4(0.0); // The squares under the mouse: middle (x, z), half their width, and 1 if there are any.

varying vec2 ground;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground = place.xz;
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	VERTEX *= 1.0 - min(0.4 / max(length(VERTEX), 0.01), 0.5); // Nearer to the eye, so low grass and bumps do not swallow the lines.
}

void fragment() {
	vec2 inward = min(UV, 1.0 - UV) * square;
	float edge = min(inward.x, inward.y);
	float soft = max(fwidth(edge), 0.004);
	float width = max(0.022, soft * 0.6); // Never thinner than a pixel.
	float line = 1.0 - smoothstep(width - soft * 0.5, width + soft * 0.5, edge);
	float shade = (1.0 - smoothstep(width, width + 0.10, edge)) * 0.30; // Lets light lines show on light ground.
	float front = shown * (reach + 4.0);
	float here = smoothstep(front, front - 4.0, UV2.x) * (1.0 - 0.6 * smoothstep(reach * 0.7, reach, UV2.x));
	float wave = smoothstep(4.0, 0.0, abs(front - 2.0 - UV2.x)) * (1.0 - smoothstep(0.85, 1.0, shown)) * 0.35;
	vec2 off = abs(ground - pointed.xy);
	float under = pointed.w * step(max(off.x, off.y), pointed.z);
	float amount = max(line, shade);
	ALBEDO = mix(mix(vec3(0.05, 0.04, 0.08), line_color, line), point_color, under * 0.9);
	ALPHA = clamp((amount * strength + wave * line + under * (0.24 + line * 0.4)) * here, 0.0, 1.0);
}
