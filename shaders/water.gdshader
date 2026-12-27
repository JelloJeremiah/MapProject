shader_type spatial;
render_mode cull_disabled;
// Streams, falls and lakes: painted ripples, sky-colored sheen, foam where it is steep.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

global uniform vec3 water_sheen;

uniform vec3 deep_color : source_color = vec3(0.07, 0.3, 0.4);
uniform float ripple_scale = 0.35;
uniform float flow_speed = 0.12;
uniform bool flows_along_uv = true;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 at = flows_along_uv ? UV : world_position.xz;
	at *= ripple_scale;
	float flow = TIME * flow_speed;
	float first = texture(brush, at * vec2(1.0, 0.35) + vec2(0.0, -flow)).r;
	float second = texture(brush, at * vec2(1.7, 0.6) + vec2(0.4, -flow * 1.6)).r;
	float ripple = (first + second) * 0.5;
	float steep = 1.0 - smoothstep(0.35, 0.85, abs(world_normal.y));
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);

	float sheen = clamp(grazing * 0.7 + (ripple - 0.5) * 1.1, 0.0, 1.0);
	float foam = smoothstep(0.62, 0.7, ripple + steep * 0.28);
	if (flows_along_uv) {
		// Foam along the banks. UV.x runs across the stream, in metres from the middle.
		foam = max(foam * 0.7, smoothstep(1.75, 2.15, abs(UV.x) + (first - 0.5) * 1.3) * 0.55);
	}
	ALBEDO = mix(deep_color, vec3(0.85, 0.92, 0.95), clamp(foam, 0.0, 1.0) * 0.8);
	ALBEDO *= 1.0 - sheen * 0.5;
	EMISSION = water_sheen * sheen * 0.7 * (1.0 - foam * 0.6);
	// A little light from within keeps the water blue-green instead of gray.
	EMISSION += deep_color * dot(water_sheen, vec3(0.8)) * (1.0 - foam);
	if (rainfall > 0.0) {
		float near = 1.0 - smoothstep(10.0, 28.0, length(VERTEX));
		EMISSION += water_sheen * rain_rings(world_position.xz * 0.8, TIME) * near * 1.1;
	}
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	band_jitter = (ripple - 0.5) * 0.6;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
