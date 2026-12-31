// The body of river.gdshader, stream.gdshader and lake.gdshader. STREAM winds in any direction and has rapids. LAKE is still water that reaches the horizon: wind ruffles it in patches.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/shore.gdshaderinc"

global uniform vec3 water_sheen;
#ifdef LAKE
global uniform vec3 sun_way;
#include "res://shaders/swell.gdshaderinc"
uniform float waves = 0.0; // How high the swell is. 0 leaves the water flat.
uniform float swell_now = 0.0;
// Near the camera a fine sheet of water takes the place of the coarse one, so waves can lift it (MapLake).
uniform vec4 fine_area = vec4(0.0); // Its middle and half its width. All 0 without one.
uniform sampler2D depths : repeat_disable, filter_linear; // Metres of water on the map, for the fine sheet.
uniform vec2 land_size = vec2(1.0);
uniform float depth_beyond = 5.0;
instance uniform float is_fine = 0.0;
varying float deep_here;
#endif

const int RINGS = 32; // Same as WaterRipples.RINGS.
const int WAKES = 6; // Same as WaterRipples.WAKES.
const int TRAIL = 16; // Same as WaterRipples.TRAIL.
const float WAKE_LIFE = 2.1;
const float TOP_CURRENT = 2.0; // Same as MapRiver.TOP_CURRENT.
const float CYCLE = 1.6; // Seconds before a carried pattern starts afresh.

uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 deep_color : source_color = vec3(0.09, 0.36, 0.42);
uniform float murk = 0.7; // How quickly the bed fades with depth. 0 is clear as glass.
uniform float choppiness = 1.0;
// The world mirrored in the surface, drawn by WaterMirror.
uniform sampler2D reflection : repeat_disable, filter_linear;
uniform float reflection_amount = 0.0;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

// Rings from characters: place x and z, moment of birth, strength.
uniform vec4 rings[RINGS];
uniform float now = 0.0;
uniform float ring_life = 2.6;
// The path of each moving character, newest point first: place x and z, moment, strength.
uniform vec4 trails[WAKES * TRAIL];

varying vec3 world_position;
#ifdef STREAM
varying vec4 flowing; // Current east and south, how much of a rapid it is, and how many metres it falls for each metre.
#endif

void vertex() {
#ifdef STREAM
	flowing = CUSTOM0;
#endif
#ifndef LAKE
	float lap = sin(UV.y * 2.1 - TIME * 2.6 + UV.x * 0.9) + sin(UV.y * 3.7 - TIME * 3.9 - UV.x * 1.6);
	// Small waves run down the current, higher where it is deeper.
	VERTEX.y += lap * mix(0.008, 0.026, smoothstep(0.1, 0.7, COLOR.r)) * choppiness;
#ifdef STREAM
	VERTEX.y += lap * CUSTOM0.z * 0.03 * COLOR.r; // Restless in the rapids.
#endif
#else
	vec2 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	deep_here = 1.0;
	if (is_fine > 0.5) {
		vec2 on_land = spot / land_size + 0.5;
		bool beyond = any(lessThan(on_land, vec2(0.0))) || any(greaterThan(on_land, vec2(1.0)));
		vec2 cells = vec2(textureSize(depths, 0));
		deep_here = beyond ? depth_beyond : textureLod(depths, (on_land * (cells - 1.0) + 0.5) / cells, 0.0).r;
		COLOR = vec4(clamp(deep_here, 0.0, 1.0), 0.0, 1.0, 0.0);
		UV = spot;
		UV2 = vec2(50.0, 0.0);
		vec2 out_from = abs(spot - fine_area.xy) / max(fine_area.z, 1.0);
		float lifted = 1.0 - smoothstep(0.6, 0.94, max(out_from.x, out_from.y));
		VERTEX.y += swell_at(spot, swell_now, 1.0).z * waves * lifted * smoothstep(0.1, 1.0, COLOR.r);
	}
#endif
	// Along the banks the whole edge creeps up the land and slips back.
	vec2 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y += lap_at(noise, place, TIME) * (1.0 - smoothstep(0.05, 0.4, COLOR.r)) * min(choppiness, 1.0);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 slope_of(vec2 at) {
	const float reach = 0.012;
	float here = texture(noise, at).r;
	return vec2(texture(noise, at + vec2(reach, 0.0)).r - here, texture(noise, at + vec2(0.0, reach)).r - here);
}

float distance_at(vec2 uv, mat4 unproject) {
	vec4 view = unproject * vec4(uv * 2.0 - 1.0, textureLod(depth_map, uv, 0.0).r, 1.0);
	return min(-view.z / view.w, 6000.0);
}

// Slope (xy) and crest brightness (z) of all rings spreading from characters.
vec3 character_rings(vec2 at, vec2 current) {
	vec3 total = vec3(0.0);
	for (int i = 0; i < RINGS; i++) {
		float age = now - rings[i].z;
		if (rings[i].w <= 0.0 || age < 0.0 || age > ring_life) {
			continue;
		}
		vec2 away = at - rings[i].xy - current * age * 0.5;
		float radius = length(away);
		float behind_front = radius - 0.12 - age * 0.85;
		float width = 0.16 + age * 0.12;
		if (abs(behind_front) > width * 2.2) {
			continue;
		}
		float fade = 1.0 - age / ring_life;
		float swell = exp(-behind_front * behind_front / (width * width)) * fade * fade * rings[i].w / (1.0 + radius * 0.5);
		float wave = behind_front * 17.0;
		total.xy += away / max(radius, 0.05) * sin(wave) * swell;
		total.z += max(cos(wave), 0.0) * swell;
	}
	return total;
}

// Water pushed aside by moving characters. The crest stands just ahead of them and spreads
// away from the path they took, which makes a bow wave with a V behind it that follows turns.
// Returns slope (xy), crest (z) and churned water along the path (w).
vec4 bow_waves(vec2 at, vec2 current) {
	vec4 total = vec4(0.0);
	for (int w = 0; w < WAKES; w++) {
		vec4 head = trails[w * TRAIL];
		if (now - head.z > WAKE_LIFE || distance(at, head.xy) > 15.0) {
			continue;
		}
		// Only the outer edge of all the water pushed so far has a crest, so look for that edge.
		float edge = 1e6;
		vec4 nearest = vec4(0.0); // Way outward, age, strength.
		for (int i = 0; i < TRAIL - 1; i++) {
			vec4 a = trails[w * TRAIL + i];
			vec4 b = trails[w * TRAIL + i + 1];
			if (a.w <= 0.0 || b.w <= 0.0 || now - a.z > WAKE_LIFE) {
				continue;
			}
			vec2 from = a.xy + current * (now - a.z) * 0.4;
			vec2 to = b.xy + current * (now - b.z) * 0.4;
			vec2 path = to - from;
			float along = clamp(dot(at - from, path) / max(dot(path, path), 0.0001), 0.0, 1.0);
			vec2 away = at - from - path * along;
			float age = now - mix(a.z, b.z, along);
			float push = mix(a.w, b.w, along);
			float fade = clamp(1.0 - age / WAKE_LIFE, 0.0, 1.0);
			float radius = length(away);
			float ahead = radius - 0.55 - age * mix(0.6, 1.3, push);
			if (ahead < edge) {
				edge = ahead;
				nearest = vec4(away / max(radius, 0.05), age, push);
			}
			total.w = max(total.w, smoothstep(0.45, 0.1, radius) * fade * fade * push);
		}
		if (edge > 2.0) {
			continue;
		}
		float bow = exp(-nearest.z * 5.0); // Highest right in front of the character.
		float fade = clamp(1.0 - nearest.z / WAKE_LIFE, 0.0, 1.0);
		float width = 0.13 + nearest.z * 0.1 + bow * 0.05;
		// Steep on the outside, with a long back.
		float side = edge / (width * (edge > 0.0 ? 1.0 : 1.7));
		float crest = exp(-side * side) * fade * nearest.w * (0.75 + 0.5 * bow);
		if (crest > total.z) {
			total.xyz = vec3(-nearest.xy * side * crest, crest);
		}
	}
	return total;
}

void fragment() {
	vec2 at = world_position.xz;
#ifdef LAKE
	if (is_fine > 0.5 ? deep_here < -0.6 : (fine_area.z > 0.0 && max(abs(at.x - fine_area.x), abs(at.y - fine_area.y)) < fine_area.z)) {
		discard;
	}
#endif
#ifdef STREAM
	vec2 current = flowing.xy;
#else
	vec2 current = vec2(UV2.y, -COLOR.a * TOP_CURRENT);
#endif
	float speed = length(current);
	float calm = COLOR.b;

	// Two copies of each pattern ride the current and take turns, so it never stretches or jumps.
	float beat = TIME / CYCLE + texture(noise, at * 0.05).r * 2.0;
	vec2 slope = vec2(0.0);
	float threads = 0.0;
	float specks = 0.0;
	for (int i = 0; i < 2; i++) {
		float phase = fract(beat + float(i) * 0.5);
		float share = 1.0 - abs(phase * 2.0 - 1.0);
		vec2 carried = at - current * (phase - 0.5) * CYCLE + float(i) * 3.7;
		slope += (slope_of(carried * 0.16) * 0.8 + slope_of(carried * 0.43 + 0.3)) * share;
		vec2 along = UV - vec2(0.0, speed * (phase - 0.5) * CYCLE) + float(i) * 5.3;
		threads += texture(brush, along * vec2(0.3, 0.07)).r * share;
		specks += texture(brush, along * vec2(0.55, 0.3) + 0.4).r * share;
	}
	slope *= (0.9 + speed * 0.8) * choppiness;
#ifdef LAKE
	// Wind touches the water in wide, drifting patches, with mirror-smooth water between them. Longer waves roll through it all.
	float touched = texture(noise, at * 0.0031 + vec2(TIME * 0.0016, TIME * 0.0007)).r * 0.65 + texture(noise, at * 0.011 - vec2(TIME * 0.0021, 0.0)).r * 0.35;
	float ruffled = smoothstep(0.44, 0.62, touched);
	slope *= mix(0.3, 1.15, ruffled);
	slope += (slope_of(at * 0.05 + vec2(TIME * 0.011, TIME * 0.017)) + slope_of(at * 0.031 - vec2(TIME * 0.009, -TIME * 0.008))) * mix(0.35, 0.8, ruffled) * choppiness;
	slope *= mix(1.0, 0.45, smoothstep(30.0, 260.0, length(VERTEX)));
	threads *= mix(0.94, 0.5, smoothstep(20.0, 60.0, length(VERTEX)));
	// The swell goes on as light and shade where the water is too far off to be lifted.
	float lift = 0.0;
	if (waves > 0.0) {
		float reaching = length(VERTEX);
		vec3 swell = swell_at(at, swell_now, 1.0 - smoothstep(60.0, 220.0, reaching)) * waves * smoothstep(0.1, 1.0, COLOR.r) * (1.0 - smoothstep(250.0, 1100.0, reaching) * 0.8);
		slope += swell.xy * 3.0;
		lift = swell.z / SWELL_MOST;
	}
#endif

	// Rings spread from where the waterfall lands.
	float roll = UV2.x * 4.2 - TIME * 4.0 + (specks - 0.5) * 2.0;
	float fall_rings = exp(-UV2.x * 0.25) * step(UV2.x, 30.0);
	slope += normalize(vec2(UV.x, -UV2.x) + 0.001) * sin(roll) * fall_rings * 0.35;

#ifdef LAKE
	vec3 wake = vec3(0.0);
	vec4 bow = vec4(0.0);
	if (length(VERTEX) < 45.0) { // Most of a lake is too far off for anyone's wake.
		wake = character_rings(at, current);
		bow = bow_waves(at, current);
	}
#else
	vec3 wake = character_rings(at, current);
	vec4 bow = bow_waves(at, current);
#endif
	slope += wake.xy * 0.8;
	slope = slope * (1.0 - bow.z * 0.6) + bow.xy * 1.3;

#ifdef STREAM
	vec3 flat_up = normalize(vec3(flowing.xy / max(speed, 0.01) * flowing.w, 1.0).xzy); // Falling water leans downstream.
#else
	const vec3 flat_up = vec3(0.0, 1.0, 0.0);
#endif
	vec3 up = normalize(vec3(-slope.x, 0.0, -slope.y) + flat_up);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	// Looking down into it one sees the bed, looking along it the world mirrored, and every angle between is a step between.
	// Small ripples count only half here, or whole patches would flip from one to the other.
	vec3 level = normalize(mix((VIEW_MATRIX * vec4(flat_up, 0.0)).xyz, NORMAL, 0.5));
	float grazing = 1.0 - clamp(dot(level, VIEW), 0.0, 1.0);
	float mirror = 0.04 + 0.84 * grazing * grazing;
#ifdef LAKE
	// The side of a wave that leans toward the eye shows the water's own color, its back the sky.
	if (waves > 0.0) {
		vec3 to_eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		mirror *= clamp(0.86 - dot(slope, normalize(to_eye.xz + 0.0001)) * 2.2, 0.25, 1.1);
	}
#endif

	// Look through the surface. Ripples bend the view, more so in deeper water.
	float surface = -VERTEX.z;
	float straight = distance_at(SCREEN_UV, INV_PROJECTION_MATRIX) - surface;
	vec2 bend = (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xy * vec2(1.0, -1.0);
	bend *= 0.3 * clamp(straight, 0.0, 0.7) / max(surface, 1.0);
	vec2 bent_uv = clamp(1.0 - abs(1.0 - abs(SCREEN_UV + bend)), vec2(0.001), vec2(0.999));
	float through = distance_at(bent_uv, INV_PROJECTION_MATRIX) - surface;
	if (through < 0.0) { // That spot is in front of the water, so do not bend toward it.
		bent_uv = SCREEN_UV;
		through = straight;
	}
	through = max(through, 0.0) * length(VERTEX) / max(surface, 0.01);
	// Shallows stay clear, so plants and fish keep their colors; the murk closes in with depth.
	vec3 clear = exp(-vec3(0.95, 0.46, 0.40) * through * murk * mix(0.42, 1.0, smoothstep(1.0, 5.5, through)));
	vec3 bed = textureLod(picture, bent_uv, 0.0).rgb;
	// Light gathered by the ripples dances over the bed.
	vec3 looking = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	vec2 floor_at = at + looking.xz * through;
	float web = texture(noise, floor_at * 0.2 + vec2(TIME * 0.025, -TIME * 0.05)).r
			- texture(noise, floor_at * 0.23 - vec2(TIME * 0.03, TIME * 0.02) + 0.5).r;
	bed *= 0.92 + 0.75 * smoothstep(0.07, 0.0, abs(web)) * smoothstep(0.15, 0.6, through) * (1.0 - smoothstep(12.0, 30.0, surface));

	// Foam: threads on the current, around stones, under the waterfall, and wherever something breaks the surface.
	float foam = smoothstep(0.63, 0.72, threads + speed * 0.05) * 0.32 * (1.0 - calm * 0.6);
#ifdef STREAM
	// White water where it falls over stones, in strands that run with it.
	foam = max(foam, smoothstep(0.36, 0.78, flowing.z * 0.52 + (threads - 0.5) * 1.9 + (specks - 0.5) * 0.6) * 0.85 * smoothstep(0.0, 0.3, flowing.z));
#endif
	foam = max(foam, smoothstep(0.45, 0.8, COLOR.g + (specks - 0.5) * 1.4) * 0.9);
	foam = max(foam, smoothstep(4.2, 0.8, UV2.x + (specks - 0.5) * 4.0));
	foam = max(foam, smoothstep(0.55, 0.9, sin(roll) * fall_rings) * 0.4);
	foam = max(foam, smoothstep(0.16, 0.05, straight + (specks - 0.5) * 0.18) * 0.12);
	// Small waves roll in over the shallows, break into lace, and leave a thin edge of it on the land.
	float shallow = max(straight, 0.0) * length(VERTEX) / max(surface, 0.01) * max(dot(-looking, flat_up), 0.0);
	float lace = texture(brush, at * 0.9 + slope * 0.12).r * 0.6 + texture(noise, at * 1.7).r * 0.4;
	float roller = sin(shallow * 34.0 + TIME * 1.7 + texture(noise, at * 0.045).r * 16.0);
	float breaking = smoothstep(0.45, 1.0, roller) * smoothstep(0.24, 0.08, shallow) * smoothstep(0.5, 0.66, lace) * 0.4;
	breaking = max(breaking, smoothstep(0.035, 0.008, shallow) * smoothstep(0.5, 0.66, lace) * 0.4);
	foam = max(foam, breaking * (1.0 - smoothstep(30.0, 60.0, surface)));
	foam = max(foam, smoothstep(0.35, 0.95, wake.z + (specks - 0.5) * 0.5) * 0.7);
	foam = max(foam, smoothstep(0.45, 0.95, bow.z + (specks - 0.5) * 2.2) * 0.85);
	foam = max(foam, smoothstep(0.4, 1.0, bow.w + (specks - 0.5) * 1.3) * 0.45);
#ifdef LAKE
	// A few of the highest crests break where the wind touches the water.
	foam = max(foam, smoothstep(0.62, 1.0, lift + (specks - 0.5) * 1.1) * ruffled * 0.4 * (1.0 - smoothstep(60.0, 200.0, surface)));
#endif
	foam = clamp(foam, 0.0, 1.0);

	// A thin sheet of water shows the dark, wet bed rather than the sky.
	mirror *= mix(0.35, 1.0, smoothstep(0.02, 0.25, shallow));
	float solid = 1.0 - dot(clear, vec3(0.333));
	// Over a near bed the light comes back out of the water, bright and turquoise.
	vec3 body = mix(mix(deep_color, vec3(0.10, 0.62, 0.58), 0.55), deep_color, smoothstep(0.4, 3.6, through));
	ALBEDO = mix(body * solid * (1.0 - mirror), vec3(0.85, 0.92, 0.95), foam * 0.85);
	EMISSION = bed * clear * (1.0 - mirror) * (1.0 - foam * 0.85);
	vec3 above = water_sheen * (1.0 + clamp(slope.x + slope.y, -0.5, 0.8));
	if (reflection_amount > 0.0 && UV2.x < 99.5) { // The brook on the heights lies in another plane.
		// Ripples pull the reflection about, mostly up and down, as on real water.
		vec2 pull = (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xy * vec2(0.05, 0.11);
#ifdef LAKE
		pull *= 1.0 + min(waves, 1.5) * 0.7;
#endif
		vec2 seen = clamp(1.0 - abs(1.0 - abs(vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + pull)), vec2(0.002), vec2(0.998)); // Folded back at the edges, or they smear.
		// Capped, so the mirrored sun or moon sparkles instead of bloom swallowing whoever stands there.
		above = mix(above, min(textureLod(reflection, seen, 0.0).rgb, vec3(1.4)), reflection_amount);
	}
#ifdef LAKE
	// Ruffled water far off mirrors the open sky instead of the mountains, which draws bright bands across the lake.
	above = mix(above, water_sheen * 1.15, ruffled * smoothstep(40.0, 300.0, surface) * 0.4);
	// The sun breaks into sparks on the small waves.
	vec2 spark = slope * 2.4 + (vec2(texture(noise, at * 0.9 + TIME * 0.05).r, texture(noise, at * 0.83 - TIME * 0.06 + 0.4).r) - 0.5) * 0.7;
	vec3 toward = reflect(looking, normalize(vec3(-spark.x * 0.5, 1.0, -spark.y * 0.5)));
	above += water_sheen * (waves > 0.0 ? 2.6 : 5.0) * smoothstep(waves > 0.0 ? 0.992 : 0.988, 0.999, dot(toward, normalize(sun_way))) * smoothstep(0.02, 0.2, normalize(sun_way).y + 0.1);
#endif
	EMISSION += above * mirror * (1.0 - foam * 0.75);
	EMISSION += body * solid * dot(water_sheen, vec3(0.5)) * (1.0 - foam);
#ifdef LAKE
	// Light shines through the crests, and the hollows between them lie darker.
	EMISSION *= 1.0 + clamp(lift, -1.0, 1.0) * 0.26;
	EMISSION += vec3(0.10, 0.62, 0.55) * dot(water_sheen, vec3(0.33)) * smoothstep(0.0, 0.8, lift) * 0.30 * (1.0 - foam);
#endif
	EMISSION += water_sheen * clamp(wake.z + bow.z * 0.35, 0.0, 1.0) * 0.55;
	if (rainfall > 0.0) {
		float near = 1.0 - smoothstep(10.0, 28.0, length(VERTEX));
		EMISSION += water_sheen * rain_rings(at * 0.8, TIME) * near * 1.1;
	}
	// The water thins out to nothing where it meets the bank.
	ALPHA = smoothstep(0.0, 0.05, straight) * smoothstep(0.0, 0.05, shallow + foam * 0.02);
#ifdef STREAM
	ALPHA *= COLOR.a; // Gone by the time it is part of the lake.
#endif
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	band_jitter = (specks - 0.5) * 0.4;
	cloud_shade = cloud_shadow_at(noise, at, TIME);
}
