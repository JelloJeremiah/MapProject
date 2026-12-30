shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Bushes, ferns, broad leaves and wildflowers: sways in gusts and leans away from the character.
// ROUGHNESS 0 tells the outline pass to leave these alone.

#include "res://shaders/wind.gdshaderinc"
#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

global uniform float wind_strength;
global uniform vec4 grass_press; // Where feet last touched the ground, and how hard they press.

uniform vec3 base_color : source_color = vec3(1.0);
uniform sampler2D picture : source_color, hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float recolor = 0.0; // 0 keeps the picture's own colors, 1 uses base_color with only its light and dark.
uniform float plant_height = 1.0; // Of the model before scaling, in metres.
uniform float plant_reach = 0.3; // How far it spreads from its root before scaling.
uniform float give = 1.0; // How easily it sways and leans. Bushes are stiffer than flowers.
uniform float roundness = 0.35; // 1 shades it as one round mass, 0 as flat leaves facing the sky.
uniform bool rolling_wind = false; // Bends to the shared gusts of wind.gdshaderinc.
uniform float vanish_at = 0.0; // Small plants shrink into the ground at this distance. 0 means never.

varying vec3 world_position;
varying vec3 soft_normal;
varying float upward;
varying float height_share;
varying vec3 tint; // Each plant has its own.
varying float hollow; // Baked into the models: 0 deep inside the plant, 1 on the outside.

void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
	hollow = COLOR.g;
	vec3 root = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	height_share = clamp((VERTEX.y - root.y) / (plant_height * size), 0.0, 1.0);
	float tip = height_share * height_share;
	float tall = min(plant_height * size, 1.2);
	float gust = textureLod(noise, root.xz * 0.012 - vec2(TIME * 0.035, TIME * -0.05), 0.0).r;
	float flutter = sin(TIME * 2.6 + VERTEX.x * 2.1 + VERTEX.z * 2.7) * 0.05;
	vec2 lean = vec2(0.45, 0.8) * ((gust - 0.35) * 0.7 + flutter) * wind_strength;
	if (rolling_wind) {
		vec2 wind = wind_at(noise, root.xz, TIME);
		lean = GUST_WAY * (0.03 + wind.x * 0.12 + (wind.y - 0.5) * 0.1 + flutter * 0.5) * wind_strength;
	}
	// Measured from the root, so a whole plant leans one way instead of being pulled apart.
	vec2 away = root.xz - grass_press.xz;
	float reach = plant_reach * size;
	float near = 1.0 - smoothstep(reach * 0.4, reach + 0.7, length(away));
	near *= 1.0 - smoothstep(0.6, 1.4, abs(root.y - grass_press.y));
	lean += normalize(away + vec2(0.001)) * near * grass_press.w;
	lean *= give * tall;
	VERTEX.xz += lean * tip;
	VERTEX.y -= dot(lean, lean) / max(tall, 0.1) * tip * 0.4;
	if (vanish_at > 0.0) {
		float keep = 1.0 - smoothstep(vanish_at * 0.75, vanish_at, distance(root, CAMERA_POSITION_WORLD));
		VERTEX = mix(root, VERTEX, keep);
	}
	world_position = VERTEX;
	vec3 facing = normalize(NORMAL);
	if (roundness < 1.0) {
		facing *= sign(facing.y + 0.0001); // Leaves have an underside too, which would shade far too dark.
	}
	vec3 shade_normal = normalize(mix(vec3(0.0, 1.0, 0.0), facing, roundness));
	upward = shade_normal.y;
	soft_normal = (VIEW_MATRIX * vec4(shade_normal, 0.0)).xyz;
}

void fragment() {
	vec4 leaf = texture(picture, UV);
	// Plants right in front of the camera thin out so they never block the view.
	float near_fade = smoothstep(1.2, 2.8, length(VERTEX));
	float speckle = fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
	if (leaf.a < 0.5 || (speckle >= near_fade && near_fade < 1.0)) {
		discard;
	}
	float tone = texture(brush, world_position.xz * 0.6 + world_position.y * 0.45).r - 0.5;
	float light_and_dark = dot(leaf.rgb, vec3(0.3, 0.6, 0.1));
	vec3 color = mix(leaf.rgb, base_color * mix(1.0, clamp(light_and_dark * 5.0, 0.45, 1.3), step(light_and_dark, 0.95)), recolor);
	color *= tint * mix(0.62, 1.0, hollow);
	color *= 1.0 + tone * 0.6;
	color *= vec3(1.0 + tone * 0.3, 1.0, 1.0 - tone * 0.35);
	color *= mix(0.72, 1.2, height_share); // Darker down among the stems.
	color *= 1.0 - wetness * 0.3;
	color = mix(color, SNOW_COLOR, snow_cover * smoothstep(-0.05, 0.6, upward + tone * 0.6) * mix(0.35, 0.9, height_share));
	float contact;
	vec3 bounce;
	nearby_at(world_position, vec3(0.0, upward, 0.0), contact, bounce);
	ALBEDO = color * mix(contact, 1.0, height_share);
	EMISSION = color * bounce * 0.6;
	NORMAL = normalize(soft_normal);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	band_jitter = tone * 0.35;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
