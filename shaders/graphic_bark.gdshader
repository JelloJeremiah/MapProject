shader_type spatial;
// Trunks of the graphic trees: the project's real bark, drawn in a few clear tones. Furrows are dark lines, ridges catch the light.
// UV runs around the wood (x, a whole number of times) and along it in metres (y).
// COLOR.r darkens the wood where leaves hang over it, COLOR.g is 1 at the foot of the trunk.

#include "res://shaders/graphic_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
global uniform float quiet_land;
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif

uniform vec3 bright_color : source_color = vec3(0.66, 0.45, 0.31);
uniform vec3 middle_color : source_color = vec3(0.5, 0.32, 0.23);
uniform vec3 shade_color : source_color = vec3(0.3, 0.2, 0.24);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap_anisotropic; // The same materials as everything else.
uniform sampler2DArray bumps : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float bark_width = 1.0; // Metres before the bark repeats.
uniform float furrows = 1.0; // How strongly they show.
uniform bool papery = false; // Birch: smooth and pale, with dark dashes across.
uniform vec3 moss_color : source_color = vec3(0.42, 0.52, 0.22);

const float BARK = 5.0; // PaintKit.Surface.BARK.

varying vec3 world_position;
varying float upward;
varying vec3 smooth_way; // The wood's own normal, before the bark.

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	smooth_way = MODELVIEW_NORMAL_MATRIX * NORMAL;
}

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && is_cut_away(world_position, CAMERA_POSITION_WORLD, FRAGCOORD.xy, false)) {
		discard;
	}
#endif
	float stroke = texture(noise, vec2(UV.x, UV.y * 0.06)).r - 0.5;
	vec2 at = vec2(UV.x, UV.y / bark_width);
	vec4 bark = texture(surfaces, vec3(at, BARK));
	vec2 lean = texture(bumps, vec3(at, BARK)).rg * 2.0 - 1.0;
	float furrow = (1.0 - smoothstep(0.2, 0.42, bark.r)) * furrows;
	float ridge = smoothstep(0.55, 0.72, bark.r) * furrows;
	if (papery) {
		// Short dashes across the wood, and old black scars toward the foot.
		float dash = texture(noise, vec2(UV.x * 1.0, UV.y * 6.0)).r + (texture(noise, vec2(UV.x * 2.0, UV.y * 0.5 + 0.4)).r - 0.5) * 0.7;
		float scar = texture(noise, vec2(UV.x * 2.0, UV.y * 0.8 + 0.7)).r + COLOR.g * 0.14;
		furrow = max(smoothstep(0.585, 0.61, dash), smoothstep(0.62, 0.65, scar) * COLOR.g);
		ridge = 0.0;
		lean *= 0.25;
	}
	// Which way is around the wood and which is along it, as the camera sees them.
	vec3 run = dFdx(VERTEX) * dFdy(UV.y) - dFdy(VERTEX) * dFdx(UV.y);
	vec3 smooth_normal = normalize(smooth_way);
	vec3 around = normalize(run - smooth_normal * dot(run, smooth_normal) + vec3(0.00001));
	if (dFdx(VERTEX.x) * dFdy(VERTEX.y) * (dFdx(UV.x) * dFdy(UV.y) - dFdy(UV.x) * dFdx(UV.y)) < 0.0) {
		around = -around;
	}
	vec3 along = cross(smooth_normal, around);
	// Bumps change only the light, never NORMAL, or every furrow would get an outline.
	form_normal = normalize(smooth_normal + (around * lean.x + along * lean.y) * 0.55 * furrows);
	float moss = COLOR.g * smoothstep(0.44, 0.54, texture(noise, world_position.xz * 0.21 + world_position.y * 0.13).r + COLOR.g * 0.12 + (bark.r - 0.5) * 0.25);
	float shaded = mix(0.72, 1.0, COLOR.r) * (1.0 - furrow * 0.42) * (1.0 + ridge * 0.1) * (1.0 + (bark.b - 0.5) * 0.3) * (1.0 - wetness * 0.3);
	float snowy = snow_cover * smoothstep(0.35, 0.6, upward);
	vec3 bright_dye = mix(bright_color, moss_color * 1.25, moss);
	vec3 middle_dye = mix(middle_color, moss_color * 0.85, moss);
	vec3 shade_dye = mix(shade_color, moss_color * vec3(0.62, 0.72, 0.8), moss);
	middle_tone = mix(middle_dye * shaded, SNOW_COLOR * 0.9, snowy);
	bright_tone = mix(bright_dye * shaded, SNOW_COLOR, snowy);
	ALBEDO = mix(shade_dye * shaded, SNOW_COLOR, snowy * 0.85);
	float contact;
	vec3 bounce;
	nearby_at(world_position, normalize((INV_VIEW_MATRIX * vec4(smooth_way, 0.0)).xyz), contact, bounce);
	EMISSION = middle_color * bounce * contact;
	ALBEDO *= contact;
	middle_tone *= contact;
	bright_tone *= contact;
	NORMAL = smooth_normal;
	ROUGHNESS = quiet_land > 0.5 ? 0.0 : 0.9;
	SPECULAR = 0.0;
	AO = mix(0.5, 1.0, COLOR.r) * mix(0.75, 1.0, upward * 0.5 + 0.5);
	AO_LIGHT_AFFECT = 0.0;
	tone_nudge = stroke * 0.4;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
