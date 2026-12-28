shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
// A hole in the world that bends the view around it, with a thin ring of falling light.

uniform float size = 5.0; // Metres from the middle to where the bending ends.
uniform vec3 ring_color : source_color = vec3(0.55, 1.0, 0.85);
uniform float strength = 1.0;
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec2 p;

void vertex() {
	vec4 seen = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	p = (UV - 0.5) * vec2(2.0, -2.0);
	seen.xy += p * size;
	VERTEX = seen.xyz;
}

void fragment() {
	float r = length(p);
	const float HOLE = 0.27;
	// Light passing close by is bent the most.
	vec2 per_unit = vec2(dFdx(p.x), dFdy(p.y));
	vec2 bend = p / max(r, 0.001) * (HOLE * HOLE * 1.15 / max(r, HOLE * 0.8)) * smoothstep(1.0, 0.5, r);
	vec2 uv = SCREEN_UV - bend / per_unit / VIEWPORT_SIZE;
	vec3 color = textureLod(picture, clamp(uv, vec2(0.001), vec2(0.999)), 0.0).rgb;
	color *= smoothstep(HOLE * 0.97, HOLE * 1.35, r);
	color += ring_color * smoothstep(0.03, 0.0, abs(r - HOLE * 1.08)) * 1.1 * strength;
	// The disc of light, seen nearly edge on. Its far half passes behind the hole.
	vec2 tilted = mat2(vec2(0.95, 0.31), vec2(-0.31, 0.95)) * p;
	vec2 flat_place = tilted * vec2(1.0, 5.5);
	float out_there = length(flat_place);
	float angle = atan(flat_place.y, flat_place.x);
	float streaks = texture(noise, vec2(angle / 6.28318 * 2.0 + TIME * 0.05 / max(out_there, 0.2), out_there * 1.5)).r;
	float disc = smoothstep(0.34, 0.42, out_there) * smoothstep(0.85, 0.45, out_there) * smoothstep(0.25, 0.7, streaks);
	disc *= tilted.y > 0.0 ? smoothstep(HOLE * 0.95, HOLE * 1.05, r) : 1.0;
	color += ring_color * disc * 1.3 * strength;
	ALBEDO = color;
	ALPHA = smoothstep(1.0, 0.8, r);
}
