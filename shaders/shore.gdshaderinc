// Where water meets land. MapShore tells every shader where a map's water lies,
// so the water and everything it touches agree about one moving waterline.

global uniform sampler2D shore_map : repeat_disable, filter_linear; // Red is the water's height, green how near it is, 0 to 1.
global uniform vec4 shore_area; // West and north edge, and 1 / size. All 0 when a map has no water.

const float LAP_REACH = 0.05; // Metres the water rises and falls against the land.

// How far the water has crept up the shore here, in metres. Each stretch keeps its own time.
float lap_at(sampler2D noise_picture, vec2 at, float time) {
	float own_time = textureLod(noise_picture, at * 0.045, 0.0).r * 16.0;
	return LAP_REACH * (0.62 * sin(time * 1.15 + own_time) + 0.38 * sin(time * 1.9 + own_time * 1.7 + at.x * 0.8));
}

// What the water does to land at this place. x is how soaked it is: 1 under water and at its edge,
// less and less above it. y is how much it can shine: only damp ground clear of the waves.
vec2 shore_at(sampler2D noise_picture, vec3 place) {
	vec2 uv = (place.xz - shore_area.xy) * shore_area.zw;
	if (shore_area.z <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return vec2(0.0);
	}
	vec2 water = textureLod(shore_map, uv, 0.0).rg;
	if (water.g <= 0.0) {
		return vec2(0.0);
	}
	float above = place.y - water.r;
	// Damp creeps up unevenly.
	float uneven = (textureLod(noise_picture, place.xz * 0.21, 0.0).r - 0.5) * 0.3 + (textureLod(noise_picture, place.xz * 0.9, 0.0).r - 0.5) * 0.12;
	float height = above + uneven * smoothstep(LAP_REACH, 0.25, above);
	float soaked = (1.0 - smoothstep(LAP_REACH, 0.4, height)) * water.g;
	return vec2(soaked, soaked * smoothstep(LAP_REACH, LAP_REACH * 3.0, above));
}
