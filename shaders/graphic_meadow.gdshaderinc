// A calm meadow whose color flows: long, soft drifts of three greens that follow the wind and bend with it.
// The ground and the grass on it ask the same question here, so roots melt into the ground they stand on.

#include "res://shaders/wind.gdshaderinc"

uniform float wave_strength = 1.0; // How clearly gusts show as waves of light.
uniform vec3 bright_patch = vec3(1.0); // How each green differs from the ground color the map gives.
uniform vec3 middle_patch = vec3(1.0);
uniform vec3 deep_patch = vec3(1.0);

const float ROOT_SHADE = 0.6; // How much light reaches the ground between blades.

// `nudge` sets one tuft apart from its neighbors, so greens mingle tuft by tuft instead of blurring like an airbrush.
// `wind` comes from wind_at.
vec3 meadow_tone(sampler2D noise_map, vec2 at, float nudge, vec2 wind) {
	float along = dot(at, GUST_WAY);
	float across = dot(at, vec2(GUST_WAY.y, -GUST_WAY.x));
	// Drifts wander from side to side, as wind combs a field.
	across += (textureLod(noise_map, at * 0.0052 + 0.4, 0.0).r - 0.5) * 34.0;
	float drift = textureLod(noise_map, vec2(across * 0.012, along * 0.0036), 3.0).r;
	float wide = textureLod(noise_map, at * 0.0047 + 0.17, 2.0).r;
	float lie = drift * 0.6 + wide * 0.4 + nudge;
	vec3 tone = mix(deep_patch, middle_patch, smoothstep(0.4, 0.53, lie));
	tone = mix(tone, bright_patch, smoothstep(0.5, 0.63, lie));
	// Bent blades show their pale side, so a gust is a faint, soft patch of light drifting over the field.
	vec3 wave = mix(vec3(0.98, 0.985, 0.99), vec3(1.14, 1.11, 1.0), wind.x);
	return tone * mix(vec3(1.0), wave, wave_strength);
}

// Seen from far off, single drifts would be blots. Here one green leans slowly into the next, over hundreds of metres.
vec3 far_meadow_tone(sampler2D noise_map, vec2 at) {
	float wide = textureLod(noise_map, at * 0.0011, 1.0).r - 0.5;
	vec3 tone = mix(deep_patch, middle_patch, smoothstep(-0.16, 0.02, wide));
	return mix(middle_patch, mix(tone, bright_patch, smoothstep(-0.02, 0.2, wide) * 0.6), 0.55);
}

// Light reads the land more strongly than it really lies, so gentle hills have a sunny and a shaded side.
vec3 fuller(vec3 normal) {
	return normalize(vec3(normal.x * 2.0, normal.y, normal.z * 2.0));
}
