// A calm meadow: broad patches of three greens with clear edges. The ground and the grass on it ask the same
// question here, so blades melt into their own patch and only show where two patches meet.

uniform vec3 bright_patch = vec3(1.0); // How each patch differs from the ground color the map gives.
uniform vec3 middle_patch = vec3(1.0);
uniform vec3 deep_patch = vec3(1.0);

// `blur` is how soft the edges are. Gusts pass over as one wide, faint sheen.
vec3 meadow_tone(sampler2D noise_map, vec2 at, float blur, float time) {
	vec2 turned = vec2(at.x * 0.83 - at.y * 0.56, at.x * 0.56 + at.y * 0.83);
	float wide = textureLod(noise_map, turned * 0.0105 + 0.21, 0.0).r;
	float small = textureLod(noise_map, at * 0.026 + 0.63, 0.0).r;
	float lie = wide * 0.55 + small * 0.45;
	vec3 tone = mix(middle_patch, bright_patch, smoothstep(0.535 - blur, 0.535 + blur, lie));
	tone = mix(tone, deep_patch, 1.0 - smoothstep(0.44 - blur, 0.44 + blur, lie));
	float gust = textureLod(noise_map, at * 0.012 - vec2(time * 0.035, time * -0.05), 0.0).r;
	return tone * (1.0 + vec3(0.14, 0.11, 0.02) * smoothstep(0.5, 0.8, gust));
}
