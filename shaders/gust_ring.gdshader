shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// A ring of air that bursts outward once: at full speed, and underfoot when jumping again in mid-air.

uniform float age = 1.0; // 0 as it bursts, 1 when it is gone.
uniform float luck = 0.0;
uniform float strength = 0.7;

global uniform vec3 water_sheen;

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float turn = atan(at.y, at.x);
	float ragged = sin(turn * 3.0 + luck) * 0.5 + sin(turn * 7.0 - luck * 2.3) * 0.3 + sin(turn * 13.0 + luck * 4.1) * 0.2;
	float ring = 0.14 + 0.74 * (1.0 - pow(1.0 - age, 3.0)) + ragged * 0.03;
	float wide = mix(0.08, 0.02, age);
	float off = length(at) - ring;
	float body = smoothstep(wide, 0.0, off > 0.0 ? off * 2.6 : -off); // Sharp outside, soft inside.
	ALBEDO = vec3(0.10) + water_sheen * 1.8;
	ALPHA = body * clamp(0.45 + 0.75 * ragged, 0.0, 1.0) * (1.0 - age) * strength;
}
