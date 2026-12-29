shader_type spatial;
// A window with a painted room behind it. There is no real room: each pixel works out which wall, floor
// or piece of furniture its line of sight would meet, so the room shifts correctly as you walk past.
// From FAR_FROM metres on it is only a glow. ROUGHNESS stays low so the outline pass leaves it alone.

#include "res://shaders/window.gdshaderinc"
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif

const float FAR_FROM = 20.0;
const float FAR_TO = 32.0;

uniform vec3 daylight : source_color = vec3(0.6); // Set by Atmosphere, through MapWindows.
uniform float lamps = 1.0; // How dark it is out: more lamps are lit as this goes from 0 to 1.
uniform vec3 lamp_color : source_color = vec3(1.0, 0.66, 0.32);

const vec3 WALLS[6] = {vec3(0.42, 0.3, 0.2), vec3(0.36, 0.33, 0.25), vec3(0.24, 0.3, 0.27),
		vec3(0.4, 0.22, 0.17), vec3(0.27, 0.29, 0.36), vec3(0.45, 0.38, 0.27)};

float block(vec2 at, vec2 middle, vec2 reach, float soft) {
	vec2 inside = smoothstep(vec2(-soft), vec2(soft), reach - abs(at - middle));
	return inside.x * inside.y;
}

// Rooms: 0 home, 1 store, 2 workshop, 3 empty.
vec3 room_at(vec2 at, vec3 ray, float lit, float pixel) {
	int kind = int(extra.a + 0.5);
	vec3 one = chance(vec2(wear.r * 811.0, 3.0));
	vec3 two = chance(vec2(wear.r * 577.0, 11.0));
	float deep = 2.2 + 1.6 * one.x;
	float half_wide = max(size.x * 0.5 + 0.35, 1.3 + 0.6 * one.y);
	float middle = (one.z - 0.5) * (half_wide - size.x * 0.5) * 1.2;
	float top = size.y * 0.5 + 0.35 + 0.3 * two.x;
	float foot = -size.y * 0.5 - (size.y > 1.6 ? 0.1 : 0.9);

	// Where the line of sight ends. `ray` goes one metre deeper for each step.
	float to_side = ((ray.x > 0.0 ? middle + half_wide : middle - half_wide) - at.x) / ray.x;
	float to_level = ((ray.y > 0.0 ? top : foot) - at.y) / ray.y;
	float far = min(deep, min(to_side, to_level));
	vec3 end = vec3(at + ray.xy * far, far);
	float soft = pixel * (eye.z + far) / eye.z;

	vec3 wall = WALLS[int(two.y * 5.99)] * (kind == 3 ? 0.6 : 1.0);
	float grain = texture(noise, vec2(end.x + end.z, end.y) * 0.4 + one.xy).r;
	vec3 color;
	vec3 gaps = vec3(half_wide - abs(end.x - middle), min(end.y - foot, top - end.y), deep - end.z);
	float corner;
	if (far == to_level) {
		float board = end.x * 5.0 + 50.0;
		color = ray.y > 0.0 ? wall * 0.6 : vec3(0.3, 0.2, 0.13) * (0.75 + 0.5 * chance(vec2(floor(board), 5.0)).x);
		color *= mix(1.0, 0.6, smoothstep(0.42, 0.49, abs(fract(board) - 0.5)) * step(ray.y, 0.0));
		corner = min(gaps.x, gaps.z);
	} else {
		bool back = far == deep;
		float along = back ? end.x : end.z;
		color = wall * (two.z > 0.5 ? 1.0 : 0.88 + 0.24 * step(0.5, fract(along * 3.0)));
		color = mix(color, vec3(0.2, 0.13, 0.08), smoothstep(-soft, soft, foot + 0.85 - end.y) * 0.6); // Panelling.
		corner = min(gaps.y, back ? gaps.x : gaps.z);
		if (back) {
			vec2 on_wall = end.xy - vec2(middle, foot);
			float side = one.x > 0.5 ? 1.0 : -1.0;
			if (kind == 1 || kind == 2) { // Shelves of jars, boxes and tools.
				vec2 shelf = vec2(on_wall.x * 4.5 + 40.0, (on_wall.y - 0.35) / 0.42);
				vec3 thing = chance(floor(shelf) + floor(one.x * 50.0));
				vec2 within = vec2(fract(shelf.x) - 0.5, fract(shelf.y));
				float there = block(within, vec2(0.0, 0.05 + thing.x * 0.35), vec2(0.18 + thing.y * 0.25, 0.05 + thing.x * 0.35), soft * 4.0);
				vec3 goods = mix(WALLS[int(thing.z * 5.99)] * 1.5, vec3(0.5, 0.46, 0.38), thing.y * 0.5);
				float shelves = block(on_wall, vec2(0.0, 1.2), vec2(half_wide * 0.8, 0.86), soft);
				vec3 filled = mix(wall * 0.45, goods, there * step(0.2, thing.y));
				filled = mix(filled, vec3(0.26, 0.17, 0.1), smoothstep(0.86, 0.9, within.y));
				color = mix(color, filled, shelves);
			} else {
				float door = block(on_wall, vec2(side * half_wide * 0.5, 0.95), vec2(0.4, 0.98), soft);
				color = mix(color, kind == 3 ? vec3(0.015) : vec3(0.2, 0.12, 0.07), door);
				if (kind == 0) {
					vec2 hung = vec2(-side * half_wide * 0.4, 1.5);
					color = mix(color, vec3(0.13, 0.08, 0.05), block(on_wall, hung, vec2(0.3, 0.23), soft));
					vec3 view = mix(vec3(0.25, 0.33, 0.24), vec3(0.6, 0.55, 0.42), smoothstep(-0.05, 0.05, on_wall.y - hung.y + 0.06 * sin(on_wall.x * 14.0)));
					color = mix(color, view, block(on_wall, hung, vec2(0.25, 0.18), soft));
				}
			}
		}
	}
	color *= 0.7 + grain * 0.6;
	color *= mix(0.45, 1.0, smoothstep(0.0, 0.4, corner));

	// One layer of furniture halfway in, with a lamp above it.
	float half_way = deep * 0.55;
	vec3 lamp = vec3(middle + (two.x - 0.5) * 0.5, top - 0.5, half_way);
	float glow = 0.0;
	if (half_way < far) {
		vec2 card = at + ray.xy * half_way - vec2(middle, foot);
		float crisp = pixel * (eye.z + half_way) / eye.z;
		vec3 wood = vec3(0.24, 0.15, 0.09) * (0.8 + grain * 0.5);
		float x = card.x - (one.y - 0.5) * 0.5;
		float solid = 0.0;
		vec3 paint = wood;
		if (kind == 3) { // Fallen beams and rubbish.
			float heap = 0.12 + 0.35 * texture(noise, vec2(card.x * 0.5 + one.x, 0.3)).r;
			solid = smoothstep(-crisp, crisp, heap - card.y);
			solid = max(solid, smoothstep(0.05 + crisp, 0.05 - crisp, abs(card.y - 0.9 - x * (one.z > 0.5 ? 0.7 : -0.7))));
			paint = wood * 0.6;
		} else if (kind == 1) { // A counter.
			solid = block(vec2(x, card.y), vec2(0.0, 0.48), vec2(half_wide * 0.6, 0.48), crisp);
		} else {
			solid = block(vec2(x, card.y), vec2(0.0, 0.74), vec2(0.6, 0.035), crisp);
			solid = max(solid, block(vec2(abs(x), card.y), vec2(0.5, 0.36), vec2(0.035, 0.38), crisp));
			float chair = max(block(vec2(x, card.y), vec2(-0.95, 0.5), vec2(0.03, 0.5), crisp), block(vec2(x, card.y), vec2(-0.77, 0.45), vec2(0.2, 0.03), crisp));
			solid = max(solid, max(chair, block(vec2(x, card.y), vec2(-0.6, 0.22), vec2(0.025, 0.22), crisp)));
		}
		color = mix(color, paint, solid);
		if (kind != 3) { // Something left standing on it.
			float level = kind == 1 ? 0.96 : 0.775;
			vec2 bottle = vec2(x - 0.25 + two.y * 0.4, card.y - level);
			float glassware = max(block(bottle, vec2(0.0, 0.09), vec2(0.04, 0.09), crisp), block(bottle, vec2(0.0, 0.2), vec2(0.014, 0.05), crisp));
			color = mix(color, vec3(0.13, 0.22, 0.13), glassware);
			color = mix(color, vec3(0.5, 0.44, 0.34), block(vec2(x + 0.3, card.y - level), vec2(0.0, 0.04), vec2(0.1, 0.04), crisp));
			end = mix(end, vec3(card + vec2(middle, foot), half_way), max(solid, glassware));
			vec2 hanging = at + ray.xy * half_way - lamp.xy;
			color = mix(color, vec3(0.05), block(hanging, vec2(0.0, 0.32), vec2(0.008, 0.25), crisp));
			color = mix(color, vec3(0.16, 0.2, 0.18), block(hanging, vec2(0.0, 0.07), vec2(0.15 - clamp(hanging.y, 0.0, 0.14) * 0.8, 0.05), crisp));
			glow = smoothstep(0.055 + crisp, 0.055 - crisp, length(hanging + vec2(0.0, 0.01))) + 0.12 * exp(-dot(hanging, hanging) * 9.0);
		}
	}

	vec3 apart = end - lamp;
	float flicker = 1.0 + 0.05 * sin(TIME * 7.0 + wear.r * 90.0) * sin(TIME * 3.1 + wear.r * 40.0);
	vec3 light = lamp_color * lit * flicker * (0.35 + 2.6 / (1.0 + 1.3 * dot(apart, apart)));
	light += daylight * (0.05 + 0.6 * exp(-end.z * 0.7));
	color = color * light + lamp_color * glow * lit * 1.8;

	// Curtains just behind the glass.
	if (kind == 0 && two.z > 0.25) {
		vec2 cloth = at + ray.xy * 0.07;
		float drawn = size.x * (0.1 + 0.22 * two.z) * (1.0 + 0.12 * sin(cloth.y * 3.0 + one.x * 6.0));
		float hides = smoothstep(-pixel, pixel, drawn - (size.x * 0.5 - abs(cloth.x)));
		float folds = 0.75 + 0.25 * sin(cloth.x * 70.0 + sin(cloth.y * 4.0));
		vec3 dye = WALLS[int(one.y * 5.99)] * 1.25;
		color = mix(color, dye * folds * (daylight * 0.55 + lamp_color * lit * 0.55), hides);
	}
	return color;
}

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && is_cut_away(world_position, CAMERA_POSITION_WORLD, FRAGCOORD.xy, false)) {
		discard;
	}
#endif
	float pixel = max(length(fwidth(spot)) * 0.6, 0.0002);
	float away = length(eye);
	Glass glass = glass_at(pixel);
	float lit = smoothstep(extra.r, extra.r + 0.08, lamps * 1.08);
	float far = smoothstep(FAR_FROM, FAR_TO, away);
	vec3 behind = lamp_color * vec3(0.4, 0.33, 0.27) * lit + daylight * 0.05;
	if (far < 1.0) {
		vec3 ray = vec3(spot, 0.0) - vec3(eye.xy, max(eye.z, 0.02));
		ray /= -ray.z;
		ray.xy += glass.wet * 0.25; // Drops bend the view.
		ray.xy += vec2(lessThan(abs(ray.xy), vec2(0.0001))) * 0.0002;
		behind = mix(room_at(spot, ray, lit, pixel), behind, far);
	}
	float slant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float streak = smoothstep(0.45, 0.65, texture(noise, vec2(spot.x + spot.y * 0.6, 0.2) * 0.45 + wear.r).r);
	float clean = (1.0 - glass.cover) * (1.0 - glass.hole);
	vec3 sheen = water_sheen * (0.07 + 0.1 * streak + 0.7 * slant + glass.wet * 0.25) * clean;
	ALBEDO = mix(glass.color * glass.cover, vec3(0.7, 0.8, 0.8), glass.edge * 0.7);
	// Lamplight still glows through dirt and frost.
	EMISSION = behind * (1.0 - glass.cover * 0.8) * (1.0 - glass.edge * 0.5) + glass.color * lamp_color * glass.cover * lit * 0.12 + sheen;
	ROUGHNESS = 0.08;
	SPECULAR = 0.5 * clean;
	band_jitter = 0.0;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
