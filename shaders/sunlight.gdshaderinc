#ifndef SUNLIGHT_INCLUDED
#define SUNLIGHT_INCLUDED
// How sunlight falls on things, once for everything: ground, grass, rocks, buildings, trees and people in painted clothes.
// `one_sun` in Surroundings turns it on. At 0, paint_light and graphic_light keep their own, older sums.

global uniform float one_sun;

// How much of the sun's shadow is seen. Its edge is the same on everything it crosses.
float sun_shade(float attenuation) {
	return smoothstep(0.15, 0.85, attenuation);
}

// x: out of the shade, y: in the brightest tone. Two steps with soft edges, as wide as the look menu says.
vec2 sun_steps(float facing, float softness) {
	float soft = clamp(softness, 0.03, 0.6);
	return vec2(smoothstep(-soft * 0.55, soft * 1.2, facing - 0.02), smoothstep(-soft, soft, facing - 0.52));
}

// Within a tone the light still grows toward the sun, so round things stay round.
float sun_growth(float facing) {
	return mix(0.8, 1.12, clamp(facing, 0.0, 1.0));
}
#endif
