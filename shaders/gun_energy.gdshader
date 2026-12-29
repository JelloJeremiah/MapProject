shader_type spatial;
render_mode shadows_disabled;
// The energy in Jericho's guns: the colors of all six elements at once, streaming to the muzzle. The same as `stream` in
// art/characters/jericho/gun/energy.py: the swirls stand still and the colors run through them.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float wave = 0.24; // Metres of barrel that one full set of colors covers.
uniform float cycle = 2.1; // Seconds one set of colors takes to pass.
uniform float power = 1.15;
const vec3 COLORS[6] = {vec3(1.0, 0.07, 0.005), vec3(1.0, 0.42, 0.01), vec3(0.03, 0.72, 0.10),
		vec3(0.0, 0.42, 0.95), vec3(0.20, 0.04, 0.95), vec3(0.85, 0.01, 0.32)};

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float swirl = texture(noise, vec2(place.z * 2.6, place.y * 5.0 + place.x * 5.0)).r;
	float now = TIME / cycle;
	float run = fract(-place.z / wave + swirl * 0.55 - now) * 6.0;
	int first = int(run) % 6;
	vec3 color = mix(COLORS[first], COLORS[(first + 1) % 6], smoothstep(0.0, 1.0, fract(run)));
	float surge = sin((-place.z / wave * 3.0 + swirl * 1.6 - now * 4.0) * TAU);
	ALBEDO = vec3(0.0);
	EMISSION = color * power * (1.0 + 0.35 * surge);
	ROUGHNESS = 0.0; // No lines inside it.
	SPECULAR = 0.0;
}
