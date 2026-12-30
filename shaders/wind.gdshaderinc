#ifndef WIND_INCLUDED
#define WIND_INCLUDED
// One wind for everything: whatever asks here bends to the same gust at the same moment.
// Shaders of grass, plants, trees and the ground should all use it. It goes with `rolling_wind` in GameMap.

// The way the wind blows, as x and z. The same as WIND_WAY in grass_clumps.gd.
const vec2 WIND_WAY = vec2(0.49, 0.872);
const float WIND_PACE = 2.4; // Metres a second that gusts drift over the land.

// x: the gust, 0 in a lull and 1 in the middle of one. y: small ripples, around 0.5.
// Gusts are uneven patches, never lines: two soft patterns drift at different speeds and a little apart,
// and only where they meet does it blow. So a gust swells, changes shape and dies away again.
vec2 wind_at(sampler2D noise_map, vec2 at, float time) {
	vec2 side = vec2(WIND_WAY.y, -WIND_WAY.x);
	vec2 slow = at - (WIND_WAY + side * 0.25) * time * WIND_PACE * 0.6;
	vec2 quick = at - (WIND_WAY - side * 0.3) * time * WIND_PACE * 1.25;
	float one = textureLod(noise_map, slow * 0.0085, 1.0).r;
	float two = textureLod(noise_map, quick.yx * 0.0125 + 0.37, 1.0).r;
	float gust = smoothstep(0.36, 0.7, one) * smoothstep(0.32, 0.68, two);
	float ripple = textureLod(noise_map, (at - WIND_WAY * time * WIND_PACE) * 0.045 + 0.7, 0.0).r;
	return vec2(gust, ripple);
}
#endif
