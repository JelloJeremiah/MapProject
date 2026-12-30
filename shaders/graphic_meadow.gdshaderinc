// A calm meadow whose color flows: long, soft drifts of three greens that follow the wind and bend with it.
// The ground and the grass on it ask the same question here, so roots melt into the ground they stand on.

uniform vec3 bright_patch = vec3(1.0); // How each green differs from the ground color the map gives.
uniform vec3 middle_patch = vec3(1.0);
uniform vec3 deep_patch = vec3(1.0);

const float ROOT_SHADE = 0.6; // How much light reaches the ground between blades.

// `nudge` sets one tuft apart from its neighbors, so greens mingle tuft by tuft instead of blurring like an airbrush.
vec3 meadow_tone(sampler2D noise_map, vec2 at, float nudge, float time) {
	const vec2 WIND = vec2(0.49, 0.872); // The way gusts travel and blades lean.
	float along = dot(at, WIND);
	float across = dot(at, vec2(WIND.y, -WIND.x));
	// Drifts wander from side to side, as wind combs a field.
	across += (textureLod(noise_map, at * 0.0052 + 0.4, 0.0).r - 0.5) * 34.0;
	float drift = textureLod(noise_map, vec2(across * 0.012, along * 0.0036), 3.0).r;
	float wide = textureLod(noise_map, at * 0.0047 + 0.17, 2.0).r;
	float lie = drift * 0.6 + wide * 0.4 + nudge;
	vec3 tone = mix(deep_patch, middle_patch, smoothstep(0.4, 0.53, lie));
	tone = mix(tone, bright_patch, smoothstep(0.5, 0.63, lie));
	float gust = textureLod(noise_map, at * 0.012 - vec2(time * 0.035, time * -0.05), 1.0).r;
	return tone * (1.0 + vec3(0.2, 0.15, 0.02) * smoothstep(0.42, 0.8, gust));
}

// Light reads the land more strongly than it really lies, so gentle hills have a sunny and a shaded side.
vec3 fuller(vec3 normal) {
	return normalize(vec3(normal.x * 2.0, normal.y, normal.z * 2.0));
}
