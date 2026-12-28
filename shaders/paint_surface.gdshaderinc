// The painted surface itself, shared by paint.gdshader and paint_mirrored.gdshader.

#define HAS_SURFACE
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
// Real materials, made by tools/material_kit. -1 is plain paint. Otherwise a layer of the two pictures below:
// 0 rock, 1 worn stone, 2 earth, 3 turf, 4 pebbles, 5 bark (PaintKit.Surface).
uniform int surface_kind = -1;
uniform float surface_scale = 1.0; // Above 1 makes the pattern bigger.
uniform float surface_depth = 1.0; // How strongly bumps show.
uniform bool blends_ground = false; // Ground: UV.x is bare earth, UV.y pebbles, UV2.x rock, over surface_kind.
uniform vec3 earth_color : source_color = vec3(0.4, 0.32, 0.25);
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap_anisotropic; // Height, roughness, tint, openness.
uniform sampler2DArray bumps : repeat_enable, filter_linear_mipmap_anisotropic;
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

// Metres before each material repeats, in the order of surface_kind.
const float SURFACE_WIDTH[6] = {4.5, 2.4, 2.2, 1.7, 1.5, 1.3};

struct Skin {
	vec4 look; // Height, roughness, tint, openness.
	vec3 tilt; // How far bumps lean, in world directions.
};

// Wraps a material around anything from three sides, skipping the sides that do not show.
Skin skin_at(int kind, vec3 at, vec3 along, vec3 down, vec3 sides) {
	float size = 1.0 / (SURFACE_WIDTH[kind] * surface_scale);
	at *= size;
	along *= size;
	down *= size;
	Skin skin = Skin(vec4(0.0), vec3(0.0));
	float layer = float(kind);
	if (sides.x > 0.0) {
		skin.look += textureGrad(surfaces, vec3(at.zy, layer), along.zy, down.zy) * sides.x;
		vec2 lean = textureGrad(bumps, vec3(at.zy, layer), along.zy, down.zy).rg * 2.0 - 1.0;
		skin.tilt += vec3(0.0, lean.y, lean.x) * sides.x;
	}
	if (sides.y > 0.0) {
		skin.look += textureGrad(surfaces, vec3(at.xz, layer), along.xz, down.xz) * sides.y;
		vec2 lean = textureGrad(bumps, vec3(at.xz, layer), along.xz, down.xz).rg * 2.0 - 1.0;
		skin.tilt += vec3(lean.x, 0.0, lean.y) * sides.y;
	}
	if (sides.z > 0.0) {
		skin.look += textureGrad(surfaces, vec3(at.xy, layer), along.xy, down.xy) * sides.z;
		vec2 lean = textureGrad(bumps, vec3(at.xy, layer), along.xy, down.xy).rg * 2.0 - 1.0;
		skin.tilt += vec3(lean.x, lean.y, 0.0) * sides.z;
	}
	return skin;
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
	bool real = surface_kind >= 0 && distance_to_eye < 220.0;
	// Real materials bring their own variety, so only a hint of brushwork stays on them.
	float strokes_here = brush_strength * (strokes_follow_uv ? 1.0 : (surface_kind >= 0 ? 0.16 : 0.4));
	color *= 1.0 + tone * 0.85 * strokes_here;
	// Light strokes lean warm and dark strokes lean cool, as a painter would mix them.
	color *= mix(vec3(1.0), vec3(1.0 + tone * 0.35, 1.0, 1.0 - tone * 0.45), strokes_here);
	Skin skin = Skin(vec4(0.5, 1.0, 0.5, 1.0), vec3(0.0));
	if (real) {
		vec3 along = dFdx(world_position);
		vec3 down = dFdy(world_position);
		vec3 sides = max(weights - 0.06, vec3(0.0));
		sides /= sides.x + sides.y + sides.z;
		if (crag > 0.0) {
			// Cliffs are too big for one pattern: great split faces first, then the same rock's grain up close.
			// The great pattern is turned and shifted by noise, so it never visibly repeats.
			vec3 wander = (texture(noise, world_position.zy * 0.006).rgb - 0.5) * 5.0;
			skin = skin_at(surface_kind, (world_position + wander.r).zyx * vec3(0.23, 0.17, 0.23), along.zyx * vec3(0.23, 0.17, 0.23), down.zyx * vec3(0.23, 0.17, 0.23), sides.zyx);
			skin.tilt = skin.tilt.zyx * 1.15;
			if (distance_to_eye < 60.0) {
				Skin grain = skin_at(surface_kind, world_position, along, down, sides);
				float near_by = 1.0 - smoothstep(25.0, 60.0, distance_to_eye);
				skin.tilt += grain.tilt * 0.45 * near_by;
				skin.look = mix(skin.look, vec4(skin.look.r, grain.look.g, mix(skin.look.b, grain.look.b, 0.5), skin.look.a * mix(1.0, grain.look.a, 0.5)), near_by);
			}
		} else {
			skin = skin_at(surface_kind, world_position, along, down, sides);
		}
		if (blends_ground) {
			if (surface_kind == 3) {
				// Shade between the blades. Far off, where blades blur together, it brightens to their color.
				color *= mix(0.8, 1.12, smoothstep(20.0, 75.0, distance_to_eye));
				skin.tilt *= 0.55;
			}
			// Taller bits of each material poke through where two meet, instead of fading like mist.
			vec3 cover = vec3(UV, UV2.x);
			ivec3 kinds = ivec3(2, 4, 0);
			for (int index = 0; index < 3; index++) {
				if (cover[index] > 0.01 && kinds[index] != surface_kind) {
					Skin over = skin_at(kinds[index], world_position, along, down, sides);
					// Earth melts into the grass. Pebbles and rock have a crisper edge.
					float melt = index == 0 ? 0.45 : 0.12;
					float share = smoothstep(-melt, melt, cover[index] * 1.5 - 0.75 + (over.look.r - skin.look.r) * 0.5);
					skin.look = mix(skin.look, over.look, share);
					skin.tilt = mix(skin.tilt, over.tilt, share);
					if (index == 0) {
						color = mix(color, earth_color * (0.85 + 0.3 * COLOR.g), share * 0.85);
					}
				}
			}
		}
		float fade = 1.0 - smoothstep(120.0, 220.0, distance_to_eye);
		skin.look = mix(vec4(0.5, 1.0, 0.5, 1.0), skin.look, fade);
		skin.tilt *= fade * surface_depth;
		float shade_of = skin.look.b - 0.5;
		color *= 1.0 + shade_of * vec3(1.25, 1.15, 1.0);
		color *= mix(0.68, 1.08, skin.look.a);
	}
	if (crag > 0.0) {
		float warp = texture(noise, UV * 0.05).r - 0.5;
		// Thin layers of warmer and cooler stone.
		float layers = texture(noise, vec2(UV.x * 0.004, UV.y * 0.07 + UV.x * 0.012 + warp * 0.5)).r - 0.5;
		color *= 1.0 + layers * vec3(0.75, 0.55, 0.4) * crag;
		// Moss lies on ledges and creeps down in damp streaks.
		float damp = texture(noise, vec2(UV.x * 0.05, UV.y * 0.018) + 0.6).r - 0.5;
		float moss = world_normal.y * 0.75 + damp * 1.5 + tone * 0.6 + (0.5 - skin.look.r) * 0.35 + moss_amount;
		moss = smoothstep(0.85, 1.1, moss) * step(0.001, moss_amount);
		color = mix(color, moss_color * (0.75 + skin.look.b * 0.5 + tone * 0.4), moss * 0.85 * crag);
		skin.look.g = mix(skin.look.g, 1.0, moss * crag);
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
	band_jitter = tone * 0.5 * strokes_here;
	realness = real ? 1.0 : 0.0;
	roughness_here = clamp(skin.look.g - wetness * 0.35, 0.12, 1.0);
	vec3 outward = world_normal * (FRONT_FACING ? 1.0 : -1.0);
	vec3 bumped = normalize(outward + skin.tilt - outward * dot(skin.tilt, outward));
	bumpy_normal = real ? normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz) : NORMAL;
	if (real) {
		// In the shade, bumps facing the sky are lighter and hollows are darker.
		AO = clamp(skin.look.a * (0.88 + (bumped.y - outward.y) * 0.55), 0.2, 1.0);
		AO_LIGHT_AFFECT = 0.0;
	}
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
