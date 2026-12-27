// The painted surface itself, shared by paint.gdshader and paint_mirrored.gdshader.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

global uniform float brush_strength;
global uniform vec3 water_sheen;

uniform vec3 base_color : source_color = vec3(1.0);
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
uniform float glow_up_close = 1.0; // Share of the glow left when standing next to it. Below 1 keeps it from blinding.
uniform float stroke_scale = 0.22;
// For characters: a color picture wrapped on the model, with strokes that move along with it.
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform float picture_brightness = 1.0;
uniform float picture_lift = 1.0; // Below 1 brightens dark parts more than light parts.
uniform bool strokes_follow_uv = false;
uniform float snow_catch = 0.0; // Extra snow on things such as pine branches.
uniform float crag = 0.0; // Cracked, layered, mossy rock. UV must be metres along and up the face.
uniform vec3 moss_color : source_color = vec3(0.4, 0.5, 0.25);
uniform float moss_amount = 0.5;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

#ifdef CUT_BELOW_WATER
uniform vec4 water_plane = vec4(0.0, 1.0, 0.0, -1000.0);
#endif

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

// Splits a rock face into rough blocks. Returns distance to the nearest crack and a random tone per block.
vec2 rock_blocks(vec2 at) {
	vec2 cell = floor(at);
	vec2 inside = at - cell;
	float first = 9.0;
	float second = 9.0;
	float tone = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 near_cell = vec2(float(x), float(y));
			vec2 seed = fract(sin(vec2(dot(cell + near_cell, vec2(127.1, 311.7)), dot(cell + near_cell, vec2(269.5, 183.3)))) * 43758.5);
			float away = length(near_cell + 0.1 + seed * 0.8 - inside);
			if (away < first) {
				second = first;
				first = away;
				tone = seed.x;
			} else {
				second = min(second, away);
			}
		}
	}
	return vec2(second - first, tone);
}

void fragment() {
#ifdef CUT_BELOW_WATER
	if (dot(world_position, water_plane.xyz) < water_plane.w) {
		discard;
	}
#endif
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
	if (crag > 0.0) {
		float close_up = crag * (1.0 - smoothstep(35.0, 100.0, distance_to_eye));
		float warp = texture(noise, UV * 0.05).r - 0.5;
		// Thin layers of warmer and cooler stone.
		float layers = texture(noise, vec2(UV.x * 0.004, UV.y * 0.07 + UV.x * 0.012 + warp * 0.5)).r - 0.5;
		color *= 1.0 + layers * vec3(0.75, 0.55, 0.4) * crag;
		if (close_up > 0.0) {
			vec2 blocks = rock_blocks(UV * vec2(0.5, 0.36) + warp * vec2(2.4, 1.8) + tone * 0.12);
			float crack = 1.0 - smoothstep(0.0, 0.03 + 0.07 * texture(noise, UV * 0.11 + 0.4).r, blocks.x);
			color *= (1.0 + (blocks.y - 0.5) * 0.22 * close_up) * (1.0 - crack * 0.42 * close_up);
		}
		// Moss lies on ledges and creeps down in damp streaks.
		float damp = texture(noise, vec2(UV.x * 0.05, UV.y * 0.018) + 0.6).r - 0.5;
		float moss = world_normal.y * 0.75 + damp * 1.5 + tone * 0.6 + moss_amount;
		moss = smoothstep(0.85, 1.1, moss) * step(0.001, moss_amount);
		color = mix(color, moss_color * (1.0 + tone * 0.9), moss * 0.85 * crag);
	}
	vec3 shine = vec3(0.0);
	float upward = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float patches = mix(texture(noise, world_position.xz * 0.045).r, texture(noise, world_position.xz * 0.0022).r, far_mix);
	if (wetness > 0.0) {
		// Wet things are darker and richer, and catch the sky at a glancing angle.
		float soak = wetness * (strokes_follow_uv ? 0.5 : 1.0);
		color = mix(color, color * color * 0.55 + color * 0.38, soak);
		float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		float close = 1.0 - smoothstep(50.0, 130.0, distance_to_eye);
		shine = water_sheen * soak * grazing * close * (0.35 + tone * 0.7);
		if (!strokes_follow_uv) {
			float puddle = smoothstep(0.93, 0.98, upward) * smoothstep(0.6, 0.64, patches + tone * 0.06) * soak * close;
			color *= 1.0 - puddle * 0.65;
			shine += water_sheen * puddle * (0.12 + 1.1 * grazing);
			shine += water_sheen * rain_rings(world_position.xz, TIME) * smoothstep(0.85, 0.95, upward) * (0.15 + puddle * 0.8) * (1.0 - smoothstep(9.0, 22.0, distance_to_eye));
		}
	}
	if (snow_cover > 0.0) {
		float settled = (snow_catch > 0.0 ? world_normal.y : upward) + (patches - 0.5) * 0.5 + tone * 0.25;
		settled = smoothstep(0.0, 0.22, settled + snow_catch - mix(1.25, 0.6, snow_cover));
		if (!strokes_follow_uv) {
			// Windblown snow clings to steep rock in ragged ledges.
			float ledges = texture(noise, vec2((world_position.x + world_position.z) * 0.012, world_position.y * 0.055)).r;
			settled = max(settled, smoothstep(0.52, 0.66, ledges + tone * 0.22) * smoothstep(-0.05, 0.25, upward) * snow_cover * 0.85);
		}
		settled *= strokes_follow_uv ? 0.45 : 1.0;
		color = mix(color, SNOW_COLOR * (1.0 + tone * 0.2), settled);
		shine *= 1.0 - settled;
	}
	ALBEDO = max(color, vec3(0.0));
	EMISSION = glow_color * glow_energy * mix(glow_up_close, 1.0, smoothstep(3.0, 35.0, distance_to_eye)) + max(shine, vec3(0.0));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	band_jitter = tone * 0.5 * brush_strength;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
