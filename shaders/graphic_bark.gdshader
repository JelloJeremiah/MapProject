shader_type spatial;
// Trunks of the graphic trees: flat tones with a few long, broad strokes along the wood.
// UV runs around the wood (x) and along it in metres (y). COLOR.r darkens the wood where leaves hang over it.

#include "res://shaders/graphic_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif

uniform vec3 bright_color : source_color = vec3(0.66, 0.45, 0.31);
uniform vec3 middle_color : source_color = vec3(0.5, 0.32, 0.23);
uniform vec3 shade_color : source_color = vec3(0.3, 0.2, 0.24);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;
varying float upward;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	form_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
}

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && is_cut_away(world_position, CAMERA_POSITION_WORLD, FRAGCOORD.xy, false)) {
		discard;
	}
#endif
	float stroke = texture(noise, vec2(UV.x * 0.5, UV.y * 0.035)).r - 0.5;
	float dark_stroke = smoothstep(0.07, 0.1, stroke) * 0.13;
	float shaded = mix(0.72, 1.0, COLOR.r) * (1.0 - dark_stroke) * (1.0 - wetness * 0.3);
	float snowy = snow_cover * smoothstep(0.35, 0.6, upward);
	middle_tone = mix(middle_color * shaded, SNOW_COLOR * 0.9, snowy);
	bright_tone = mix(bright_color * shaded, SNOW_COLOR, snowy);
	ALBEDO = mix(shade_color * shaded, SNOW_COLOR, snowy * 0.85);
	float contact;
	vec3 bounce;
	nearby_at(world_position, normalize((INV_VIEW_MATRIX * vec4(form_normal, 0.0)).xyz), contact, bounce);
	EMISSION = middle_color * bounce * contact;
	ALBEDO *= contact;
	middle_tone *= contact;
	bright_tone *= contact;
	NORMAL = normalize(form_normal);
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
	AO = mix(0.5, 1.0, COLOR.r) * mix(0.75, 1.0, upward * 0.5 + 0.5);
	AO_LIGHT_AFFECT = 0.0;
	tone_nudge = stroke * 0.9;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
