// Waves that lift the surface of a lake. scripts/map_kit/swell.gd does the same sum for boats and swimmers: change both together.
// Four trains of waves with rather pointed crests, from slightly different sides, so no pattern repeats.

const vec4 SWELL[4] = {vec4(0.86, 0.51, 10.0, 0.105), vec4(0.42, 0.91, 6.4, 0.075), vec4(0.99, -0.17, 4.2, 0.052), vec4(-0.36, 0.93, 2.8, 0.030)}; // Way, length, height.
const float SWELL_MOST = 0.262; // All heights together.

// Slope (xy) and height (z) in metres. `fine` fades out the short waves, which only shimmer far away.
vec3 swell_at(vec2 at, float time, float fine) {
	vec3 total = vec3(0.0);
	float gust = 0.78 + 0.22 * sin(at.x * 0.021 + at.y * 0.017 + time * 0.11);
	for (int i = 0; i < 4; i++) {
		vec2 way = SWELL[i].xy;
		float often = 6.28318 / SWELL[i].z;
		float bent = 0.9 * sin(dot(at, vec2(-way.y, way.x)) * often * 0.23 + float(i) * 1.7);
		float turn = dot(at, way) * often - time * sqrt(9.8 * often) * 0.62 + bent;
		float up = sin(turn) * 0.5 + 0.5;
		float high = SWELL[i].w * gust * (i < 2 ? 1.0 : fine);
		total.z += high * (2.0 * pow(up, 1.6) - 0.9);
		total.xy += way * (high * 1.6 * often * pow(up, 0.6) * cos(turn));
	}
	return total;
}
