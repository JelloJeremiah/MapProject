// Characters drawn in watercolor and pencil: one soft-edged shadow, with pencil lines inside it.
// Shared by ink.gdshader and ink_cut.gdshader.

#include "res://shaders/weather.gdshaderinc"

global uniform float band_softness;
global uniform float rim_strength;
global uniform float cloud_shadow_strength;
global uniform float brush_strength;
global uniform vec3 water_sheen;

uniform vec3 base_color : source_color = vec3(1.0);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform float picture_brightness = 1.0;
uniform float picture_lift = 1.0; // Below 1 brightens dark parts more than light parts.
uniform float hatch_amount = 0.25; // How dark the pencil lines in the shade are.
uniform float hatch_spacing = 4.5; // Pixels between lines on a 1080p screen.
uniform float rim_amount = 1.0;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;
varying flat vec2 anchor; // Where the character stands on screen, so the lines move along with them.
varying float edge_wobble;
varying float cloud_shade;
#ifdef HAIR
uniform vec3 depth_color : source_color = vec3(0.48, 0.32, 0.29); // What the hair tends toward where locks overlap.
#endif

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 middle = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + vec3(0.0, 1.0, 0.0), 1.0);
	anchor = middle.xy / max(middle.w, 0.01) * 0.5 + 0.5;
}

// One set of slightly uneven, broken pencil lines.
float pencil(vec2 at, float angle, float width) {
	vec2 along = vec2(cos(angle), sin(angle));
	float across = dot(at, vec2(-along.y, along.x)) + (texture(noise, at * 0.004).r - 0.5) * 3.0;
	float line = floor(across);
	float chance = fract(sin(line * 12.9898) * 43758.5453);
	float gaps = smoothstep(0.15, 0.45, fract(dot(at, along) * 0.06 + chance * 7.0) + chance * 0.35);
	return smoothstep(1.0 - width, 1.0, abs(fract(across) - 0.5) * 2.0) * gaps * (0.55 + 0.45 * chance);
}

void fragment() {
	vec4 paint = texture(picture, UV);
#ifdef CUT_OUT
	if (paint.a < 0.35) {
		discard;
	}
#endif
	vec3 color = base_color * pow(paint.rgb, vec3(picture_lift)) * picture_brightness;
#ifdef HAIR
	color *= mix(vec3(1.0), depth_color, smoothstep(0.1, 0.9, UV2.x)) * mix(0.94, 1.05, UV2.y);
#endif
	float wash = texture(brush, UV * 1.3).r - 0.5;
	color *= 1.0 + wash * 0.22 * brush_strength;
	color = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, 0.94);

	float upward = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	vec3 shine = vec3(0.0);
	if (wetness > 0.0) {
		color = mix(color, color * color * 0.55 + color * 0.38, wetness * 0.5);
		shine = water_sheen * wetness * 0.5 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.35;
	}
	if (snow_cover > 0.0) {
		float settled = smoothstep(0.0, 0.22, upward + (texture(noise, UV * 3.0).r - 0.5) * 0.5 - mix(1.25, 0.6, snow_cover)) * 0.45;
		color = mix(color, SNOW_COLOR, settled);
	}

	float screen = VIEWPORT_SIZE.y / 1080.0;
	vec2 at = (SCREEN_UV - anchor) * VIEWPORT_SIZE / (hatch_spacing * max(screen, 0.7));
	// The hand presses harder in some places than others, so the lines come and go.
	float lines = pencil(at, -0.95, 0.8) * mix(0.25, 1.0, smoothstep(0.35, 0.65, texture(noise, at * 0.011 + 0.4).r));
	// Lines sit in the light that shade is made of, so they fade away where the sun falls.
	float near = 1.0 - smoothstep(3.0, 10.0, length(VERTEX));
	AO = 1.0 - clamp(lines, 0.0, 1.0) * hatch_amount * near;
	AO_LIGHT_AFFECT = 0.0;
	ALBEDO = max(color, vec3(0.0));
	EMISSION = max(shine, vec3(0.0));
	ROUGHNESS = 0.75; // Tells finish.gdshader to keep the fine lines.
	SPECULAR = 0.0;
	edge_wobble = (texture(noise, UV * 4.0).r - 0.5) * 0.16;
	float cover = texture(noise, world_position.xz * 0.0021 + vec2(TIME * 0.0035, TIME * 0.002)).r;
	cloud_shade = 1.0 - smoothstep(0.5, 0.64, cover) * cloud_shadow_strength;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float soft = clamp(band_softness * 0.4, 0.02, 0.2);
	float lit = smoothstep(-soft, soft, facing + edge_wobble - 0.08);
	float shade = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		shade = smoothstep(0.25, 0.75, ATTENUATION + edge_wobble) * cloud_shade;
	}
	DIFFUSE_LIGHT += lit * shade * LIGHT_COLOR / PI;
	float behind = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * smoothstep(-0.35, 0.35, facing) * (0.35 + behind);
	SPECULAR_LIGHT += rim * rim_amount * rim_strength * shade * LIGHT_COLOR / PI;
}
