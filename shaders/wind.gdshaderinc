#ifndef WIND_INCLUDED
#define WIND_INCLUDED
// One wind for everything: whatever asks here bends to the same gust at the same moment.
// Shaders of grass, plants, trees and the ground should all use it. It goes with `rolling_wind` in GameMap.

// The way the wind blows, as x and z. The same as WIND_WAY in grass_clumps.gd.
const vec2 WIND_WAY = vec2(0.49, 0.872);
const float WIND_PACE = 5.0; // Metres a second that gusts roll over the land.

// x: the gust, 0 in a lull and 1 in the middle of a wave. y: small ripples inside it, around 0.5.
vec2 wind_at(sampler2D noise_map, vec2 at, float time) {
	float along = dot(at, WIND_WAY);
	float across = dot(at, vec2(WIND_WAY.y, -WIND_WAY.x));
	// Waves are wide from side to side, short from front to back, and never quite straight.
	float bent = along + (textureLod(noise_map, at * 0.006 + 0.6, 0.0).r - 0.5) * 22.0;
	float front = textureLod(noise_map, vec2(across * 0.006, (bent - time * WIND_PACE) * 0.0125), 0.0).r;
	float ripple = textureLod(noise_map, vec2(across * 0.04, (along - time * WIND_PACE * 0.7) * 0.09), 0.0).r;
	return vec2(smoothstep(0.42, 0.68, front), ripple);
}
#endif
