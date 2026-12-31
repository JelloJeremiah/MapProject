shader_type spatial;
render_mode cull_disabled;
// Fish that circle a spot in schools (WaterLife). INSTANCE_CUSTOM: where on the circle, its radius, speed in turns, length of the fish.
// COLOR is the fish's own color, and in alpha its pattern: 0 plain, 0.5 bands, 1 white patches. UV.x runs from nose to tail, UV.y from belly to back.

#include "res://shaders/graphic_light.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 place;
varying float own;

void vertex() {
	float size = INSTANCE_CUSTOM.w;
	own = fract(INSTANCE_CUSTOM.x * 7.31);
	float turn = INSTANCE_CUSTOM.x + TIME * INSTANCE_CUSTOM.z + 0.35 * sin(TIME * 0.23 + INSTANCE_CUSTOM.y * 9.0);
	float around = INSTANCE_CUSTOM.y * (1.0 + 0.16 * sin(TIME * 0.31 + own * 6.28));
	vec3 at = vec3(cos(turn) * around, 0.07 * sin(TIME * 0.7 + own * 6.28), sin(turn) * around);
	vec2 ahead = vec2(-sin(turn), cos(turn)) * sign(INSTANCE_CUSTOM.z);
	// They dart aside from whoever wades by.
	vec2 middle = (MODEL_MATRIX * vec4(at, 1.0)).xz;
	vec2 away = middle - nearby_feet.xz;
	float fright = smoothstep(2.6, 0.4, length(away));
	at.xz += away / max(length(away), 0.1) * fright * 1.5;
	vec3 body = VERTEX * size;
	float wag = sin(TIME * (7.0 + 6.0 * fright) + own * 6.28 - UV.x * 3.6);
	body.x += wag * size * 0.13 * UV.x * UV.x;
	// +Z is ahead.
	mat3 facing = mat3(vec3(ahead.y, 0.0, -ahead.x), vec3(0.0, 1.0, 0.0), vec3(ahead.x, 0.0, ahead.y));
	VERTEX = at + facing * body;
	NORMAL = facing * NORMAL;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color = COLOR.rgb;
	float patch_here = texture(noise, vec2(UV.x * 0.21 + own * 3.0, UV.y * 0.09 + own)).r;
	float bands = smoothstep(0.15, 0.3, sin(UV.x * 21.0 + 0.6));
	color = mix(color, vec3(0.98, 0.95, 0.88), COLOR.a > 0.75 ? smoothstep(0.49, 0.52, patch_here) : 0.0);
	color = mix(color, color * vec3(0.12, 0.14, 0.25), COLOR.a > 0.25 && COLOR.a < 0.75 ? bands * step(UV.x, 0.8) * 0.8 : 0.0);
	color = mix(mix(color, vec3(1.0), 0.2), color, smoothstep(0.1, 0.4, UV.y)); // A pale belly.
	ALBEDO = color * 0.8;
	middle_tone = color * 0.5;
	bright_tone = color * 0.8;
	form_normal = NORMAL;
	tone_nudge = 0.0;
	cloud_shade = cloud_shadow_at(noise, place.xz, TIME);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
}
