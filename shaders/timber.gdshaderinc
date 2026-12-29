// Timber, shared by every shader that draws beams and boards: drying cracks along the grain, rings on cut ends, and
// corners that look rounded and rubbed. It only changes light and color, so outlines stay straight.
//
// Each side of a beam knows its own size. Four numbers come from Timber.gd (or kit.py for Granvale):
//   x, y  the place on this side in metres from its middle, x along the grain (on a cut end, just across)
//   z     half its length along x, negative on a cut end
//   w     half its width in whole millimetres, plus a fraction that makes every side of every beam different.
//         4000 more means a round pole: y runs around it, and a cut end is a disc with z and w its radius
// All zero means this is not such a piece, and nothing here should be asked for.

const float RING_WIDTH = 0.0075; // Metres between year rings.
const float CRACK_REACH = 1.7; // Metres of beam that share one set of cracks.

struct Timber {
	vec3 tint;
	vec3 lean; // How far the surface leans, in the space of the two ways given.
	float open; // Below 1 in cracks, which see little sky.
};

float timber_chance(float number, float own) {
	return fract(sin(number * 12.9898 + own * 78.233) * 43758.5453);
}

// `right` and `up_way` are the directions of x and y, one metre long. `cracks` from 0 to 1 is how split the wood is.
Timber timber_at(sampler2D noise_picture, vec2 at, vec2 sizes, vec3 right, vec3 up_way, float cracks) {
	Timber made = Timber(vec3(1.0), vec3(0.0), 1.0);
	float own = fract(sizes.y);
	bool is_round = sizes.y >= 4000.0;
	vec2 reach = vec2(abs(sizes.x), (floor(sizes.y) - (is_round ? 4000.0 : 0.0)) * 0.001);
	float pixel = max(max(length(dFdx(at)), length(dFdy(at))), 0.00001);

	// Corners: some places are rubbed rounder than others.
	float knocks = texture(noise_picture, vec2(at.x * 0.8 + own * 7.0, at.y * 0.3 + own * 3.0)).r;
	float knocked = smoothstep(0.42, 0.72, knocks);
	float rounding = clamp(min(reach.x, reach.y) * 0.22, 0.003, 0.018) * mix(0.8, 2.0, knocked);
	vec2 bent = clamp(1.0 - (reach - abs(at)) / rounding, 0.0, 1.0);
	if (is_round) { // Only the rim of its ends is worn.
		bent = sizes.x < 0.0 ? abs(at) / reach.x * clamp(1.0 - (reach.x - length(at)) / rounding, 0.0, 1.0) : vec2(bent.x, 0.0);
	}
	bent *= 1.0 - smoothstep(0.5, 1.6, pixel / rounding);
	made.lean = right * sign(at.x) * bent.x + up_way * sign(at.y) * bent.y;
	float rubbed = smoothstep(0.0, 0.6, max(bent.x, bent.y));
	float nick = smoothstep(0.4, 0.8, texture(noise_picture, vec2(at.x * 1.1 + own * 5.0, at.y * 1.7 + own)).r);
	made.tint *= 1.0 + rubbed * mix(mix(0.5, 1.0, knocked), -0.3, nick); // Pale where hands and carts have rubbed, dark where chips are gone.

	float groove = 0.0;
	if (cracks > 0.0 && sizes.x < 0.0) {
		// A cut end: rings around the heart of the tree, which may lie outside the piece, and splits running out from it.
		vec2 heart = vec2((timber_chance(1.0, own) - 0.5) * reach.x, (timber_chance(2.0, own) - 0.5) * 2.2 * max(reach.y, 0.05));
		if (is_round) {
			heart *= 0.25;
		}
		vec2 from = at - heart;
		float far = length(from);
		float wobble = texture(noise_picture, from * 1.3 + own).r - 0.5;
		float rings = (far + wobble * 0.03) / RING_WIDTH;
		float wave = fract(rings);
		float late = smoothstep(0.2, 0.9, wave) * (1.0 - smoothstep(0.9, 1.0, wave));
		float seen = 1.0 - smoothstep(0.25, 0.7, pixel / RING_WIDTH);
		made.tint *= mix(vec3(1.12, 1.08, 1.0), vec3(0.62, 0.55, 0.48), mix(0.4, late, seen));
		made.tint *= 0.8 + 0.4 * texture(noise_picture, vec2(rings * 0.045, own)).r; // Good years and lean ones, seen from farther off.
		for (int index = 0; index < 3; index++) {
			float angle = timber_chance(float(index) + 5.0, own) * TAU;
			vec2 way = vec2(cos(angle), sin(angle));
			float out_from = dot(from, way);
			float wide = clamp(out_from, 0.0, 0.12) * 0.035 * timber_chance(float(index) + 9.0, own);
			float aside = abs(dot(from, vec2(-way.y, way.x)) + wobble * 0.02);
			groove = max(groove, (1.0 - smoothstep(wide * 0.5, wide + pixel, aside)) * min(wide / pixel, 1.0));
		}
	} else if (cracks > 0.0) {
		// Checks: long thin splits that open as timber dries, following the grain.
		float along = at.x / CRACK_REACH + own * 9.0;
		float part = floor(along);
		float share = along - part;
		float wander = (texture(noise_picture, vec2(at.x * 0.35, own)).r - 0.5) * min(reach.y, 0.12) * 0.5;
		for (int index = 0; index < 2; index++) {
			float number = part * 3.7 + float(index) * 17.0;
			float width = timber_chance(number, own);
			if (width < 0.35) {
				continue;
			}
			float middle = (timber_chance(number + 1.0, own) - 0.5) * 1.3 * reach.y + wander;
			float first = timber_chance(number + 2.0, own) * 0.4;
			float last = 0.6 + timber_chance(number + 3.0, own) * 0.4;
			float opened = smoothstep(first, first + 0.25, share) * (1.0 - smoothstep(last - 0.25, last, share));
			float wide = opened * width * clamp(reach.y * 0.1, 0.001, 0.009);
			float aside = at.y - middle;
			float here = (1.0 - smoothstep(wide * 0.5, wide + pixel, abs(aside))) * min(wide / pixel, 1.0);
			groove = max(groove, here);
			made.lean -= up_way * sign(aside) * smoothstep(0.0, 0.8, here) * (1.0 - here * 0.6) * 0.8;
		}
	}
	groove *= cracks;
	made.tint *= 1.0 - groove * 0.8;
	made.open = 1.0 - groove * 0.6;
	return made;
}
