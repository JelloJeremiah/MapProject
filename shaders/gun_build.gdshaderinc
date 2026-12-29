// How a gun comes together from dust, shared by everything on it. `built` runs from 0 (nothing) to 1 (whole), and backward when the gun
// is sent away. Each part forms grain by grain while it hovers beside its place, then swings in and locks.
// The lists come from art/characters/jericho/gun/export_game.py, by way of scripts/gun.gd.

instance uniform float built = 1.0;
uniform vec4 parts[64]; // Each part's middle, and when it begins to form.
uniform vec4 drifts[64]; // Where it hovers, and how far it is turned.

const float FORM = 0.13; // How long a part takes to form.
const float HOVER = 0.015; // How long it waits.
const float LOCK = 0.075; // How long it takes to swing in.
const vec3 GOLD_DUST = vec3(1.0, 0.62, 0.17);
const vec3 RUST_DUST = vec3(0.72, 0.17, 0.045);

// How much of a part is there.
float grown_at(int part) {
	return clamp((built - parts[part].w) / FORM, 0.0, 1.0);
}

// 1 while it hovers, 0 once it is locked in place. It starts slowly and arrives fast, like something pulled by a magnet.
float loose_at(int part) {
	float t = clamp((built - parts[part].w - FORM - HOVER) / LOCK, 0.0, 1.0);
	return 1.0 - t * t * t;
}

// Moves a point of a part to where it is now.
vec3 assemble(vec3 at, int part, inout vec3 normal) {
	float loose = loose_at(part);
	if (built >= 1.0 || loose <= 0.0) {
		return at;
	}
	vec3 middle = parts[part].xyz;
	vec3 drift = drifts[part].xyz;
	float angle = drifts[part].w * loose;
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
vec3 fresh_glow(vec3 place, float since, float grown, float loose) {
	if (loose <= 0.0) {
		return vec3(0.0);
	}
	vec3 tone = mix(RUST_DUST, GOLD_DUST, speck(floor(place * 450.0) + 77.0));
	float edge = grown >= 1.0 ? 0.0 : 1.0 - smoothstep(0.0, 0.22, since);
	return tone * (edge * 1.5 + 0.16 * loose);
}
