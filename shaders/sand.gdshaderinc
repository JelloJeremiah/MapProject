// Dry ground, added by shaders that define SAND: ripples the wind leaves in sand, and clay that has dried
// and cracked. COLOR.a says how firm the ground is (1 has no ripples, 0 is loose sand). UV2.y is cracked clay.

const vec2 WIND_WAY = vec2(0.86, 0.51);

// Height of the ripples, about -0.5 to 0.5. They wander, fork and die out like real ones.
float ripple_height(sampler2D noise, vec2 at, float width) {
	// Long crests, nearly in line, that drift and fork a little.
	vec2 stretched = vec2(dot(at, WIND_WAY), dot(at, vec2(-WIND_WAY.y, WIND_WAY.x)) * 0.45) / width;
	vec2 bend = texture(noise, stretched * 0.009).rg + texture(noise, stretched * 0.035 + 0.4).rg * 0.3;
	float along = dot(at, WIND_WAY) / width + (bend.x - 0.6) * 5.0;
	float wave = fract(along);
	// A long gentle side toward the wind and a short steep one behind.
	float shape = smoothstep(0.0, 0.68, wave) * (1.0 - smoothstep(0.68, 1.0, wave));
	return (shape - 0.5) * smoothstep(0.35, 0.75, bend.y);
}

// Slope of the ripples in x and z, and their height.
vec3 ripples(sampler2D noise, vec2 at, float width) {
	float reach = width * 0.07;
	float here = ripple_height(noise, at, width);
	return vec3(ripple_height(noise, at + vec2(reach, 0.0), width) - here, ripple_height(noise, at + vec2(0.0, reach), width) - here, 0.0) / 0.07
			+ vec3(0.0, 0.0, here);
}

vec2 scatter(vec2 cell) {
	// Whole numbers only: the same cell must give exactly the same answer every time it is asked.
	uvec2 at = uvec2(ivec2(cell) + 40000);
	uint mixed = at.x * 1664525u + at.y * 22695477u + 1013904223u;
	mixed = ((mixed >> ((mixed >> 28u) + 4u)) ^ mixed) * 277803737u;
	mixed = (mixed >> 22u) ^ mixed;
	return vec2(float(mixed & 65535u), float(mixed >> 16u)) / 65535.0;
}

// Plates of dried clay: x and y point to the nearest crack, z is how far it is, w differs per plate.
vec4 clay_plates(vec2 at) {
	vec2 cell = floor(at);
	vec2 inside = at - cell;
	vec2 nearest = vec2(0.0);
	vec2 owner = vec2(0.0);
	float best = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 other = vec2(float(x), float(y));
			vec2 way = other + 0.1 + 0.8 * scatter(cell + other) - inside;
			float far = dot(way, way);
			if (far < best) {
				best = far;
				nearest = way;
				owner = cell + other;
			}
		}
	}
	float edge = 9.0;
	vec2 toward = vec2(0.0);
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 other = vec2(float(x), float(y));
			vec2 way = other + 0.1 + 0.8 * scatter(cell + other) - inside;
			vec2 apart = way - nearest;
			if (dot(apart, apart) > 0.0001) {
				vec2 out_way = normalize(apart);
				float gap = dot(0.5 * (nearest + way), out_way);
				if (gap < edge) {
					edge = gap;
					toward = out_way;
				}
			}
		}
	}
	return vec4(toward, edge, scatter(owner + 17.0).x);
}
