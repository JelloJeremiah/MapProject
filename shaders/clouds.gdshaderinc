#ifndef CLOUDS_INCLUDED
#define CLOUDS_INCLUDED
// The shadows of clouds on everything below: land, plants, buildings and people ask the same question here.
#include "res://shaders/wind.gdshaderinc"

global uniform float cloud_shadow_strength;
global uniform float drifting_clouds; // `cloud_shadows` of the map's Surroundings. 0 keeps the old, huge and faint ones.

const float CLOUD_PACE = 3.2; // Metres a second.

// How much sun is left, 1 being all of it.
float cloud_shadow_at(sampler2D noise, vec2 ground, float time) {
	if (drifting_clouds > 0.0) {
		// Two layers of noise drift apart slowly, so clouds change shape on their way.
		vec2 drift = GUST_WAY * time * CLOUD_PACE;
		float wide = texture(noise, (ground - drift) * 0.005 + 0.21).r;
		float fine = texture(noise, (ground - drift * 1.2).yx * 0.0135 + 0.63).r;
		return 1.0 - smoothstep(0.51, 0.6, wide * 0.7 + fine * 0.3) * drifting_clouds * cloud_shadow_strength;
	}
	float cover = texture(noise, ground * 0.0021 + vec2(time * 0.0035, time * 0.002)).r;
	return 1.0 - smoothstep(0.5, 0.64, cover) * cloud_shadow_strength;
}
#endif
