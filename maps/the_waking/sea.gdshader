shader_type spatial;
// A black, heavy sea with slow swells. Pale things drift underneath.

#include "res://shaders/paint_light.gdshaderinc"

global uniform vec3 water_sheen;

uniform vec3 deep_color : source_color = vec3(0.03, 0.05, 0.06);
uniform vec3 sky_color : source_color = vec3(0.13, 0.19, 0.2);
uniform vec3 below_color : source_color = vec3(0.3, 0.8, 0.6);
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;

float swell(vec2 at) {
	return texture(noise, at * 0.0052 + vec2(TIME * 0.0032, TIME * 0.0014)).r + texture(noise, at * 0.017 - vec2(TIME * 0.005, 0.0)).r * 0.3;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_position.xz;
	float here = swell(at);
	vec3 lean = normalize(vec3((here - swell(at + vec2(3.0, 0.0))) * 14.0, 1.0, (here - swell(at + vec2(0.0, 3.0))) * 14.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(lean, 0.0)).xyz);
	float dabs = texture(brush, at * vec2(0.03, 0.05) + here * 0.2).r - 0.5;
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float foam = smoothstep(0.03, 0.0, abs(here - 0.78 + dabs * 0.06));
	ALBEDO = deep_color * (1.0 + dabs) + vec3(0.1, 0.12, 0.12) * foam;
	EMISSION = sky_color * grazing * (0.55 + dabs * 0.5);
	float shape = texture(noise, at * 0.0034 - vec2(TIME * 0.0021, TIME * 0.0009) + 0.31).r;
	EMISSION += below_color * smoothstep(0.66, 0.85, shape + dabs * 0.05) * 0.16 * (1.0 - grazing);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	band_jitter = dabs * 0.4;
	cloud_shade = 1.0;
}
