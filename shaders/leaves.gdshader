shader_type spatial;
render_mode cull_disabled;
// Tree canopies made of many leaf dabs, shaded as one soft round mass.
// ROUGHNESS 0 tells the outline pass to leave these alone.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif

global uniform float wind_strength;

uniform vec3 base_color : source_color = vec3(0.3, 0.5, 0.3);
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;
varying vec3 round_normal;
varying float upward;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 0.9 + place.x * 0.35 + place.z * 0.3) * 0.09;
	float rustle = sin(TIME * 3.1 + place.x * 2.0 + place.y * 2.7) * 0.035;
	VERTEX += vec3(sway + rustle, rustle * 0.6, sway * 0.6 - rustle) * wind_strength;
	world_position = place;
	round_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && is_cut_away(world_position, CAMERA_POSITION_WORLD, FRAGCOORD.xy, false)) {
		discard;
	}
#endif
	vec2 offset = UV - 0.5;
	// Leaves right in front of the camera thin out so they never block the view.
	float near_fade = smoothstep(2.0, 5.5, length(VERTEX));
	float speckle = fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
	if (speckle >= near_fade && near_fade < 1.0) {
		discard;
	}
	float ragged = texture(brush, UV * 0.35 + COLOR.gb).r - 0.5;
	if (length(offset * vec2(1.0, 1.7)) + ragged * 0.4 > 0.42) {
		discard;
	}
	// COLOR.r is a random tone for each dab.
	float tone = COLOR.r - 0.5;
	vec3 color = base_color * (1.0 + tone * 0.6);
	color *= vec3(1.0 + tone * 0.35, 1.0, 1.0 - tone * 0.4);
	color *= 1.0 - wetness * 0.3;
	color = mix(color, SNOW_COLOR, snow_cover * smoothstep(-0.05, 0.45, upward + tone * 0.7));
	float contact;
	vec3 bounce;
	nearby_at(world_position, vec3(0.0, upward, 0.0), contact, bounce);
	ALBEDO = color;
	EMISSION = color * bounce * 0.6;
	NORMAL = normalize(round_normal);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	band_jitter = tone * 0.35;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
