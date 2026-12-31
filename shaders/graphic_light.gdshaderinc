// Light for nature: a few flat tones with crisp steps, and shade that changes color instead of only darkening.
// Shaders that include this set ALBEDO to the shade color, and the varyings below in fragment().
// Sunlit colors are added on top, so the shade keeps its own color under any sky.

#include "res://shaders/clouds.gdshaderinc"
#include "res://shaders/sunlight.gdshaderinc"
#include "res://shaders/nearby.gdshaderinc"

global uniform float band_softness;

uniform float step_softness : hint_range(0.0, 0.5) = 0.03; // How blurred the edge between two tones is.
uniform float middle_from : hint_range(-1.0, 1.0) = 0.02; // How far a side must face the sun to leave the shade.
uniform float bright_from : hint_range(-1.0, 1.0) = 0.55; // And to get the brightest tone.
uniform float see_through : hint_range(0.0, 1.0) = 0.0; // How much light comes through from behind.

varying vec3 middle_tone;
varying vec3 bright_tone;
varying vec3 form_normal; // The big shape's own normal, as seen by the camera.
varying float tone_nudge; // Moves one leaf or stroke across the edge as a whole, so edges look painted.
varying float cloud_shade;

void light() {
	float facing = dot(normalize(form_normal), LIGHT) + tone_nudge;
	float shade = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		shade = mix(smoothstep(0.2, 0.8, ATTENUATION), sun_shade(ATTENUATION), one_sun) * cloud_shade;
	}
	float middle = smoothstep(middle_from - step_softness, middle_from + step_softness, facing);
	float bright = smoothstep(bright_from - step_softness, bright_from + step_softness, facing);
	if (one_sun > 0.0) {
		vec2 steps = sun_steps(facing - max(middle_from, 0.0) * 0.4, band_softness);
		middle = mix(middle, steps.x, one_sun);
		bright = mix(bright, steps.y, one_sun);
	}
	// Within a tone the light still grows toward the sun, so round things stay round.
	vec3 seen = mix(middle_tone, bright_tone, bright) * middle * mix(0.78, 1.12, clamp(facing, 0.0, 1.0));
	float behind = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0);
	// Only the edges nearest the sun glow. All around, it would draw a ring on every clump.
	seen += bright_tone * see_through * behind * smoothstep(0.0, 0.5, facing);
	SPECULAR_LIGHT += seen * shade * LIGHT_COLOR / PI;
}
