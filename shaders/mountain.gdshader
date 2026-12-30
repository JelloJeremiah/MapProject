shader_type spatial;
render_mode cull_disabled;
// Far mountains: broad faces with one sunlit and one shaded side, snow above, woods at the foot, and haze in layers.
// COLOR: height from foot to summit, how tall the mountain is, a number of its own for each face, depth in the haze.
// ROUGHNESS 0 tells the outline pass to leave these alone.

#include "res://shaders/graphic_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

uniform vec3 rock_color : source_color = vec3(0.45, 0.42, 0.5);
uniform vec3 snow_color : source_color = vec3(0.85, 0.85, 0.9);
uniform vec3 slope_color : source_color = vec3(0.3, 0.45, 0.3);
uniform vec3 air_color : source_color = vec3(0.6, 0.7, 0.85);
uniform float air = 0.5;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(NORMAL);
}

void fragment() {
	vec3 side = normalize(vec3(-world_position.z, 0.0, world_position.x));
	float along = dot(world_position, side) + length(world_position.xz) * 0.3;
	float dab = texture(noise, vec2(along, world_position.y * 1.5) * 0.0016 + COLOR.b).r - 0.5;
	float fine = texture(noise, vec2(along * 0.0062, world_position.y * 0.0017) + COLOR.b * 0.3).r - 0.5; // Tongues of snow that hang down.
	vec3 outward = world_normal * sign(world_normal.y + 0.0001);
	float metres = COLOR.r * COLOR.g * 1500.0;
	// Woods climb the foot and thin out along a ragged line; snow lies above another one, deeper on gentle faces.
	float woods = 1.0 - smoothstep(-0.02, 0.05, metres / 1500.0 - 0.1 - dab * 0.13);
	float white = smoothstep(-8.0, 24.0, metres - 500.0 + dab * 260.0 + fine * 420.0 + (outward.y - 0.5) * 420.0);
	white = max(white, snow_cover * smoothstep(0.1, 0.4, outward.y + dab));
	vec3 color = rock_color * (1.0 + (COLOR.b - 0.5) * 0.16 + dab * 0.3);
	color = mix(color, slope_color * (1.0 + dab * 0.3), woods * 0.85);
	color = mix(color, snow_color, white);
	ALBEDO = color * 0.92;
	middle_tone = color * 0.8;
	bright_tone = color * vec3(1.12, 1.08, 1.0);
	// The faces are read a little steeper than they are, so each clearly belongs to the light or to the shade.
	vec3 facing = normalize(vec3(outward.x * 1.35, outward.y, outward.z * 1.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(facing, 0.0)).xyz);
	form_normal = NORMAL;
	tone_nudge = dab * 0.22 + fine * 0.1;
	cloud_shade = mix(1.0, cloud_shadow_at(noise, world_position.xz * 0.16, TIME * 0.4), 0.7);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	// Haze in layers: each range lies deeper in it, and it is thickest at the foot.
	float low = 1.0 - smoothstep(0.0, 420.0, metres);
	float veil = 1.0 - (1.0 - min(air, 1.0) * mix(0.22 + max(air - 1.0, 0.0) * 0.7, 1.0, COLOR.a)) * (1.0 - low * min(air, 1.2) * 0.8);
	FOG = vec4(air_color, clamp(veil, 0.0, 0.97));
}
