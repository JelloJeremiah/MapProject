shader_type spatial;
render_mode shadows_disabled;
// The crystals in Jericho's guns, and the little lamps on them. The color comes from the corners of the model.

uniform float power = 0.75;
uniform float clear = 1.0; // 1 is a cut gem that light passes through, 0 a plain lamp.

#include "res://shaders/gun_build.gdshaderinc"

varying vec3 tone;
varying vec3 place;
varying vec4 build_state;

void vertex() {
	tone = COLOR.rgb * COLOR.rgb;
	place = VERTEX;
	int part = int(round(UV.x));
	if (part == chosen) {
		tone = chosen_color * (1.25 + 0.9 * max(heat - 0.55, 0.0));
	}
	build_state = state_of(part);
	VERTEX = assemble(VERTEX, part, NORMAL);
}

void fragment() {
	if (empty_at(place, build_state)) {
		discard;
	}
	float turned = turned_at(place, build_state);
	// Each crystal flares as it locks in.
	float awake = mix(0.45, 1.0, 1.0 - build_state.y) + 2.2 * build_state.z;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Each facet passes on a different piece of what lies behind it.
	vec3 bent = (INV_VIEW_MATRIX * vec4(refract(-VIEW, NORMAL, 0.69), 0.0)).xyz;
	float inside = 0.5 + 0.5 * sin(bent.x * 7.0 + bent.y * 11.0 + bent.z * 5.0);
	vec3 deep = tone * mix(0.35, 1.25, inside);
	vec3 pale = mix(tone, vec3(1.0), 0.55);
	vec3 gem = mix(deep, pale, pow(1.0 - facing, 2.0) * 0.8 + smoothstep(0.88, 0.97, inside) * 0.45);
	ALBEDO = mix(vec3(0.0), gem * 0.35, clear);
	EMISSION = mix(tone, gem, clear) * power * awake * smoothstep(0.0, 0.05, turned) + dust_glow(place, build_state, turned);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
}
