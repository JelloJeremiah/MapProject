// How a character changes into another form, shared by everything they are made of. scripts/suit_up.gd sets all of it while the
// change lasts; otherwise suit_wave is 0 and none of this does anything.
// A wave of light spreads from the chest: one form burns away behind it and the other appears. Above the neck a second edge
// closes down over the head. Plates of armor fly in by themselves (SUIT_PARTS).

uniform float suit_wave = 0.0; // 1: burns away where the wave has been. -1: only there once it has.
uniform vec4 suit_reach; // Where the wave starts, in the world, and how far it has come.
uniform vec4 suit_crown; // Which way the edge over the head moves, and how far it has come along that way.
uniform float suit_neck; // Above this height the edge over the head counts, below it the wave.
uniform vec3 suit_light : source_color = vec3(0.37, 0.85, 0.96);

#ifdef SUIT_PARTS
uniform bool suit_flies = false;
uniform vec4 suit_rows[192]; // Three rows for each group of plates: how it is moved right now. All zeros hides it.
uniform float suit_flash[64]; // How brightly each group glows, just after locking on.
varying flat float suit_glow;
varying flat float suit_loose; // 1 for plates that fly, which the wave leaves alone.

// Gives back what belongs in suit_glow and suit_loose: only vertex() itself may set those.
vec2 fly(inout vec3 at, inout vec3 normal, float number) {
	int group = int(round(number));
	if (!suit_flies || group == 0) {
		return vec2(0.0);
	}
	vec4 a = suit_rows[group * 3];
	vec4 b = suit_rows[group * 3 + 1];
	vec4 c = suit_rows[group * 3 + 2];
	at = vec3(dot(a, vec4(at, 1.0)), dot(b, vec4(at, 1.0)), dot(c, vec4(at, 1.0)));
	normal = normalize(vec3(dot(a.xyz, normal), dot(b.xyz, normal), dot(c.xyz, normal)) + vec3(0.0, 0.00001, 0.0));
	return vec2(suit_flash[group], 1.0);
}
#endif

float suit_grain(vec3 at) {
	at = fract(floor(at) * vec3(0.1031, 0.1030, 0.0973));
	at += dot(at, at.yxz + 33.33);
	return fract((at.x + at.y) * at.z);
}

// How far the wave has gone past a spot, in metres. Its edge is ragged: large flakes first, then small ones.
float suit_passed(vec3 at) {
	float ragged = (suit_grain(at * 26.0) - 0.5) * 0.09 + (suit_grain(at * 90.0) - 0.5) * 0.05;
	if (at.y > suit_neck) {
		return suit_crown.w - dot(at - suit_reach.xyz, suit_crown.xyz) + ragged * 0.45;
	}
	return suit_reach.w - distance(at, suit_reach.xyz) + ragged;
}

bool suit_gone(vec3 at) {
#ifdef SUIT_PARTS
	if (suit_loose > 0.5) {
		return false;
	}
#endif
	return suit_wave != 0.0 && suit_passed(at) * suit_wave > 0.0;
}

// The glowing edge of the wave, and the flash of plates that just locked on.
vec3 suit_shine(vec3 at) {
	vec3 light = vec3(0.0);
#ifdef SUIT_PARTS
	light += suit_light * suit_glow;
	if (suit_loose > 0.5) {
		return light;
	}
#endif
	if (suit_wave != 0.0) {
		float edge = 1.0 - smoothstep(0.0, suit_wave > 0.0 ? 0.05 : 0.10, abs(suit_passed(at)));
		light += mix(suit_light, vec3(1.0), edge * edge * 0.6) * edge * edge * 1.7;
	}
	return light;
}
