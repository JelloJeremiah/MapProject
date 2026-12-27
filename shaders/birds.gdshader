shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled;
// A flock circling far away: flap, flap, glide.

uniform vec3 center = vec3(0.0);
uniform float radius = 60.0;
uniform float pace = 0.1;
uniform float size = 1.0;
uniform float amount = 1.0;
uniform vec3 color : source_color = vec3(0.12, 0.1, 0.15);

void vertex() {
	// UV.x: how far out along the wing, -1 to 1. UV.y: front to back.
	vec4 luck = INSTANCE_CUSTOM;
	float angle = TIME * pace - luck.x * 0.55 + sin(TIME * 0.21 + luck.y * 9.0) * 0.05;
	float reach = radius * (1.0 + (luck.y - 0.5) * 0.35 + 0.15 * sin(TIME * 0.13));
	vec3 out_way = vec3(cos(angle), 0.0, sin(angle));
	vec3 ahead = vec3(-out_way.z, 0.0, out_way.x) * sign(pace);
	vec3 place = center + out_way * reach;
	place.y += (luck.z - 0.5) * radius * 0.2 + sin(TIME * 0.35 + luck.x * 5.0) * 2.0;
	float flapping = smoothstep(-0.3, 0.4, sin(TIME * 0.6 + luck.w * 20.0));
	float beat = sin(TIME * (7.0 + luck.y * 2.0) + luck.w * 30.0) * flapping * 0.75 + 0.2;
	float wing = abs(UV.x);
	vec3 across = normalize(out_way + vec3(0.0, 0.25, 0.0));
	float shown = step(luck.w, amount) * size;
	VERTEX = place + (across * UV.x * (1.0 - 0.25 * abs(beat)) + vec3(0.0, beat * wing * (0.5 + 0.5 * wing), 0.0) + ahead * UV.y) * shown;
}

void fragment() {
	ALBEDO = color;
	ALPHA = 1.0; // Drawn after the paint pass, which would smear anything this small.
}
