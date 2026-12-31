shader_type spatial;
render_mode cull_disabled;
// Plants, blossoms and stones on the bed of shallow water (WaterLife). COLOR.rgb is light and dark, COLOR.a how much of the
// plant's own color a spot takes instead of leaf green. UV.y is how freely it sways. INSTANCE_CUSTOM is that color, and a moment.

#include "res://shaders/graphic_light.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 leaf_color : source_color = vec3(0.30, 0.62, 0.22);

varying vec3 tint;
varying vec3 place;

void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float own = INSTANCE_CUSTOM.a * 6.28;
	// Slow and all in one direction at a time, as the water moves over them.
	float drift = sin(TIME * 0.8 + place.x * 0.35 + place.z * 0.22) * 0.7 + sin(TIME * 1.7 + own + UV.y * 2.2) * 0.3;
	vec3 way = (inverse(MODEL_MATRIX) * vec4(0.86, 0.0, 0.51, 0.0)).xyz;
	VERTEX += normalize(way) * drift * UV.y * UV.y * 0.2;
}

void fragment() {
	vec3 color = mix(leaf_color, tint, COLOR.a) * COLOR.rgb;
	ALBEDO = color * 0.75;
	middle_tone = color * 0.5;
	bright_tone = color * 0.8;
	form_normal = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + NORMAL * 0.6);
	tone_nudge = 0.0;
	cloud_shade = cloud_shadow_at(noise, place.xz, TIME);
	ROUGHNESS = 0.0; // No outlines.
	SPECULAR = 0.0;
}
