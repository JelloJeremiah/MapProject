// What window.gdshader (painted rooms) and window_clear.gdshader (true glass) share: panes, dust,
// cracks, holes, frost, snow, moss and rain. Everything is measured in metres on the glass.
// INSTANCE_CUSTOM: seed, dust, broken, growth. COLOR: lamp, frost, panes across + 8 * panes up, room.
// MapWindows fills these in. The glass is a square one metre wide, stretched to size.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

global uniform vec3 water_sheen; // Light from the sky, as smooth things mirror it.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 dust_color : source_color = vec3(0.45, 0.4, 0.33);
uniform vec3 moss_color : source_color = vec3(0.4, 0.5, 0.25);

varying flat vec4 wear;
varying flat vec4 extra;
varying flat vec2 size;
varying flat vec3 eye; // The camera, seen from the middle of the glass. Z points out of the house.
varying vec2 spot;
varying vec3 world_position;

void vertex() {
	wear = INSTANCE_CUSTOM;
	extra = COLOR;
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 from = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	eye = vec3(dot(from, MODEL_MATRIX[0].xyz) / size.x, dot(from, MODEL_MATRIX[1].xyz) / size.y,
			dot(from, normalize(MODEL_MATRIX[2].xyz)));
	spot = VERTEX.xy * size;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 chance(vec2 at) {
	vec3 mixed = fract(vec3(at.xyx) * vec3(0.1031, 0.1030, 0.0973));
	mixed += dot(mixed, mixed.yxz + 33.33);
	return fract((mixed.xxy + mixed.yzz) * mixed.zyx);
}

struct Glass {
	float hole; // No glass here.
	float edge; // Bright broken edges and cracks.
	float cover; // How far dirt, frost and snow hide what is behind.
	vec3 color; // Of that cover.
	float wet; // Running drops.
};

Glass glass_at(float pixel) {
	Glass glass = Glass(0.0, 0.0, 0.0, dust_color, 0.0);
	vec2 panes = vec2(mod(extra.b, 8.0), floor(extra.b / 8.0));
	vec2 across = clamp(spot / size + 0.5, 0.0, 0.9999) * panes;
	vec2 pane = size / panes;
	vec2 here = (fract(across) - 0.5) * pane; // From the middle of this pane.
	vec3 fate = chance(floor(across) + floor(wear.r * 997.0));
	vec2 drift = spot + wear.r * vec2(61.0, 37.0);
	float blot = texture(noise, drift * 0.32).r;
	float fine = texture(noise, drift * 1.9).r;
	vec2 to_edge = pane * 0.5 - abs(here);
	float inward = min(to_edge.x, to_edge.y);
	float above_foot = here.y + pane.y * 0.5;

	// Jagged holes, with cracks running on from their points. Some panes only have a small star.
	float hit = smoothstep(0.0, 0.001, wear.b * 1.5 - fate.x);
	if (hit > 0.0) {
		vec2 from_blow = here - (fate.yz - 0.5) * pane * 0.5;
		float away = length(from_blow);
		float turn = (atan(from_blow.y, from_blow.x) / TAU + 0.5) * 9.0;
		float first = floor(turn);
		float salt = floor(fate.y * 97.0);
		float one = chance(vec2(first, salt)).x;
		float two = chance(vec2(mod(first + 1.0, 9.0), salt)).x;
		float width = fate.x < wear.b ? max(pane.x, pane.y) * mix(0.95, 0.3, fate.x / max(wear.b, 0.01)) : 0.025;
		float reach = mix(one, two, turn - first) * width + 0.012;
		glass.hole = smoothstep(-pixel, pixel, reach - away);
		float line = min(turn - first, first + 1.0 - turn) * TAU / 9.0 * away;
		float run = (turn - first < 0.5 ? one : two) * width * 1.6 + 0.09;
		float cracks = smoothstep(0.003 + pixel, 0.001, line) * smoothstep(run, run * 0.6, away);
		float rim = smoothstep(0.007 + pixel * 1.5, 0.0, abs(away - reach));
		glass.edge = max(cracks * (1.0 - glass.hole) * 0.6, rim) * min(0.006 / pixel, 1.0);
	}

	// Dust gathers in corners. Somebody has wiped a circle clean in the dirtiest ones.
	float corner = smoothstep(0.16, 0.0, inward);
	float runs = texture(noise, drift * vec2(1.7, 0.16)).r;
	float dust = wear.g * clamp(0.66 + corner * 0.5 + (blot - 0.5) * 1.5 + (runs - 0.5) * 0.9, 0.0, 1.0);
	if (wear.g > 0.5 && fract(wear.r * 13.7) > 0.6) {
		dust *= mix(0.15, 1.0, smoothstep(0.1, 0.17, length((spot - size * vec2(0.12, -0.1)) * vec2(0.8, 1.0)) + (fine - 0.5) * 0.08));
	}
	glass.cover = dust * 0.92;

	float moss = smoothstep(0.02, -0.03, inward - wear.a * (0.02 + max(blot + fine - 0.75, 0.0) * 0.45));
	glass.color = mix(glass.color, moss_color * (0.5 + fine), moss);
	glass.cover = max(glass.cover, moss);

	// Frost creeps in from the edges, and snow lies along the foot of each pane.
	float cold = max(extra.g, snow_cover * 0.45);
	if (cold > 0.0) {
		float feathers = texture(noise, drift * vec2(3.3, 2.7) + fine * 0.35).r;
		float middle = inward / (min(pane.x, pane.y) * 0.5);
		float frost = smoothstep(-0.15, 0.4, cold * 0.95 - middle + (feathers - 0.5) * 1.3) * min(cold * 2.0, 1.0);
		glass.color = mix(glass.color, vec3(0.72, 0.82, 0.92), frost);
		glass.cover = max(glass.cover, frost * (0.55 + feathers * 0.5));
	}
	glass.cover = clamp(glass.cover, 0.0, 1.0) * (1.0 - glass.hole);
	float lying = max(extra.g * 0.7, snow_cover);
	if (lying > 0.0) {
		float side = abs(here.x) / pane.x * 2.0;
		float top = pane.y * lying * (0.07 + 0.16 * side * side * side + (blot - 0.5) * 0.25);
		float snow = smoothstep(-0.006 - pixel, 0.006 + pixel, top - above_foot);
		glass.color = mix(glass.color, SNOW_COLOR, snow);
		glass.cover = max(glass.cover, snow);
		glass.hole *= 1.0 - snow;
	}

	if (rainfall > 0.0) {
		float drops = texture(noise, drift * vec2(4.3, 0.55) + vec2(0.0, TIME * 0.16)).r;
		float beads = texture(noise, drift * 6.0).r;
		glass.wet = smoothstep(0.56, 0.68, max(drops, beads)) * min(rainfall * 1.6, 1.0) * (1.0 - glass.hole);
	}
	return glass;
}
