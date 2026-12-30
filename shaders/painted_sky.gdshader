shader_type sky;
// A painted sky: color gradient, sun or moon, towering clouds, high wisps and stars.

uniform vec3 top_color : source_color = vec3(0.25, 0.32, 0.56);
uniform vec3 middle_color : source_color = vec3(0.8, 0.55, 0.6);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.7, 0.42);
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.7, 0.4);
uniform float sun_glow = 1.0;
uniform float sun_size = 1.0;
uniform vec3 cloud_light_color : source_color = vec3(1.0, 0.85, 0.7);
uniform vec3 cloud_shadow_color : source_color = vec3(0.5, 0.42, 0.6);
uniform float cloud_cover = 0.5;
uniform float cloud_speed = 1.0;
uniform float stars = 0.0;
uniform float overcast = 0.0;
uniform float puffy = 0.0; // 1 has clouds made of clear, round puffs, like the trees' leaves (`puffy_clouds` in Surroundings).
// Skies with depth (`cloud_flocks`, `cloud_towers`, `cloud_streaks` and `smog` in Surroundings).
uniform float flocks = 0.0; // Single clouds at two heights, from specks at the horizon to great ones overhead.
uniform float towers = 0.0; // Share of the heaped clouds that rise into towers. Others then lie flat.
uniform float streaks = 0.0; // High ice clouds, drawn out and curled by the wind.
uniform float smog = 0.0; // Dirty air over a city, lit from below.
uniform vec3 smog_color : source_color = vec3(0.7, 0.45, 0.3);
uniform float flash = 0.0;
uniform vec3 flash_direction = vec3(0.0, 0.0, -1.0);
// What lights the shade from above, from the side and from below (`sky_light` in Surroundings). Nobody sees it as a picture.
uniform vec3 shade_above = vec3(0.5);
uniform vec3 shade_beside = vec3(0.5);
uniform vec3 shade_below = vec3(0.5);
uniform vec3 shade_sunward = vec3(0.0); // Added on the side of the sun.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

float puffs(vec2 at) {
	return textureLod(noise, at, 0.0).r * 0.62
			+ textureLod(noise, at * 2.7 + 0.3, 0.0).r * 0.26
			+ textureLod(brush, at * 3.0, 1.0).r * 0.12;
}

// Cloud banks standing on the horizon. at.x wraps once around the whole sky.
float bank(vec2 at) {
	float limit = mix(0.62, 0.3, cloud_cover) + smoothstep(0.05, 0.6, at.y) * 0.3;
	return puffs(vec2(at.x * 2.0, at.y * 0.9)) - limit;
}

float hash(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float luck(float seed) {
	return fract(sin(seed * 127.1) * 43758.5453);
}

// How thick a flock's clouds are at a place on their ceiling. Below 0 is open sky.
float flock_at(vec2 at, float limit) {
	vec2 bend = vec2(textureLod(noise, at * 0.11 + 0.4, 0.0).r, textureLod(noise, at * 0.11 + 0.9, 0.0).r) - 0.5;
	float body = textureLod(noise, at * vec2(0.13, 0.17) + bend * 0.16, 0.0).r;
	float knobs = textureLod(noise, at * 0.47 + bend * 0.3, 0.0).r;
	float rags = textureLod(noise, at * 1.45, 0.0).r;
	return body * 0.74 + knobs * 0.2 + rags * 0.06 - limit;
}

// Clouds spread over a flat ceiling, so that they shrink and crowd together toward the horizon: that is what makes a sky look deep.
vec4 flock(vec3 dir, vec3 sun, float size, vec2 drift_by, float seed) {
	float up = max(dir.y, 0.0);
	vec2 over = dir.xz / (up + 0.09);
	vec2 at = over * size + drift_by + seed;
	float limit = mix(0.66, 0.5, cloud_cover);
	float thick = flock_at(at, limit);
	float solid = smoothstep(0.0, mix(0.03, 0.012, smoothstep(0.1, 0.5, up)), thick);
	if (solid <= 0.0) {
		return vec4(0.0);
	}
	// What lies above it on the picture, and toward the sun: where that is thinner, light gets in.
	vec2 higher = -normalize(over + 0.0001);
	vec2 sunward = sun.xz / max(length(sun.xz), 0.001);
	float above = flock_at(at + (higher * 0.75 + sunward * 0.45) * 0.42 * mix(1.7, 1.0, up), limit);
	float facing = (thick - above) * 9.0 - max(thick, 0.0) * 1.6 + 0.12;
	float middle_step = smoothstep(-0.34, 0.06, facing);
	float bright_step = smoothstep(0.0, 0.42, facing);
	vec3 color = mix(cloud_shadow_color, mix(cloud_shadow_color, cloud_light_color, 0.7) * 1.08, middle_step);
	color = mix(color, cloud_light_color * 1.28, bright_step);
	float toward = max(dot(dir, sun), 0.0);
	color += sun_glow_color * (1.0 - smoothstep(0.0, 0.07, thick)) * pow(toward, 4.0) * 1.1 * sun_glow; // Thin edges let the sun through.
	color = mix(horizon_color, color, smoothstep(0.02, 0.3, up) * 0.85 + 0.1);
	return vec4(color, solid * smoothstep(0.035, 0.12, up));
}

// One row of heaped clouds. `count` of them stand around the sky, `low` above the horizon and about `size` wide, in radians.
// Returns their color, and how solid they are.
vec4 heaps(vec3 dir, vec3 sun, float count, float low, float size, float seed, float move) {
	float around = atan(dir.x, -dir.z) + move;
	float up = asin(clamp(dir.y, -1.0, 1.0));
	float width = TAU / count;
	float cell = floor(around / width);
	vec3 right = normalize(vec3(-dir.z, 0.0, dir.x));
	vec3 light = vec3(dot(sun, right), dot(sun, cross(right, dir)), -dot(sun, dir));
	float wobble = textureLod(noise, vec2(around, up) * 1.3 / size * 0.12, 0.0).r - 0.5;
	float ragged = textureLod(noise, vec2(around, up) * 0.62 / size, 0.0).r - 0.5;
	float nearest = -1.0;
	vec3 normal = vec3(0.0, 1.0, 0.0);
	float solid = 0.0;
	float body_high = 0.0;
	for (int offset = -1; offset <= 1; offset++) {
		float id = mod(cell + float(offset), count) + seed;
		if (luck(id + 3.7) > mix(0.2, 1.0, cloud_cover)) {
			continue;
		}
		float middle = (cell + float(offset) + 0.5 + (luck(id) - 0.5) * 0.7) * width;
		float big = size * mix(0.55, 1.15, luck(id + 9.1));
		float base = low + (luck(id + 5.3) - 0.5) * size * 0.8;
		vec2 from = vec2((around - middle) * cos(up), up - base);
		float build = luck(id + 7.7);
		// Some rise into towers, some lie flat, the rest are heaps.
		float tall = 1.0 + towers * (build > 0.62 ? 1.25 : (build < 0.3 ? -0.45 : 0.0));
		from.y /= tall;
		from.x *= mix(1.0, 1.0 / sqrt(tall) * 1.05, towers) + max(tall - 1.0, 0.0) * 0.35 * smoothstep(0.2, 1.1, from.y / big);
		if (abs(from.x) > big * 1.7 || from.y < -big * 0.5 || from.y > big * 1.8) {
			continue;
		}
		for (int puff = 0; puff < 11; puff++) {
			float own = luck(id * 3.1 + float(puff) * 1.7);
			float other = luck(id * 1.9 + float(puff) * 2.3 + 0.5);
			// Large puffs in the middle, smaller ones toward the ends, some heaped on top.
			float place = (float(puff) / 10.0 * 2.0 - 1.0) * 1.05;
			float round_size = big * mix(0.5, 0.2, abs(place)) * mix(0.75, 1.2, own);
			float height = round_size * 0.55 + (1.0 - place * place) * big * other * 0.75;
			vec2 away = from - vec2(place * big + (other - 0.5) * big * 0.2, height);
			float reach = length(away) / round_size + wobble * 0.55 + ragged * 0.28;
			if (reach < 1.0) {
				float deep = sqrt(1.0 - reach * reach);
				float front = deep * round_size + (own - 0.5) * big * 0.25 - height * 0.12;
				if (front > nearest || solid == 0.0) {
					nearest = front;
					normal = normalize(vec3(away / round_size, deep) + vec3(from.x / big * 0.4, (from.y / big - 0.45) * 0.7, 0.2) * 0.6);
				}
				solid = max(solid, smoothstep(1.0, 0.965, reach) * smoothstep(-0.05, 0.06, from.y / big + ragged * 0.2));
				body_high = max(body_high, clamp(from.y / big, 0.0, 1.0));
			}
		}
	}
	if (solid <= 0.0) {
		return vec4(0.0);
	}
	float toward = max(dot(dir, sun), 0.0);
	// Tops look up into the light, undersides into the shade below, with soft steps between three tones.
	float facing = dot(normal, light) * 0.62 + normal.y * 0.42 + ragged * 0.12;
	float middle_step = smoothstep(-0.08, 0.16, facing);
	float bright_step = smoothstep(0.26, 0.5, facing);
	vec3 color = mix(cloud_shadow_color * mix(0.92, 1.05, body_high), mix(cloud_shadow_color, cloud_light_color, 0.62) * 1.06, middle_step);
	color = mix(color, cloud_light_color * 1.32, bright_step);
	color *= 0.93 + 0.14 * smoothstep(-0.7, 0.3, facing); // Puffs keep their round form in the shade too.
	color += sun_glow_color * pow(toward, 5.0) * (1.0 - smoothstep(0.0, 0.5, normal.z)) * 0.8 * sun_glow;
	color = mix(horizon_color, color, smoothstep(-0.02, 0.24, up) * 0.75 + 0.2);
	return vec4(color, solid);
}

void sky() {
	vec3 dir = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		vec3 soft = mix(shade_beside, shade_above, smoothstep(0.0, 0.8, dir.y));
		soft = mix(soft, shade_below, smoothstep(0.05, -0.45, dir.y));
		vec3 flat_sun = normalize(vec3(LIGHT0_DIRECTION.x, 0.12, LIGHT0_DIRECTION.z));
		COLOR = soft + shade_sunward * pow(max(dot(dir, flat_sun), 0.0), 2.0);
	} else {
	float up = max(dir.y, 0.0);
	vec3 color = mix(horizon_color, middle_color, smoothstep(0.0, 0.22, up));
	color = mix(color, top_color, smoothstep(0.12, 0.7, up));

	float toward = max(dot(dir, LIGHT0_DIRECTION), 0.0);
	float halo = pow(toward, 6.0) * 0.28 + pow(toward, 40.0) * 0.4 + pow(toward, 400.0) * 0.8;

	if (stars > 0.0) {
		vec3 cell = floor(dir * 170.0);
		float seed = hash(cell);
		vec3 inside = fract(dir * 170.0) - 0.5;
		float twinkle = 0.65 + 0.35 * sin(TIME * 1.5 + seed * 900.0);
		float star = step(0.994, seed) * smoothstep(0.45, 0.05, length(inside));
		color += vec3(0.8, 0.9, 1.0) * star * twinkle * stars * smoothstep(0.03, 0.3, up);
	}
	color += sun_glow_color * halo * sun_glow;
	float moon = min(stars, 1.0); // Moods with stars have a moon instead of a sun.
	float disc = smoothstep(1.0 - 0.0007 * sun_size, 1.0 - 0.0005 * sun_size, toward);
	color += sun_glow_color * disc * 5.0 * min(sun_glow, 1.0) * (1.0 - moon);
	if (moon * disc > 0.0) {
		// A pale face with gray seas, kept just too dim to bloom. The halo above is its glow.
		vec3 side = normalize(cross(LIGHT0_DIRECTION, vec3(0.0, 1.0, 0.0)));
		vec2 face = vec2(dot(dir, side), dot(dir, cross(side, LIGHT0_DIRECTION))) / sqrt(0.0012 * sun_size);
		float seas = smoothstep(0.42, 0.62, textureLod(noise, face * 0.09 + 0.37, 0.0).r);
		float craters = textureLod(brush, face * 0.22 + 0.1, 1.0).r - 0.5;
		vec3 surface = mix(vec3(0.94, 0.97, 1.0), sun_glow_color * 0.72, seas * 0.75) + craters * 0.12;
		surface *= 1.0 - 0.22 * pow(min(length(face), 1.0), 4.0);
		color = mix(color, min(surface, vec3(1.0)), disc * moon);
	}

	// High wisps.
	float drift = TIME * 0.0009 * cloud_speed;
	vec2 plane = dir.xz / (up + 0.16);
	float wisp = puffs(plane * vec2(0.05, 0.13) + vec2(drift * 2.0, 0.0));
	wisp = smoothstep(0.62 - cloud_cover * 0.3, 0.85 - cloud_cover * 0.25, wisp);
	wisp *= smoothstep(0.08, 0.35, up);
	vec3 wisp_color = mix(cloud_shadow_color, cloud_light_color, 0.45 + 0.55 * toward);
	color = mix(color, wisp_color, wisp * 0.6 * (1.0 - streaks));
	if (streaks > 0.0 && overcast < 0.95) {
		vec2 high = dir.xz / (up + 0.2) + vec2(drift * 6.0, 0.0);
		vec2 curl = vec2(textureLod(noise, high * 0.05, 0.0).r, textureLod(noise, high * 0.05 + 0.5, 0.0).r) - 0.5;
		vec2 along = vec2(high.x * 0.8 + high.y * 0.6, high.y * 0.8 - high.x * 0.6) + curl * 1.5;
		float veil = textureLod(noise, along * vec2(0.045, 0.2), 0.0).r * 0.65 + textureLod(noise, along * vec2(0.09, 0.75) + 0.3, 0.0).r * 0.35;
		float ice = smoothstep(0.53, 0.72, veil + cloud_cover * 0.06);
		ice *= ice * smoothstep(0.1, 0.4, up);
		color = mix(color, mix(wisp_color, cloud_light_color * 1.15, 0.6), ice * 0.8 * streaks);
	}

	// Towering banks, lit from the side facing the sun.
	float around = atan(dir.x, -dir.z) / TAU;
	vec2 at = vec2(around + drift * 0.33, up);
	float density = bank(at);
	float body = smoothstep(0.0, 0.035, density) * (1.0 - puffy);
	float sun_around = atan(LIGHT0_DIRECTION.x, -LIGHT0_DIRECTION.z) / TAU;
	vec2 to_sun = normalize(vec2(sun_around - around, LIGHT0_DIRECTION.y - up + 0.12) + 0.0001);
	float thickness = density - bank(at + to_sun * vec2(0.008, 0.045));
	float lit = smoothstep(-0.03, 0.07, thickness + (textureLod(brush, at * vec2(9.0, 3.0), 0.0).r - 0.5) * 0.05);
	vec3 cloud = mix(cloud_shadow_color, cloud_light_color * 1.35, lit);
	// Glowing edges near the sun.
	cloud += sun_glow_color * (1.0 - smoothstep(0.0, 0.1, density)) * pow(toward, 5.0) * 0.9 * sun_glow;
	cloud = mix(horizon_color, cloud, smoothstep(-0.05, 0.16, up));
	color = mix(color, cloud, body);
	if (flocks > 0.0 && dir.y > 0.03 && overcast < 0.95) {
		// The lower ones are larger and drift faster, so the two slide past each other.
		vec2 wind = vec2(0.8, 0.6) * drift * 26.0;
		vec4 upper = flock(dir, LIGHT0_DIRECTION, 1.9, wind * 0.55, 3.7);
		color = mix(color, mix(upper.rgb, color, 0.22), upper.a * 0.85 * flocks);
		vec4 lower = flock(dir, LIGHT0_DIRECTION, 1.05, wind, 11.3);
		color = mix(color, lower.rgb, lower.a * flocks);
	}
	if (puffy > 0.0 && dir.y > 0.0 && overcast < 0.95) {
		float move = drift * 1.6;
		vec4 far = heaps(dir, LIGHT0_DIRECTION, 23.0, 0.15, 0.115, 1.0, move * 0.6);
		vec4 near = heaps(dir, LIGHT0_DIRECTION, 10.0, 0.37, 0.19, 40.0, move);
		color = mix(color, mix(far.rgb, horizon_color, 0.25), far.a * puffy * 0.92);
		color = mix(color, near.rgb, near.a * puffy);
	}

	// A heavy cloud ceiling for bad weather.
	if (overcast > 0.0) {
		vec2 ceiling = dir.xz / (up + 0.13);
		float lumps = puffs(ceiling * 0.055 + vec2(drift * 5.0, drift * 8.0));
		float rolls = puffs(ceiling * vec2(0.13, 0.1) + vec2(drift * 9.0, lumps * 0.12));
		float heavy = smoothstep(0.34, 0.68, lumps * 0.6 + rolls * 0.4);
		vec3 gray = mix(mix(cloud_light_color, middle_color, 0.45) * 0.8, cloud_shadow_color * 0.7, heavy);
		gray += sun_glow_color * pow(toward, 5.0) * 0.12 * (1.0 - heavy);
		gray = mix(horizon_color * 0.85, gray, smoothstep(0.0, 0.28, up));
		color = mix(color, gray, smoothstep(0.0, 0.85, overcast));
	}
	if (smog > 0.0) {
		float fumes = textureLod(noise, vec2(around * 3.0 + drift * 4.0, up * 1.2), 0.0).r;
		float hang = exp(-up * mix(9.0, 4.0, fumes)) * smog;
		vec3 lit_smog = smog_color * (0.35 + 0.65 * dot(horizon_color, vec3(0.3, 0.59, 0.11))) + smog_color * min(stars, 1.0) * 0.12;
		color = mix(color, lit_smog, clamp(hang, 0.0, 0.9));
	}
	if (flash > 0.0) {
		float near_bolt = max(dot(normalize(vec3(dir.x, dir.y * 0.7, dir.z)), flash_direction), 0.0);
		color += (color * 1.2 + vec3(0.1, 0.12, 0.2)) * (0.25 + pow(near_bolt, 8.0) * 2.0) * flash;
	}
	COLOR = color;
	}
}
