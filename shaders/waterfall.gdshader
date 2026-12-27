shader_type spatial;
render_mode cull_disabled;
// Falling water: streaks that speed up as they drop, tearing into strands toward the edges and the foot.
// COLOR.r is how far down, COLOR.g how close to the edge, COLOR.b a different pattern for each sheet.
// ROUGHNESS 0 tells the outline pass to leave this alone.

#include "res://shaders/paint_light.gdshaderinc"

global uniform vec3 water_sheen;

uniform vec3 deep_color : source_color = vec3(0.2, 0.5, 0.58);
// 1 is real speed. A little slower looks taller and calmer.
uniform float fall_speed = 0.75;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;

void vertex() {
	float wobble = sin(TIME * 2.3 + UV.x * 1.7 - UV.y * 5.0) * 0.06 + sin(TIME * 1.1 + COLOR.b * 9.0) * 0.08;
	VERTEX.xz += vec2(wobble, wobble * 0.6) * COLOR.r;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float moment = UV.y - TIME * fall_speed;
	float wide = texture(brush, vec2(UV.x * 0.22 + COLOR.b, moment * 0.16)).r;
	float fine = texture(brush, vec2(UV.x * 0.6 + 0.3, moment * 0.3 + COLOR.b)).r;
	float gusts = texture(noise, vec2(UV.x * 0.05 + COLOR.b, moment * 0.22)).r;
	float streak = wide * 0.55 + fine * 0.45;
	// The sheet is whole at the lip and ragged at the sides and lower down.
	float tear = smoothstep(0.55, 1.0, COLOR.g) * 0.55 + COLOR.r * 0.16 + (COLOR.b > 0.0 ? 0.16 : 0.0);
	if (streak * 0.75 + gusts * 0.35 < tear + 0.12) {
		discard;
	}
	float white = smoothstep(0.36, 0.62, streak + COLOR.r * 0.22 + (COLOR.b > 0.0 ? 0.08 : 0.0));
	vec3 color = mix(deep_color, vec3(0.86, 0.93, 0.96), white);
	ALBEDO = color * (0.9 + (fine - 0.5) * 0.35);
	EMISSION = water_sheen * mix(0.12, 0.3, white);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	band_jitter = (streak - 0.5) * 0.5;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
