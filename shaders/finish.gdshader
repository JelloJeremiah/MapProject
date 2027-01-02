shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Final pass over the whole picture: merges detail into dabs of paint, then adds thin outlines.

uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_map : hint_normal_roughness_texture, repeat_disable, filter_nearest;

uniform float paint_amount : hint_range(0.0, 1.0) = 0.7;
uniform int paint_radius = 3;
uniform int paint_taps = 3; // Looks along each side of a corner. Each one lies between points, so the card averages four of them for free.
uniform float outline_amount : hint_range(0.0, 1.0) = 0.5;
uniform vec3 outline_color : source_color = vec3(0.16, 0.1, 0.17);
uniform float outline_reach = 90.0; // Metres before outlines fade away. Shorter in fog.
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 ray_color = vec3(1.0, 0.8, 0.5);
uniform float ray_strength = 0.0;
uniform int ray_steps = 20;
uniform float mist = 0.0; // Thin layers of mist that lie on the land, one behind the other (`layered_mist` in Surroundings).
uniform vec3 mist_color : source_color = vec3(0.7, 0.75, 0.8);
uniform float mist_level = 0.0; // Height of the ground they lie on.
uniform float mist_depth = 0.0; // Foggy weather: 1 has deeper sheets that start nearer.
uniform float bands = 0.0; // Air that thickens in steps between 300 and 1200 m (`distance_mist` in Surroundings).
uniform vec3 band_color : source_color = vec3(0.6, 0.7, 0.85);
uniform float soft_rays = 0.0; // 1 has fewer, wider rays that melt into the air.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float rush = 0.0; // How strongly the edges streak past at great speed.

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float distance_at(vec2 uv, mat4 unproject) {
	vec4 view = unproject * vec4(uv * 2.0 - 1.0, textureLod(depth_map, uv, 0.0).r, 1.0);
	return min(-view.z / view.w, 6000.0);
}

// Kuwahara filter: each pixel takes the average color of its calmest neighboring corner.
vec3 painted(vec2 uv, vec2 texel) {
	vec3 best = vec3(0.0);
	float calmest = 1e9;
	float wide = float(paint_radius + 1) / float(paint_taps);
	for (int corner = 0; corner < 4; corner++) {
		vec2 side = vec2(corner % 2 == 0 ? -1.0 : 1.0, corner < 2 ? -1.0 : 1.0);
		vec3 sum = vec3(0.0);
		float light_sum = 0.0;
		float light_squares = 0.0;
		for (int y = 0; y < paint_taps; y++) {
			for (int x = 0; x < paint_taps; x++) {
				vec3 dab = textureLod(picture, uv + ((vec2(float(x), float(y)) + 0.5) * wide - 0.5) * side * texel, 0.0).rgb;
				float brightness = dot(dab, vec3(0.3, 0.59, 0.11));
				brightness = brightness / (1.0 + brightness);
				sum += dab;
				light_sum += brightness;
				light_squares += brightness * brightness;
			}
		}
		float count = float(paint_taps * paint_taps);
		float mean = light_sum / count;
		float variance = light_squares / count - mean * mean;
		if (variance < calmest) {
			calmest = variance;
			best = sum / count;
		}
	}
	return best;
}

// Shafts of light: walk from this pixel toward the sun and count how much open sky is on the way.
float light_shafts(sampler2D depths, vec2 uv, vec2 sun, vec2 pixel) {
	float jitter = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	vec2 stride = (sun - uv) * 0.92 / float(ray_steps);
	float total = 0.0;
	float weight = 1.0;
	float weights = 0.0;
	for (int i = 0; i < ray_steps; i++) {
		vec2 at = uv + stride * (float(i) + jitter);
		vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
		float open_sky = step(textureLod(depths, at, 0.0).r, 0.0000001) * inside.x * inside.y;
		total += open_sky * weight;
		weights += weight;
		weight *= 0.97;
	}
	return total / weights;
}

// How much mist lies between the eye and this place. Three sheets hang at growing distances, so hills and trees
// stand in front of each other like cut paper. Their upper edges roll and drift slowly.
float mist_before(vec3 place, vec3 eye, float away) {
	const float FROM[3] = {26.0, 85.0, 260.0};
	const float THICK[3] = {3.0, 9.0, 34.0};
	const float SHARE[3] = {0.38, 0.45, 0.4};
	const float WAVE[3] = {26.0, 18.0, 7.0}; // Rolls are smaller for the far sheets, or their upper edge would be one straight line.
	float clear = 1.0;
	for (int sheet = 0; sheet < 3; sheet++) {
		vec2 at = (eye.xz + (place.xz - eye.xz) * min(FROM[sheet] * 1.4 / max(away, 1.0), 1.0)) / (THICK[sheet] * WAVE[sheet]);
		float roll = textureLod(noise, at + TIME * 0.0016 * float(sheet + 1), 0.0).r;
		float top = mist_level + THICK[sheet] * (roll * 2.4 - 0.55 + mist_depth);
		float inside = 1.0 - smoothstep(top - THICK[sheet], top + THICK[sheet] * (0.6 + 0.9 * float(sheet)) + away * 0.07, place.y);
		clear *= 1.0 - smoothstep(FROM[sheet] * (1.0 - 0.6 * mist_depth), FROM[sheet] * 2.0, away) * inside * SHARE[sheet] * mist;
	}
	return 1.0 - clear;
}

// Air in clear steps on top of the even haze of `veil`: near things stand free, the middle sinks in, the far land is outlines.
// It lies thickest on the ground, so nothing far away shows its foot, and thinly before peaks, which have the haze already.
float bands_before(vec3 place, vec3 eye, float away) {
	const float FROM[3] = {300.0, 560.0, 950.0};
	const float SHARE[3] = {0.30, 0.36, 0.40};
	float wander = textureLod(noise, place.xz * 0.0011, 0.0).r - 0.5; // Or each step would draw a circle on open ground.
	float foot = 1.0 - smoothstep(0.0, 30.0 + away * 0.07, place.y - mist_level);
	float clear = 1.0;
	for (int band = 0; band < 3; band++) {
		float start = FROM[band] * (1.0 + wander * 0.35);
		clear *= 1.0 - smoothstep(start, start * 1.35, away) * SHARE[band] * mix(0.22, 1.0, foot) * bands;
	}
	return 1.0 - clear;
}

void fragment() {
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	vec3 color = textureLod(picture, SCREEN_UV, 0.0).rgb;
	if (paint_amount > 0.0 && paint_radius > 0) {
		// Strokes keep the same apparent size on any screen resolution.
		// Characters drawn in pencil mark themselves with a roughness of 0.75, and keep their fine lines.
		float pencil = 1.0 - step(0.08, abs(textureLod(normal_map, SCREEN_UV, 0.0).a - 0.75));
		color = mix(color, painted(SCREEN_UV, texel * VIEWPORT_SIZE.y / 1000.0), paint_amount * (1.0 - 0.9 * pencil));
	}

	// Speed: the picture is smeared away from the middle, more toward the edges. Characters stay sharp.
	float smear = 0.0;
	if (rush > 0.0) {
		vec2 out_from = SCREEN_UV - vec2(0.5, 0.47);
		smear = smoothstep(0.16, 0.62, length(out_from * vec2(1.0, 0.8))) * min(rush, 1.0);
		smear *= step(0.08, abs(textureLod(normal_map, SCREEN_UV, 0.0).a - 0.75));
		if (smear > 0.01) {
			float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			vec3 sum = vec3(0.0);
			float weights = 0.0;
			for (int i = 0; i < 12; i++) {
				vec2 at = SCREEN_UV - out_from * (float(i) + jitter) / 12.0 * 0.085 * rush;
				// Leave the character out, or they would trail over the ground.
				float weight = step(0.08, abs(textureLod(normal_map, at, 0.0).a - 0.75)) + 0.001;
				sum += textureLod(picture, at, 0.0).rgb * weight;
				weights += weight;
			}
			color = mix(color, sum / weights, smear);
		}
	}

	vec4 sun = PROJECTION_MATRIX * VIEW_MATRIX * vec4(sun_direction, 0.0);
	vec3 shafts = vec3(0.0);
	if (ray_strength > 0.0 && sun.w > 0.0) {
		vec2 sun_uv = sun.xy / sun.w * 0.5 + 0.5;
		vec2 apart = (SCREEN_UV - sun_uv) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
		float reach = exp(-dot(apart, apart) * 1.6) * smoothstep(0.0, 0.35, sun.w);
		if (reach > 0.01) {
			float open_air = light_shafts(depth_map, SCREEN_UV, sun_uv, FRAGCOORD.xy);
			// The sky is already bright, so shafts mostly show in front of the land.
			float in_front = textureLod(depth_map, SCREEN_UV, 0.0).r > 0.0000001 ? 1.0 : 0.25;
			float seen = mix(smoothstep(0.12, 0.95, open_air), open_air * open_air * 0.8, soft_rays);
			shafts = ray_color * seen * reach * in_front * ray_strength;
		}
	}

	vec2 step_size = texel * max(VIEWPORT_SIZE.y / 1080.0, 1.0);
	vec4 surface = textureLod(normal_map, SCREEN_UV, 0.0);
	float here = distance_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	if ((mist > 0.0 || bands > 0.0) && here < 5900.0) {
		vec4 seen_at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_map, SCREEN_UV, 0.0).r, 1.0);
		vec3 place = (INV_VIEW_MATRIX * vec4(seen_at.xyz / seen_at.w, 1.0)).xyz;
		float away = length(place - CAMERA_POSITION_WORLD);
		if (bands > 0.0 && away > 200.0) {
			// Lit windows and lamps shine through it at night.
			float shining = smoothstep(2.4, 5.0, max(color.r, max(color.g, color.b)) / max(max(band_color.r, max(band_color.g, band_color.b)), 0.02));
			color = mix(color, band_color, bands_before(place, CAMERA_POSITION_WORLD, away) * (1.0 - 0.8 * shining));
		}
		color = mix(color, mist_color, mist_before(place, CAMERA_POSITION_WORLD, away));
	}
	float depth_edge = 0.0;
	float normal_edge = 0.0;
	float drawable = step(0.5, surface.a);
	vec3 normal_here = surface.xyz * 2.0 - 1.0;
	vec2 directions[2] = {vec2(1.0, 0.0), vec2(0.0, 1.0)};
	for (int i = 0; i < 2; i++) {
		vec2 offset = directions[i] * step_size;
		float before = distance_at(SCREEN_UV - offset, INV_PROJECTION_MATRIX);
		float after = distance_at(SCREEN_UV + offset, INV_PROJECTION_MATRIX);
		depth_edge = max(depth_edge, (before + after - 2.0 * here) / here);
		vec4 a = textureLod(normal_map, SCREEN_UV - offset, 0.0);
		vec4 b = textureLod(normal_map, SCREEN_UV + offset, 0.0);
		drawable *= step(0.5, a.a) * step(0.5, b.a);
		normal_edge = max(normal_edge, 1.0 - dot(normal_here, normalize(a.xyz * 2.0 - 1.0)));
		normal_edge = max(normal_edge, 1.0 - dot(normal_here, normalize(b.xyz * 2.0 - 1.0)));
	}
	float line = max(smoothstep(0.03, 0.12, depth_edge), smoothstep(0.25, 0.7, normal_edge) * 0.7 * drawable);
	line *= step(0.5, surface.a) * exp(-here / outline_reach);
	line *= 1.0 - smear;
	line *= mix(1.0, 0.45, 1.0 - step(0.03, abs(surface.a - 0.75))); // Characters have outlines of their own.
	ALBEDO = mix(color, color * outline_color, line * outline_amount) + shafts;
}
