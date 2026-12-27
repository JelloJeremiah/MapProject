shader_type spatial;
render_mode cull_disabled;
// Far lakes, seen from above (the river has its own river.gdshader): painted ripples, sky-colored sheen, foam where it is steep.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

global uniform vec3 water_sheen;

uniform vec3 deep_color : source_color = vec3(0.07, 0.3, 0.4);
uniform vec3 shallow_color : source_color = vec3(0.32, 0.48, 0.42);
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
	vec3 body_color = deep_color;
	if (flows_along_uv) {
		// COLOR: red is depth in metres, green is foam from stones, blue is open pool water.
		float calm = COLOR.b;
		foam *= mix(0.7, 0.35, calm);
		foam = max(foam, smoothstep(0.24, 0.06, COLOR.r + (first - 0.5) * 0.35) * 0.6);
		foam = max(foam, smoothstep(0.4, 0.75, COLOR.g + (ripple - 0.5) * 1.3));
		// Rings and churned foam spread from where the waterfall lands. UV2.x is metres from there.
		float churn = smoothstep(4.2, 0.8, UV2.x + (first - 0.5) * 4.0);
		float rings = sin(UV2.x * 3.6 - TIME * 3.0 + (second - 0.5) * 3.0) * exp(-UV2.x * 0.22);
		foam = max(foam, max(churn, smoothstep(0.35, 0.75, rings) * 0.6));
		sheen = clamp(sheen + rings * 0.35, 0.0, 1.0);
		// Shallow water shows the pebbles below, deep water is darker.
		body_color = mix(shallow_color, deep_color, smoothstep(0.05, 0.5, COLOR.r));
	}
	ALBEDO = mix(body_color, vec3(0.85, 0.92, 0.95), clamp(foam, 0.0, 1.0) * 0.8);
	ALBEDO *= 1.0 - sheen * 0.5;
	EMISSION = water_sheen * sheen * 0.7 * (1.0 - foam * 0.6);
	// A little light from within keeps the water blue-green instead of gray.
	EMISSION += body_color * dot(water_sheen, vec3(0.8)) * (1.0 - foam);
	if (rainfall > 0.0) {
		float near = 1.0 - smoothstep(10.0, 28.0, length(VERTEX));
		EMISSION += water_sheen * rain_rings(world_position.xz * 0.8, TIME) * near * 1.1;
	}
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	band_jitter = (ripple - 0.5) * 0.6;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
