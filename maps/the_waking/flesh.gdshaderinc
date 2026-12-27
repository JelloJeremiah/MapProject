// Living skin: mottled, veined, beating and swaying. Used for arms, the heart, veins and lumps.
// On tubes, UV is around and along (0 to 1), and UV2 is length in thicknesses and in metres.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

global uniform float brush_strength;

uniform vec3 base_color : source_color = vec3(0.3, 0.17, 0.2);
uniform vec3 deep_color : source_color = vec3(0.12, 0.07, 0.11);
uniform vec3 glow_color : source_color = vec3(0.9, 0.2, 0.15);
uniform float vein_glow = 0.0; // Light in the skin's own veins.
uniform float pattern = 0.12; // Size of the mottling. Smaller for bigger things.
uniform float beat = 0.0;
uniform float throb = 0.0; // Metres it swells with each beat.
uniform float sway = 0.0; // Metres the far end moves.
uniform float sway_speed = 0.16;
uniform float luck = 0.0;
uniform float suckers = 0.0;
uniform float pulses = 0.0; // Light that runs along a tube.
uniform float fill = 0.0;
#ifdef FAR_AWAY
// Haze of its own, for things so big and far that the usual fog would drown them.
uniform vec3 haze_color : source_color = vec3(0.13, 0.19, 0.2);
uniform float own_haze = 0.3;
#endif
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 rest;
varying vec3 rest_normal;

void vertex() {
	rest = VERTEX;
	rest_normal = NORMAL;
	VERTEX += NORMAL * throb * beat * (0.65 + 0.35 * sin(VERTEX.y * 2.3 + VERTEX.x * 1.7));
	if (sway > 0.0) {
		float t = UV.y;
		float time = TIME * sway_speed;
		VERTEX += vec3(sin(time + t * 3.6 + luck), 0.35 * sin(time * 1.3 + t * 5.0 + luck * 2.0), cos(time * 0.83 + t * 3.0 + luck * 1.7)) * sway * t * t;
	}
}

float spread(sampler2D picture, vec3 position, vec3 weights) {
	return texture(picture, position.zy).r * weights.x + texture(picture, position.xz).r * weights.y + texture(picture, position.xy).r * weights.z;
}

void fragment() {
	vec3 weights = pow(abs(normalize(rest_normal)), vec3(4.0));
	weights /= weights.x + weights.y + weights.z;
	float tone = spread(brush, rest * pattern * 1.7, weights) - 0.5;
	float mottle = spread(noise, rest * pattern * 0.5, weights);
	float line = abs(spread(noise, rest * pattern * 0.33 + 0.4, weights) - 0.5 + tone * 0.02);
	float vein = smoothstep(0.035, 0.006, line);
	vec3 color = mix(deep_color, base_color, smoothstep(0.3, 0.68, mottle)) * COLOR.rgb;
	color *= 1.0 + tone * 0.9 * brush_strength;
	color = mix(color, deep_color * 0.8 + glow_color * 0.12, vein * 0.7);
	vec3 light = glow_color * vein * vein_glow * (0.35 + beat);
	if (suckers > 0.0) {
		// Two rows of cups along the inner side.
		vec2 cup = vec2(abs(UV.x - 0.5) * 6.28 - 0.42, fract(UV2.x * 1.15) - 0.5);
		float size = length(cup * vec2(1.0, 0.87));
		float ring = smoothstep(0.09, 0.03, abs(size - 0.27));
		float bowl = smoothstep(0.26, 0.2, size);
		color = mix(color, base_color * 1.9 + 0.05, ring * suckers);
		color = mix(color, deep_color * 0.5, bowl * suckers);
		float wave = pow(0.5 + 0.5 * sin(UV2.x * 0.55 - TIME * 0.5 + luck), 6.0);
		light += glow_color * bowl * smoothstep(0.2, 0.0, size) * wave * suckers * 1.3;
	}
	if (pulses > 0.0) {
		float wave = pow(0.5 + 0.5 * sin(UV2.y * 0.42 - TIME * 1.848), 10.0); // One wave for each heartbeat.
		light += glow_color * wave * pulses * smoothstep(0.25, 0.75, mottle + tone * 0.5);
	}
	color = mix(color, color * 0.6, wetness * 0.8);
	color = mix(color, SNOW_COLOR, smoothstep(0.55, 0.85, normalize(rest_normal).y + tone * 0.4) * snow_cover * 0.7);
	ALBEDO = max(color, vec3(0.0));
	EMISSION = max(light, vec3(0.0)) + ALBEDO * fill;
	// Damp skin catches the light at a glancing angle.
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += base_color * grazing * (0.12 + tone * 0.2);
#ifdef FAR_AWAY
	FOG = vec4(haze_color, mix(0.92, own_haze, smoothstep(-30.0, 8.0, rest.y)));
#endif
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	band_jitter = tone * 0.5 * brush_strength;
	cloud_shade = 1.0;
}
