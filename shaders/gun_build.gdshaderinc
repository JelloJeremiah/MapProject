// How a gun comes together from dust, shared by everything on it. `built` runs from 0 (nothing) to 1 (whole), and backward when the gun
// is sent away. Each part gathers as a shape of loose, churning dust that floats beside its
// place. A glowing edge sweeps over it and leaves real material behind. By then the gun
// takes hold of it like a magnet: it leans in, trembles, and snaps home.
// The lists come from art/characters/jericho/gun/export_game.py, by way of scripts/gun.gd.

instance uniform float built = 1.0;
uniform vec4 parts[96]; // Each part's middle, and when it begins to form.
uniform vec4 drifts[96]; // Where it floats, and how far it is turned.
uniform float locks[96]; // When it snaps home.
uniform float forms[96]; // How long it takes to form.

// What moves while it is used: 1 the drum with its crystals, 2 the hammer, 3 the trigger, 4 what slides back.
uniform float roles[96];
uniform vec3 hub; // The middle of the drum.
uniform vec3 hinge; // Where the hammer turns.
instance uniform vec4 work = vec4(0.0); // The drum's turn, and how far hammer, trigger and slide have gone.
instance uniform int chosen = -1; // The crystal of the chosen element, and the color it takes on.
instance uniform vec3 chosen_color = vec3(1.0);
instance uniform float heat = 0.0;

const float TREMBLE = 0.085; // How long it trembles.
const float SNAP = 0.02; // How long the last leap takes.
const vec3 GOLD_DUST = vec3(1.0, 0.62, 0.17);
const vec3 RUST_DUST = vec3(0.72, 0.17, 0.045);

// How much of a part is there.
float grown_at(int part) {
	return clamp((built - parts[part].w) / forms[part], 0.0, 1.0);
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

// How far it has turned from dust into the real thing. It is done just after it hits.
float solid_at(int part) {
	float from = mix(parts[part].w + forms[part], locks[part], 0.25);
	return clamp((built - from) / max(locks[part] - from + 0.012, 0.001), 0.0, 1.0);
}

// 1 at the moment it hits, fading fast.
float struck_at(int part) {
	return step(locks[part], built) * (1.0 - smoothstep(0.0, 0.035, built - locks[part])) * step(built, 0.999);
}

vec3 turned_by(vec3 at, vec3 middle, float angle, bool around_barrel, inout vec3 normal) {
	float c = cos(angle);
	float s = sin(angle);
	mat2 turn = mat2(vec2(c, s), vec2(-s, c));
	vec3 arm = at - middle;
	if (around_barrel) {
		arm.xy = turn * arm.xy;
		normal.xy = turn * normal.xy;
	} else {
		arm.yz = turn * arm.yz;
		normal.yz = turn * normal.yz;
	}
	return middle + arm;
}

// The moving parts of a finished gun.
vec3 working(vec3 at, int part, inout vec3 normal) {
	float role = roles[part];
	if (role < 0.5) {
		return at;
	}
	if (role < 1.5) {
		return turned_by(at, hub, work.x, true, normal);
	}
	if (role < 2.5) {
		return turned_by(at, hinge, work.y * 0.55, false, normal);
	}
	return at + vec3(0.0, 0.0, role < 3.5 ? work.z * 0.006 : work.w * 0.016);
}

// Moves a point of a part to where it is now.
vec3 assemble(vec3 at, int part, inout vec3 normal) {
	float loose = loose_at(part);
	if (built >= 1.0) {
		return working(at, part, normal);
	}
	if (loose <= 0.0) {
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

// Everything a spot needs to know about its part: how much has gathered, how loose it is, whether it just hit, how solid it is.
vec4 state_of(int part) {
	return vec4(grown_at(part), loose_at(part), struck_at(part), solid_at(part));
}

float grain_at(vec3 place) {
	return speck(floor(place * 450.0) + 200.0);
}

// Slow currents through the dust.
float current_at(vec3 place) {
	vec3 at = place + vec3(0.0, 0.4, 1.0) * built * 0.25;
	return 0.5 + 0.25 * (sin(at.z * 95.0 + at.y * 60.0) + sin(at.y * 130.0 - at.x * 90.0 + at.z * 41.0));
}

// Whether there is no grain at this spot right now. Dust gathers in patches, and as long as it is dust, grains keep blowing off and coming back.
bool empty_at(vec3 place, vec4 state) {
	if (state.w >= 1.0) {
		return false;
	}
	float grain = grain_at(place);
	if (state.x * 1.15 - 0.05 < grain * 0.45 + current_at(place) * 0.45) {
		return true;
	}
	return fract(grain * 7.3 + built * 8.0) > mix(0.62, 1.01, state.w);
}

// Below 0 it is still dust, above 0 the real thing.
float turned_at(vec3 place, vec4 state) {
	return state.w >= 1.0 ? 1.0 : state.w * 1.1 - 0.08 - grain_at(place) * 0.25 - current_at(place) * 0.65;
}

vec3 dust_color(vec3 place) {
	float kind = speck(floor(place * 450.0) + 77.0);
	return kind < 0.42 ? GOLD_DUST : (kind < 0.85 ? RUST_DUST : vec3(0.60, 0.47, 0.32));
}

// Light from the dust itself: glints, a bright edge where it turns real, and a flash as the part hits.
vec3 dust_glow(vec3 place, vec4 state, float turned) {
	if (state.w >= 1.0 && state.z <= 0.0) {
		return vec3(0.0);
	}
	float dust = 1.0 - smoothstep(0.0, 0.05, turned);
	float glint = step(0.88, fract(grain_at(place) * 13.7 + built * 11.0));
	float edge = state.w >= 1.0 || state.w <= 0.0 ? 0.0 : 1.0 - smoothstep(0.0, 0.10, abs(turned - 0.02));
	return dust_color(place) * dust * (0.16 + 1.3 * glint) + mix(GOLD_DUST, vec3(1.0, 0.85, 0.55), 0.4) * edge * 1.5 + GOLD_DUST * state.z * 0.5;
}
