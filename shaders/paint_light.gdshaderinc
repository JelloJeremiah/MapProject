// Shared painterly lighting: soft color bands, a bright rim and drifting cloud shadows.
// Shaders that include this set band_jitter and cloud_shade in fragment().

#ifdef FABRIC
#include "res://shaders/fabric.gdshaderinc"
#endif

global uniform float band_softness;
global uniform float rim_strength;
#include "res://shaders/clouds.gdshaderinc"
#include "res://shaders/sunlight.gdshaderinc"
#include "res://shaders/nearby.gdshaderinc"
#include "res://shaders/wear.gdshaderinc"

uniform float translucency = 0.0;
uniform float rim_amount = 1.0;
uniform float glint = 0.0; // Sparkles where ripples catch the light.

#ifdef OWN_SHADE
#include "res://shaders/own_shade.gdshaderinc"
varying vec3 own_shade; // What fragment() got from shade_shift.
#endif

varying float band_jitter;
varying float cloud_shade;
#ifdef SHINES_THROUGH
uniform float grass_shine = 1.0; // Soft shine along bent blades.
varying float through; // How much sun passes through this spot from behind.
varying vec3 sheen_normal; // The back of a bent blade, as seen by the camera.
varying float sheen_here;
#endif
#ifdef HAS_SURFACE
// Real materials set these in fragment(). NORMAL stays smooth, so bumps never draw stray outlines.
varying vec3 bumpy_normal;
varying float roughness_here;
varying float realness; // 0 is flat paint, 1 is a real material.
#endif

void light() {
	float facing = dot(NORMAL, LIGHT);
	float tone = facing + band_jitter;
	float soft = band_softness;
	float first_band = smoothstep(-soft, soft, tone - 0.04);
	float second_band = smoothstep(-soft, soft, tone - 0.5);
	float lit = first_band * 0.68 + second_band * 0.32;
	if (one_sun > 0.0) {
		vec2 steps = sun_steps(tone, soft);
		lit = mix(lit, (steps.x * 0.66 + steps.y * 0.34) * sun_growth(facing), one_sun);
	}

#ifdef HAS_SURFACE
	// Real materials shade more smoothly, and every bump catches the light.
	lit = mix(lit, pow(max(facing, 0.0), 0.45), 0.35 * realness); // The power keeps a low sun bright.
	float bumped = dot(bumpy_normal, LIGHT);
	lit = max(lit + (bumped - facing) * smoothstep(-0.2, 0.25, facing), 0.0);
#endif

	float shade = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		shade = smoothstep(0.1, 0.9, ATTENUATION + band_jitter * 0.5);
		shade = mix(shade, sun_shade(ATTENUATION + band_jitter * 0.3), one_sun) * cloud_shade;
	}
	// Thin things such as leaves and grass glow when the light is behind them.
	float behind = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0);
	lit += translucency * (0.3 + 1.2 * behind) * (1.0 - lit * 0.6);
#ifdef SHINES_THROUGH
	// Sunlight that has passed through a blade is warmer and yellower.
	DIFFUSE_LIGHT += through * behind * vec3(1.3, 1.12, 0.6) * shade * LIGHT_COLOR / PI;
	float sheen = pow(max(dot(normalize(sheen_normal), normalize(LIGHT + VIEW)), 0.0), 14.0);
	SPECULAR_LIGHT += sheen * sheen_here * grass_shine * 0.45 * mix(ALBEDO, vec3(1.0), 0.3) * shade * LIGHT_COLOR / PI;
#endif
	DIFFUSE_LIGHT += lit * shade * LIGHT_COLOR / PI;
#ifdef OWN_SHADE
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += own_shade * (1.0 - clamp(lit * shade, 0.0, 1.0));
	}
#endif

	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	rim *= smoothstep(-0.35, 0.35, facing) * (0.35 + behind);
	SPECULAR_LIGHT += rim * rim_amount * rim_strength * shade * LIGHT_COLOR / PI;
#ifdef HAS_SURFACE
	if (realness > 0.0) {
		float polish = 1.0 - roughness_here;
		float shine = pow(max(dot(bumpy_normal, normalize(LIGHT + VIEW)), 0.0), mix(6.0, 120.0, polish * polish));
		SPECULAR_LIGHT += shine * polish * polish * 1.6 * smoothstep(-0.05, 0.2, facing) * shade * LIGHT_COLOR / PI;
	}
#endif
#ifdef FABRIC
	if (cloth.y > 0.0) {
		vec2 threads = cloth_shine(bumpy_normal, LIGHT, VIEW);
		SPECULAR_LIGHT += (threads.x * mix(ALBEDO, vec3(1.0), 0.35) + threads.y * mix(ALBEDO, vec3(1.0), 0.15)) * shade * LIGHT_COLOR / PI;
	}
#endif
	if (glint > 0.0) {
		float sparkle = smoothstep(0.99, 0.999, dot(NORMAL, normalize(LIGHT + VIEW)));
		SPECULAR_LIGHT += sparkle * glint * shade * LIGHT_COLOR / PI;
	}
}
