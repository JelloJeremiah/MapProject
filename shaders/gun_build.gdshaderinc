// How a gun comes together from dust, shared by everything on it. `built` runs from 0 (nothing) to 1 (whole), and backward when the gun
// is sent away. Each part forms grain by grain while it floats beside its place. Then the gun
// takes hold of it like a magnet: it leans in, trembles, and snaps home.
// The lists come from art/characters/jericho/gun/export_game.py, by way of scripts/gun.gd.

instance uniform float built = 1.0;
uniform vec4 parts[64]; // Each part's middle, and when it begins to form.
uniform vec4 drifts[64]; // Where it floats, and how far it is turned.
uniform float locks[64]; // When it snaps home.

const float FORM = 0.11; // How long a part takes to form. The same as in gun.gd.
const float TREMBLE = 0.085; // How long it trembles.
const float SNAP = 0.02; // How long the last leap takes.
const vec3 GOLD_DUST = vec3(1.0, 0.62, 0.17);
const vec3 RUST_DUST = vec3(0.72, 0.17, 0.045);

// How much of a part is there.
float grown_at(int part) {
	return clamp((built - parts[part].w) / FORM, 0.0, 1.0);
}

// 0 while it floats freely, 1 when the pull is strongest.
float pull_at(int part) {
	return smoothstep(locks[part] - SNAP - TREMBLE, locks[part] - SNAP, built);
}

// 1 while it floats, 0 once it is locked in place. The pull drags it a little closer before it leaps.
float loose_at(int part) {
	float leap = clamp((built - locks[part]) / SNAP + 1.0, 0.0, 1.0);
	float pull = pull_at(part);
	return (1.0 - 0.22 * pull * pull) * (1.0 - leap * leap);
}

// 1 at the moment it hits, fading fast.
float struck_at(int part) {
	return step(locks[part], built) * (1.0 - smoothstep(0.0, 0.035, built - locks[part])) * step(built, 0.999);
}

// Moves a point of a part to where it is now.
vec3 assemble(vec3 at, int part, inout vec3 normal) {
	float loose = loose_at(part);
	if (built >= 1.0 || loose <= 0.0) {
		return at;
	}
	vec3 middle = parts[part].xyz;
	vec3 drift = drifts[part].xyz;
	if (dot(drift, drift) > 0.0) {
		// It bobs and rolls slowly while it floats, and shakes harder the stronger the pull.
		float own = float(part) * 2.399;
		float shake = pull_at(part);
		shake *= shake;
		drift += vec3(sin(built * 19.0 + own), 1.4 * sin(built * 23.0 + own * 1.7), sin(built * 16.0 + own * 2.3)) * 0.010 * (1.0 - shake);
		drift += vec3(sin(built * 590.0 + own), sin(built * 710.0 + own * 3.0), sin(built * 480.0 + own * 5.0)) * 0.0045 * shake;
	}
	float angle = drifts[part].w * loose * (1.0 + 0.4 * sin(built * 14.0 + float(part))) + 0.05 * sin(built * 650.0 + float(part)) * pull_at(part) * loose * step(0.001, abs(drifts[part].w));
	vec3 axis = normalize(vec3(sin(float(part) * 2.4), cos(float(part) * 1.7), 0.6));
	float c = cos(angle);
	float s = sin(angle);
	vec3 arm = at - middle;
	normal = normal * c + cross(axis, normal) * s + axis * dot(axis, normal) * (1.0 - c);
	return middle + arm * c + cross(axis, arm) * s + axis * dot(axis, arm) * (1.0 - c) + drift * loose;
}

float speck(vec3 cell) {
	cell = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	cell += dot(cell, cell.yxz + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}

// How long this spot has been there: below 0 it is not there yet. It fills in grain by grain, in drifting patches.
float settled(vec3 place, float grown) {
	if (grown >= 1.0) {
		return 1.0;
	}
	float patches = 0.5 + 0.25 * (sin(place.z * 95.0 + place.y * 60.0) + sin(place.y * 130.0 - place.x * 90.0 + place.z * 41.0));
	float when = speck(floor(place * 450.0) + 200.0) * 0.45 + patches * 0.45;
	return grown * 1.15 - 0.05 - when;
}

// Fresh grains glow, then the part cools.
vec3 fresh_glow(vec3 place, float since, float grown, float loose, float struck) {
	if (loose + struck <= 0.0) {
		return vec3(0.0);
	}
	vec3 tone = mix(RUST_DUST, GOLD_DUST, speck(floor(place * 450.0) + 77.0));
	float edge = grown >= 1.0 ? 0.0 : 1.0 - smoothstep(0.0, 0.22, since);
	return tone * (edge * 1.5 + 0.16 * loose + 0.55 * struck);
}
