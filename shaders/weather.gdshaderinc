// What the weather does to surfaces. Driven by Atmosphere.

global uniform float wetness;
global uniform float snow_cover;
global uniform float rainfall;

const vec3 SNOW_COLOR = vec3(0.72, 0.79, 0.9);

// Expanding rings where raindrops land. Returns ring brightness, 0 to 1.
float rain_rings(vec2 at, float time) {
	float total = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		vec2 spot = at * (layer == 0 ? 2.3 : 3.1) + float(layer) * 7.7;
		vec2 cell = floor(spot);
		vec3 seed = fract(sin(vec3(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(419.2, 371.9)))) * 43758.5);
		float beat = time * (0.9 + seed.z * 0.5) + seed.z * 13.0;
		float age = fract(beat);
		vec2 middle = 0.3 + 0.4 * fract(seed.xy + floor(beat) * vec2(0.37, 0.71));
		float ring = abs(length(fract(spot) - middle) - age * 0.3);
		total += smoothstep(0.045, 0.0, ring) * (1.0 - age) * step(seed.x, rainfall * 1.2);
	}
	return min(total, 1.0);
}
