shader_type spatial;
render_mode cull_disabled;
// Solid things: ground, stone, wood, cloth. Color varies in visible brush strokes.

#include "res://shaders/paint_light.gdshaderinc"

global uniform float brush_strength;

uniform vec3 base_color : source_color = vec3(1.0);
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
uniform float stroke_scale = 0.22;
// For characters: a color picture wrapped on the model, with strokes that move along with it.
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform float picture_brightness = 1.0;
uniform float picture_lift = 1.0; // Below 1 brightens dark parts more than light parts.
uniform bool strokes_follow_uv = false;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float strokes(vec3 position, vec3 weights) {
	return texture(brush, position.zy).r * weights.x
			+ texture(brush, position.xz).r * weights.y
			+ texture(brush, position.xy).r * weights.z;
}

void fragment() {
	vec3 weights = pow(abs(world_normal), vec3(4.0));
	weights /= weights.x + weights.y + weights.z;
	// Bigger strokes far away, so mountains look painted too.
	float distance_to_eye = length(VERTEX);
	float far_mix = smoothstep(40.0, 260.0, distance_to_eye);
	float near_tone = strokes(world_position * stroke_scale, weights);
	float broad_tone = strokes(world_position * stroke_scale * 0.27 + 0.37, weights);
	float far_tone = strokes(world_position * 0.0045, weights);
	float tone = mix(near_tone * 0.55 + broad_tone * 0.45, far_tone, far_mix) - 0.5;

	if (strokes_follow_uv) {
		tone = texture(brush, UV * stroke_scale).r - 0.5;
	}

	vec3 color = base_color * COLOR.rgb * pow(texture(picture, UV).rgb, vec3(picture_lift)) * picture_brightness;
	color *= 1.0 + tone * 0.85 * brush_strength;
	// Light strokes lean warm and dark strokes lean cool, as a painter would mix them.
	color *= mix(vec3(1.0), vec3(1.0 + tone * 0.35, 1.0, 1.0 - tone * 0.45), brush_strength);
	ALBEDO = max(color, vec3(0.0));
	EMISSION = glow_color * glow_energy;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	band_jitter = tone * 0.5 * brush_strength;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
