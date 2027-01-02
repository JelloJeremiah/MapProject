// The painted surface itself, shared by paint.gdshader and paint_mirrored.gdshader.

#define HAS_SURFACE
#define OWN_SHADE
#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/shore.gdshaderinc"
#ifdef SAND
#include "res://shaders/sand.gdshaderinc"
#endif
#ifdef CALM_MEADOW
#include "res://shaders/graphic_meadow.gdshaderinc"
#include "res://shaders/painted_fields.gdshaderinc"
#endif

global uniform float brush_strength;
global uniform vec3 water_sheen;
global uniform float quiet_land; // 1 where rock, soil and trunks get no outlines (`quiet_land` in Surroundings).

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
uniform float sheltered = 0.0; // 1 indoors: stays dry and free of snow. 2 close under a roof: no sun either, which would leak through.
uniform float snow_catch = 0.0; // Extra snow on things such as pine branches.
uniform float crag = 0.0; // Cracked, layered, mossy rock. UV must be metres along and up the face.
uniform float calm_rock = 0.0; // Natural rock only: large, quiet faces, little grain and shallow cracks.
uniform vec3 moss_color : source_color = vec3(0.4, 0.5, 0.25);
uniform float moss_amount = 0.5;
// Real materials, made by tools/material_kit. -1 is plain paint. Otherwise a layer of the two pictures below:
// 0 rock, 1 worn stone, 2 earth, 3 turf, 4 pebbles, 5 bark, 6 wood, 7 planks, 8 metal, 9 cloth, 10 bone,
// 11 plaster, 12 clay, 13 cut blocks, 14 fieldstone, 15 brick, 16 flagstones (PaintKit.Surface). From 13 on, low places are mortar.
uniform int surface_kind = -1;
uniform float surface_scale = 1.0; // Above 1 makes the pattern bigger.
uniform float surface_depth = 1.0; // How strongly bumps show.
uniform float relief_scale = 1.0; // How deep hollows look. Above 1, they also gather shade: for walls.
// -1 lays the material over the world. 0, 1 or 2 makes it turn with the thing, grain along its own x, y or z.
uniform int grain_axis = -1;
uniform float rust = 0.0; // Metal only: how much of it has rusted.
uniform float rust_runs = 0.0; // 1 has rust run down in soft streaks, as on sheets out in the rain, instead of in patches.
uniform vec3 mortar_color : source_color = vec3(0.60, 0.56, 0.49);
uniform sampler2D fit_map : hint_default_white, filter_linear, repeat_disable; // Where plaster meets other things (see wall_fit.gd).
uniform float plaster_wear = 0.5; // Chips, cracks and dirt on plaster.
uniform float crumble = 0.0; // Plaster only: how much has fallen off, baring the wall behind it.
uniform int under_kind = 15; // What that wall is built of.
uniform vec3 under_color : source_color = vec3(0.50, 0.29, 0.22);
uniform vec3 rust_color : source_color = vec3(0.42, 0.2, 0.1);
uniform int bare_kind = 2; // What lies where nothing grows: soil, or the paving of streets.
uniform int bank_kind = 2; // What river banks and beds are made of.
#ifdef FABRIC
uniform int fabric_kind = 0; // The weave: PaintKit.Fabric.
uniform float weave_scale = 2.0; // Above 1 makes threads thicker. Maps are seen from farther away than people.
#endif
uniform bool opens = true; // Whether it may be cut away in the tactics view (see cutaway.gdshaderinc).
uniform bool blends_ground = false; // Ground: UV.x is bare earth, UV.y river bank, UV2.x rock, over surface_kind.
global uniform float wind_strength;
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
varying flat mat3 own_axes; // Only used with grain_axis: the thing's directions, its grain second.
varying flat vec3 own_middle;
varying vec2 timber_place; // Sawn timber only (see timber.gdshaderinc).
varying flat vec2 timber_size;
#ifdef TIRE_TRACK
varying vec3 pressed; // Metres along the track, place across it, and half its width.
#endif

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#ifdef TIRE_TRACK
	pressed = CUSTOM0.xyz;
#endif
	timber_place = CUSTOM0.xy;
	timber_size = surface_kind == 6 || surface_kind == 7 ? CUSTOM0.zw : vec2(0.0);
	own_axes = mat3(1.0);
	own_middle = vec3(0.0);
	if (grain_axis >= 0) {
		mat3 turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
		own_axes = grain_axis == 0 ? mat3(turn[1], turn[0], turn[2]) : (grain_axis == 1 ? turn : mat3(turn[0], turn[2], turn[1]));
		own_middle = MODEL_MATRIX[3].xyz;
	}
}

float strokes(vec3 position, vec3 weights) {
	return texture(brush, position.zy).r * weights.x
			+ texture(brush, position.xz).r * weights.y
			+ texture(brush, position.xy).r * weights.z;
}

// Metres before each material repeats, in the order of surface_kind.
const float SURFACE_WIDTH[17] = {4.5, 2.4, 1.6, 1.7, 1.5, 1.3, 0.8, 1.5, 1.1, 1.3, 1.0, 3.0, 2.4, 2.4, 2.0, 2.0, 3.0};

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

// How deep each material's hollows are, in metres. Turf has none, because grass hides it.
const float SURFACE_RELIEF[17] = {0.09, 0.03, 0.01, 0.0, 0.06, 0.035, 0.005, 0.014, 0.0, 0.0, 0.0, 0.006, 0.012, 0.016, 0.035, 0.012, 0.012};
float height_in(float layer, vec2 at, vec2 run, vec2 fall) {
	return textureGrad(surfaces, vec3(at, layer), run, fall).r;
}

#include "res://shaders/depth.gdshaderinc"
#include "res://shaders/timber.gdshaderinc"

vec2 seen_from(int side, vec3 at) {
	return side == 1 ? at.xz : (side == 0 ? at.zy : at.xy);
}

#include "res://shaders/plaster.gdshaderinc"
#ifdef CLIFF
#include "res://shaders/cliff.gdshaderinc"
#elif defined(CALM_MEADOW)
#include "res://shaders/cliff.gdshaderinc" // Bare rock in the ground breaks like the cliffs beside it.
#endif
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif
const float FIT_NEAR = 0.5; // The same as in wall_fit.gd.
const float FIT_HIGH = 2.5;

// Looks into the hollows: follows the eye's line into the surface until it meets the bumps.
// Everything is then painted as if seen at that deeper place. `sun` is how much sunlight gets down there.
vec3 deeper_place(int kind, float relief, vec3 eye, vec3 toward_sun, vec3 place, vec3 outward, vec3 sides, vec3 along, vec3 down, inout float sun, out float depth) {
	float size = 1.0 / (SURFACE_WIDTH[kind] * surface_scale);
	int side = sides.y >= max(sides.x, sides.z) ? 1 : (sides.x > sides.z ? 0 : 2);
	vec3 ray = normalize(place - eye);
	vec3 slide = ray * relief / max(-dot(ray, outward), 0.3);
	vec2 run = seen_from(side, along) * size;
	vec2 fall = seen_from(side, down) * size;
	depth = sink_into(float(kind), seen_from(side, place) * size, seen_from(side, slide) * size, run, fall);
	vec3 found = place + slide * depth;
	if (!blends_ground && parallax_steps >= 12 && depth > 0.05 && dot(toward_sun, outward) > 0.0) {
		sun = sun_into(float(kind), seen_from(side, found) * size, depth, seen_from(side, way_across(toward_sun, outward, relief)) * size, run, fall);
	}
	return found;
}

void fragment() {
#ifdef CUTAWAY
	if (opens && !IN_SHADOW_PASS && is_cut_away(world_position, CAMERA_POSITION_WORLD, FRAGCOORD.xy, blends_ground)) {
		discard;
	}
#endif

	float wet_here = wetness * (1.0 - min(sheltered, 1.0));
	float snow_here = snow_cover * (1.0 - min(sheltered, 1.0));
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
#ifdef CLIFF
	bool real = distance_to_eye < 1200.0; // Its breaks are large enough to be seen from far away.
	Crag broken = Crag(vec4(0.5, 0.5, 0.5, 1.0), vec3(0.0));
	float ledge = 0.0;
#else
	bool real = surface_kind >= 0 && distance_to_eye < 220.0;
#endif
#ifdef CALM_MEADOW
	// 1 where only meadow shows. Earth, banks and rock keep their real materials, with a ragged edge between.
	float other = max(UV.x, max(UV.y, UV2.x)) + (texture(noise, world_position.xz * 0.4).r - 0.5) * 0.5;
	float calm = (1.0 - smoothstep(0.3, 0.42, other)) * (1.0 - smoothstep(900.0, 1700.0, distance_to_eye));
	// Under the grass it keeps the moss and soil of the turf, dark as the bottom of real grass. Never plain color.
	float roots = mix(ROOT_SHADE, 1.0, smoothstep(14.0, 48.0, distance_to_eye));
	roots = mix(roots, 1.75, UV2.y); // Turf that hangs over a cliff has no blades above it to shade it.
#endif
	// Real materials bring their own variety, so only a hint of brushwork stays on them.
	float strokes_here = brush_strength * (strokes_follow_uv ? 1.0 : (surface_kind >= 0 ? 0.16 : 0.4));
	color *= 1.0 + tone * 0.85 * strokes_here;
	// Light strokes lean warm and dark strokes lean cool, as a painter would mix them.
	color *= mix(vec3(1.0), vec3(1.0 + tone * 0.35, 1.0, 1.0 - tone * 0.45), strokes_here);
	Skin skin = Skin(vec4(0.5, 1.0, 0.5, 1.0), vec3(0.0));
	float sun_here = 1.0;
	float hole_sun = 1.0;
	int kind = surface_kind;
#ifdef FABRIC
	cloth = vec4(0.0);
	warp_way = vec3(0.0, 1.0, 0.0);
	weft_way = vec3(1.0, 0.0, 0.0);
#endif
	float sunk = 0.0; // How deep the eye sees here, from 0 to 1.
	if (real) {
		vec3 along = dFdx(world_position);
		vec3 down = dFdy(world_position);
		vec3 place = world_position;
		vec3 eye = CAMERA_POSITION_WORLD;
		vec3 facing_out = world_normal;
		vec3 toward_sun = sun_way;
		vec3 shares = weights;
		if (grain_axis >= 0) {
			// Measured from the thing itself. Adding where it stands gives every board its own piece of the pattern.
			place = (world_position - own_middle) * own_axes + own_middle;
			eye = (eye - own_middle) * own_axes + own_middle;
			toward_sun = toward_sun * own_axes;
			along = along * own_axes;
			down = down * own_axes;
			facing_out = world_normal * own_axes;
			shares = pow(abs(facing_out), vec3(4.0));
			shares /= shares.x + shares.y + shares.z;
		}
		bool sawn = timber_size.y > 0.0 && surface_kind == 6;
		vec3 sides = max(shares - 0.06, vec3(0.0));
		sides /= sides.x + sides.y + sides.z;
		vec4 fit = vec4(1.0);
		float strain = 0.0;
		if (surface_kind == 11) {
			fit = texture(fit_map, UV);
			fit.rg *= FIT_NEAR;
			fit.b *= FIT_HIGH;
			strain = 0.19 * exp(-fit.r / 0.06) + 0.12 * exp(-fit.g / 0.09) + 0.10 * exp(-fit.b / 0.22);
		}
		if (crumble > 0.0 && sides.y < 0.5) {
			// Where plaster is gone the eye goes on, past the broken edge, to the wall behind it.
			int side = sides.x > sides.z ? 0 : 2;
			float gone = plaster_gone(seen_from(side, place)) + strain * 0.6;
			strain += 0.5 * smoothstep(-0.05, -0.015, gone); // The skin goes first, so a ring of undercoat shows around each hole.
			float pull = strain > 0.0 ? 0.6 * (0.19 * exp(-fit.r / 0.06) + 0.12 * exp(-fit.g / 0.09) + 0.10 * exp(-fit.b / 0.22)) : 0.0;
			if (gone > 0.0) {
				float thick = PLASTER_THICK * depth_share(distance_to_eye);
				vec3 slide = way_across(normalize(place - eye), facing_out, thick);
				bool at_edge = false;
				for (int index = 1; index <= 5 && parallax_steps > 0; index++) {
					vec3 farther = place + slide * float(index) / 5.0;
					if (plaster_gone(seen_from(side, farther)) + pull <= 0.0) {
						at_edge = true;
						place = farther;
						break;
					}
				}
				if (at_edge) {
					color *= vec3(0.74, 0.70, 0.66); // The raw, broken side of the plaster.
				} else {
					place += slide * (parallax_steps > 0 ? 1.0 : 0.0);
					kind = under_kind;
					color = under_color * (1.0 + tone * 0.12);
					gone = plaster_gone(seen_from(side, place)) + pull;
					color *= mix(0.62, 1.0, smoothstep(0.0, 0.035, gone)); // Dim right under the edge.
					if (parallax_steps >= 12 && dot(toward_sun, facing_out) > 0.0) {
						vec3 out_to_sun = way_across(toward_sun, facing_out, thick);
						for (int index = 1; index <= 4; index++) {
							if (plaster_gone(seen_from(side, place + out_to_sun * float(index) / 4.0)) + pull <= 0.0) {
								hole_sun = 0.15;
							}
						}
					}
				}
			}
		}
		if (parallax_steps > 0 && crag <= 0.0 && !sawn && distance_to_eye < PARALLAX_REACH) {
			int deep_kind = kind;
			float sure = 1.0;
			if (blends_ground) {
				// Whichever material covers most, going flat where two meet so no seam shows.
				float most = max(UV.x, max(UV.y, UV2.x));
				if (most > 0.5) {
					deep_kind = UV2.x == most ? 0 : (UV.y == most ? bank_kind : bare_kind);
				}
				sure = smoothstep(0.0, 0.3, abs(most - 0.5));
			}
			float relief = SURFACE_RELIEF[deep_kind] * sure * surface_depth * relief_scale * depth_share(distance_to_eye);
			if (relief > 0.002) {
				place = deeper_place(deep_kind, relief, eye, toward_sun, place, facing_out, sides, along, down, sun_here, sunk);
				sun_here = mix(1.0, sun_here, depth_share(distance_to_eye));
			}
		}
		if (sawn) {
			// Each side of a beam has its own piece of the wood, with the grain along it however it leans.
			float size = 1.0 / (SURFACE_WIDTH[6] * surface_scale);
			vec2 at = timber_place.yx * size + fract(timber_size.y) * vec2(7.3, 3.1);
			vec2 run = dFdx(timber_place.yx) * size;
			vec2 fall = dFdy(timber_place.yx) * size;
			vec3 across_way;
			vec3 grain_way;
			picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, run, fall, across_way, grain_way);
			vec3 lean = vec3(0.0);
			if (timber_size.x < 0.0) {
				skin.look = textureLod(surfaces, vec3(at, 6.0), 7.0); // A cut end has rings instead of grain.
			} else {
				float relief = SURFACE_RELIEF[6] * surface_depth * relief_scale * depth_share(distance_to_eye);
				if (parallax_steps > 0 && relief > 0.0005) {
					sun_here = sink_flat(6.0, at, across_way, grain_way, relief, VIEW, NORMAL, (VIEW_MATRIX * vec4(sun_way, 0.0)).xyz, run, fall, sunk);
					sun_here = mix(1.0, sun_here, depth_share(distance_to_eye));
				}
				skin.look = textureGrad(surfaces, vec3(at, 6.0), run, fall);
				vec2 bump = textureGrad(bumps, vec3(at, 6.0), run, fall).rg * 2.0 - 1.0;
				lean = (across_way * bump.x + grain_way * bump.y) / size;
			}
			Timber timber = timber_at(noise, timber_place, timber_size, grain_way / size, across_way / size, 1.0);
			color = torn(color * timber.tint, timber.raw);
			skin.look.a *= timber.open;
			skin.tilt = (INV_VIEW_MATRIX * vec4(lean + timber.lean, 0.0)).xyz;
		} else if (crag > 0.0) {
			// Cliffs are too big for one pattern: great split faces first, then the same rock's grain up close.
			// The great pattern is turned and shifted by noise, so it never visibly repeats.
			vec3 wander = (texture(noise, world_position.zy * 0.006).rgb - 0.5) * 5.0;
			vec3 great = vec3(0.23, 0.17, 0.23) * mix(1.0, 0.62, calm_rock);
#ifdef CLIFF
			float split = 1.0 - smoothstep(90.0, 150.0, distance_to_eye); // Farther off, the broken shape says it all.
			if (split > 0.0) {
				Skin faces = skin_at(surface_kind, (world_position + wander.r).zyx * great, along.zyx * great, down.zyx * great, sides.zyx);
				skin.look = mix(vec4(0.5, 0.85, 0.5, 0.9), faces.look, split);
				skin.tilt = faces.tilt.zyx * 1.15 * split;
			} else {
				skin.look = vec4(0.5, 0.85, 0.5, 0.9);
			}
#else
			skin = skin_at(surface_kind, (world_position + wander.r).zyx * great, along.zyx * great, down.zyx * great, sides.zyx);
			skin.tilt = skin.tilt.zyx * 1.15;
#endif
			if (distance_to_eye < 60.0) {
				Skin grain = skin_at(surface_kind, world_position, along, down, sides);
				float near_by = (1.0 - smoothstep(25.0, 60.0, distance_to_eye)) * (1.0 - 0.6 * calm_rock);
				skin.tilt += grain.tilt * 0.45 * near_by;
				skin.look = mix(skin.look, vec4(skin.look.r, grain.look.g, mix(skin.look.b, grain.look.b, 0.5), skin.look.a * mix(1.0, grain.look.a, 0.5)), near_by);
			}
		} else {
			skin = skin_at(kind, place, along, down, sides);
			if (surface_kind == 11 && sides.y < 0.5) {
				vec2 at = seen_from(sides.x > sides.z ? 0 : 2, place);
				float seen = length(along) + length(down); // Metres covered by one pixel.
				float cloud = texture(noise, at * 0.13 + 0.6).r;
				float grit = texture(noise, at * 2.3 + 0.2).r;
				float height = 0.0;
				if (kind == 11) {
					float wash = strokes(vec3(at * 0.62, 0.0).xyz, vec3(0.0, 0.0, 1.0)) - 0.5;
					float bare = limewash(color, at, strain, wash, cloud, grit);
					height -= bare * 0.0025;
					skin.tilt *= mix(1.0, 1.7, bare);
					skin.look.g = mix(skin.look.g, 1.0, bare);
					// Dirt: smoke and dust in the corners, splashes at the foot, rain running off the sills.
					float corner = exp(-fit.r / 0.05) * 0.65 + exp(-fit.r / 0.20) * 0.50 + exp(-fit.g / 0.15) * 0.14;
					float splash = 1.0 - smoothstep(0.0, 0.55, fit.b + (cloud - 0.5) * 0.7 + (grit - 0.5) * 0.25);
					float runs = smoothstep(0.42, 0.72, texture(noise, vec2(at.x * 1.9, at.y * 0.07)).r * 0.8 + grit * 0.2);
					float dirt = corner * (0.55 + grit * 0.9) + splash * 0.42 + (1.0 - fit.a) * (0.18 + runs * 0.75);
					color *= mix(vec3(1.0), vec3(0.50, 0.42, 0.33), clamp(dirt * (0.35 + 0.65 * plaster_wear), 0.0, 0.85));
				}
				// Plaster shrinks away from timber: a dark, uneven gap, and an edge that rounds down into it.
				float gap = 0.007 + 0.03 * smoothstep(0.35, 0.95, grit) * plaster_wear;
				float open = (1.0 - smoothstep(gap - seen * 0.5, gap + seen * 0.5 + 0.002, fit.r)) * min(0.012 / max(seen, 0.012), 1.0);
				color *= mix(vec3(1.0), vec3(0.24, 0.19, 0.16), open);
				height -= 0.012 * exp(-max(fit.r - gap, 0.0) / 0.022) + 0.006 * exp(-fit.g / 0.02);
				skin.tilt += lean_of(height, along, down, facing_out) * (1.0 - smoothstep(6.0, 18.0, distance_to_eye));
			}
#ifdef FABRIC
			Weave weave = weave_around(fabric_kind, weave_scale, place, along, down, sides);
			skin.tilt = skin.tilt * 0.6 + weave.lean * 1.1;
			color *= max(1.0 + (weave.shade - 0.5) * 1.8, 0.0);
			skin.look.b = mix(0.5, skin.look.b, FABRIC_STREAKS[fabric_kind]);
			mat3 seen_way = mat3(VIEW_MATRIX) * own_axes;
			warp_way = normalize(seen_way * weave.warp);
			weft_way = normalize(seen_way * weave.weft);
			cloth = cloth_of(fabric_kind, weave.upright);
#endif
			if (grain_axis >= 0) {
				skin.tilt = own_axes * skin.tilt;
			}
		}
		if (surface_kind == 7 && timber_size.y > 0.0) {
			// Something planked, such as a crate, has worn corners too.
			vec3 right;
			vec3 up_way;
			picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, dFdx(timber_place), dFdy(timber_place), right, up_way);
			Timber timber = timber_at(noise, timber_place, timber_size, right, up_way, 0.0);
			color = torn(color * timber.tint, timber.raw);
			skin.tilt += (INV_VIEW_MATRIX * vec4(timber.lean, 0.0)).xyz;
		}
		if (blends_ground) {
			if (surface_kind == 3) {
				// Shade between the blades. Far off, where blades blur together, it brightens to their color.
				color *= mix(0.8, 1.12, smoothstep(20.0, 75.0, distance_to_eye));
				// Where the real grass thins out, the ground takes over its look: tufted light and dark,
				// and the same gusts that bend the blades keep rolling into the distance (see grass.gdshader).
#ifdef CALM_MEADOW
				float old_tufts = 1.0 - painted_fields; // Painted fields draw real tufts there.
#else
				const float old_tufts = 1.0;
#endif
				float meadow = smoothstep(22.0, 60.0, distance_to_eye) * (1.0 - max(UV.x, max(UV.y, UV2.x)));
				if (meadow > 0.0) {
					vec2 ground = world_position.xz;
					float tufts = texture(noise, ground * vec2(0.31, 0.19)).r + texture(noise, ground * vec2(0.055, 0.041) + 0.3).r - 1.0;
					float gust = texture(noise, ground * 0.012 - vec2(TIME * 0.035, TIME * -0.05)).r;
					color *= 1.0 + tufts * vec3(0.55, 0.5, 0.35) * meadow * old_tufts;
#ifndef CALM_MEADOW
					color += color * vec3(0.4, 0.32, 0.08) * smoothstep(0.5, 0.85, gust) * meadow * min(wind_strength, 1.5);
#endif
				}
				skin.tilt *= 0.55;
			}
			// Taller bits of each material poke through where two meet, instead of fading like mist.
			vec3 cover = vec3(UV, UV2.x);
			ivec3 kinds = ivec3(bare_kind, bank_kind, 0);
			for (int index = 0; index < 3; index++) {
				if (cover[index] > 0.01 && kinds[index] != surface_kind) {
					Skin over = skin_at(kinds[index], place, along, down, sides);
					// Soil melts into the grass. Pebbles and rock have a crisper edge.
					float melt = kinds[index] == 2 ? 0.45 : 0.12;
					float share = smoothstep(-melt, melt, cover[index] * 1.5 - 0.75 + (over.look.r - skin.look.r) * 0.5);
					skin.look = mix(skin.look, over.look, share);
					skin.tilt = mix(skin.tilt, over.tilt, share);
					if (index == 0) {
						color = mix(color, earth_color * (0.85 + 0.3 * COLOR.g), share * 0.85);
					}
				}
			}
#ifdef CALM_MEADOW
			if (crag_loose && UV2.x > 0.03) {
				Crag over = crag_at(world_position, world_normal, UV, vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0), distance_to_eye);
				float share = smoothstep(0.12, 0.45, UV2.x + (over.form.r - 0.5) * 0.4);
				skin.tilt += over.tilt * 0.8 * share;
				vec3 tones = (1.0 + (over.form.g - 0.5) * 2.0 * vec3(0.30, 0.24, 0.18)) * mix(vec3(0.55, 0.55, 0.64), vec3(1.34, 1.30, 1.24), smoothstep(0.10, 0.74, over.form.b));
				color *= mix(vec3(1.0), tones * mix(0.45, 1.0, over.form.a), share);
				// Grass and moss hold on wherever the broken rock is level enough.
				float hold = smoothstep(0.66, 0.80, normalize(world_normal + skin.tilt).y) * share;
				color = mix(color, moss_color * (0.85 + tone * 0.4), hold * 0.75);
			}
#endif
		}
#ifdef SAND
		float loose = 1.0 - COLOR.a;
		float flat_here = smoothstep(0.8, 0.95, world_normal.y);
		if (loose > 0.02) {
			float seen = length(along.xz) + length(down.xz); // Metres covered by one pixel.
			// Small ripples up close, long ones farther out.
			float small = loose * flat_here * (1.0 - smoothstep(0.015, 0.05, seen));
			float large = loose * (1.0 - smoothstep(0.2, 0.7, seen));
			if (small > 0.01) {
				vec3 wave = ripples(noise, world_position.xz, 0.17);
				skin.tilt.xz -= wave.xy * 0.13 * small;
				color *= 1.0 + wave.z * vec3(0.22, 0.25, 0.27) * small;
				skin.look.a *= 1.0 + min(wave.z, 0.0) * 0.45 * small;
			}
			if (large > 0.01) {
				vec3 wave = ripples(noise, world_position.xz + 31.0, 2.3);
				skin.tilt.xz -= wave.xy * 0.07 * large;
				color *= 1.0 + wave.z * vec3(0.09, 0.11, 0.13) * large;
			}
		}
		float clay = UV2.y * (1.0 - smoothstep(45.0, 90.0, distance_to_eye));
		if (clay > 0.02) {
			vec2 wander = (texture(noise, world_position.xz * 0.11).rg - 0.5) * 0.7;
			vec4 plate = clay_plates(world_position.xz * 1.25 + wander);
			float blur = (length(along.xz) + length(down.xz)) * 1.25;
			float open = 0.022 + 0.03 * plate.w;
			float crack = (1.0 - smoothstep(open * 0.5, open + blur, plate.z)) * clay * (1.0 - smoothstep(0.1, 0.5, blur));
			// Plates curl up at their edges and differ a little in color.
			float curl = smoothstep(0.26, 0.06, plate.z) * (1.0 - crack) * clay;
			skin.tilt.xz -= plate.xy * (curl * 0.4 - crack * 0.9);
			color *= 1.0 + ((plate.w - 0.5) * 0.24 + curl * 0.1) * clay;
			color *= mix(vec3(1.0), vec3(0.38, 0.31, 0.29), crack);
			skin.look.a *= 1.0 - crack * 0.6;
		}
#endif
#ifdef TIRE_TRACK
		// Slanted blocks of tread, meeting in the middle like arrowheads. A sliding tire smears them.
		float inner = 1.0 - smoothstep(0.75, 1.0, abs(pressed.y));
		float crisp = inner * (1.0 - smoothstep(0.1, 0.17, pressed.z)) * (1.0 - smoothstep(9.0, 24.0, distance_to_eye)) * (1.0 - UV.y);
		float block = fract(pressed.x * 11.0 + abs(pressed.y) * 0.9);
		float stamped = smoothstep(0.0, 0.14, block) * (1.0 - smoothstep(0.5, 0.64, block)) * smoothstep(0.03, 0.12, abs(pressed.y));
		color *= mix(1.0, mix(1.22, 0.72, stamped), crisp);
		float scraped = texture(noise, vec2(pressed.x * 0.15, pressed.y * 0.9)).r - 0.5;
		color *= 1.0 + scraped * 0.7 * inner * (1.0 - crisp);
		skin.look.a *= mix(1.0, 0.8, inner);
#endif
		float fade = 1.0 - smoothstep(120.0, 220.0, distance_to_eye);
		skin.look = mix(vec4(0.5, 1.0, 0.5, 1.0), skin.look, fade);
		skin.tilt *= fade * surface_depth;
#ifdef CLIFF
		skin.tilt *= 0.85;
		vec3 face_right = vec3(1.0, 0.0, 0.0);
		vec3 face_up = vec3(0.0, 1.0, 0.0);
		if (!crag_loose) {
			picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, dFdx(UV), dFdy(UV), face_right, face_up);
			face_right = (INV_VIEW_MATRIX * vec4(face_right, 0.0)).xyz;
			face_up = (INV_VIEW_MATRIX * vec4(face_up, 0.0)).xyz;
		}
		broken = crag_at(world_position, world_normal, UV, face_right, face_up, distance_to_eye);
		// On top of ledges the picture would be drawn out long, so only the grain of the rock shows there.
		broken.tilt *= crag_loose ? 0.55 : 1.0 - smoothstep(0.72, 0.92, world_normal.y);
		skin.tilt += broken.tilt;
		ledge = normalize(world_normal + skin.tilt).y;
#endif
		if (calm_rock > 0.0) {
			// Height, tint and hollows are drawn together, so cracks stay but no longer shout.
			skin.look.rba = mix(skin.look.rba, mix(vec3(0.5, 0.5, 0.94), skin.look.rba, 0.42), calm_rock);
			skin.tilt *= 1.0 - 0.45 * calm_rock;
			// Broad washes of warm and cool instead.
			float wash = texture(noise, vec2(world_position.x + world_position.z, world_position.y * 1.7) * 0.021).r - 0.5;
			color *= 1.0 + wash * vec3(0.6, 0.48, 0.3) * calm_rock;
		}
		float shade_of = skin.look.b - 0.5;
		if (kind >= 11) {
			// Broad fading, so that no wall shows its picture repeating.
			color *= 0.88 + 0.24 * smoothstep(0.3, 0.7, texture(noise, vec2(place.x + place.z, place.y * 0.8) * 0.055).r);
		}
		if (kind >= 13) {
			color *= vec3(1.0) + shade_of * vec3(0.0, 0.35, 0.45) * (kind == 15 ? 1.0 : 0.25); // Dark bricks are redder.
			color = mix(color, mortar_color, 1.0 - smoothstep(0.22, 0.40, skin.look.r));
		}
		color *= 1.0 + shade_of * vec3(1.25, 1.15, 1.0);
		color *= mix(0.68, 1.08, skin.look.a);
		float gathers = clamp(relief_scale - 1.0, 0.0, 1.0) * depth_share(distance_to_eye) * smoothstep(0.35, 0.95, sunk);
		color *= 1.0 - 0.45 * gathers;
		skin.look.a *= 1.0 - 0.3 * gathers;
	}
#ifdef CALM_MEADOW
	vec2 wind = wind_at(noise, world_position.xz, TIME);
	vec3 green = mix(meadow_tone(noise, world_position.xz, 0.0, wind), far_meadow_tone(noise, world_position.xz), smoothstep(110.0, 300.0, distance_to_eye));
	color *= mix(vec3(1.0), green * roots, calm);
	float farther = smoothstep(38.0, 75.0, distance_to_eye) * calm;
	if (farther > 0.0) {
		// Beyond the last blades the ground still looks like clumps of grass: tops in the light, gaps in the shade.
		// Two sizes, and the smaller one fades before it could shimmer.
		vec2 way = vec2(dot(world_position.xz, GUST_WAY), dot(world_position.xz, vec2(GUST_WAY.y, -GUST_WAY.x)));
		vec2 bent = way - vec2(wind.x * 0.5, 0.0); // Gusts push the clumps over a little.
		float small = texture(noise, bent * vec2(0.09, 0.16)).r - 0.5;
		float large = texture(noise, bent * vec2(0.021, 0.034) + 0.4).r - 0.5;
		float tufts = small * 1.1 * (1.0 - smoothstep(120.0, 320.0, distance_to_eye)) * (1.0 - painted_fields) + large * 0.9 * (1.0 - smoothstep(500.0, 1300.0, distance_to_eye));
		color *= 1.0 + tufts * vec3(0.85, 0.75, 0.6) * farther;
	}
	float painted = smoothstep(24.0, 58.0, distance_to_eye) * calm * painted_fields;
	if (painted > 0.0) {
		vec3 ray = (world_position - CAMERA_POSITION_WORLD) / distance_to_eye;
		color *= mix(vec3(1.0), field_tone(world_position.xz, ray, world_normal, distance_to_eye, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), wind.x), painted);
	}
#endif
	float bare_metal = 0.0;
	if (real && surface_kind == 8) {
		// Rust starts in the roughest places and spreads from there.
		float rusted = smoothstep(-0.2, 0.2, skin.look.g - mix(0.95, 0.15, rust)) * step(0.001, rust);
		if (rust_runs > 0.0) {
			float along = world_position.x + world_position.z * 0.37;
			float streak = texture(noise, vec2(along * 0.31, world_position.y * 0.018)).r * 0.6 + texture(noise, vec2(along * 1.3, world_position.y * 0.05 + 0.3)).r * 0.4;
			float run = smoothstep(0.0, 0.3, streak - mix(0.72, 0.3, rust)) * (0.55 + 0.45 * skin.look.g);
			rusted = mix(rusted, run * 0.75, rust_runs);
		}
		color = mix(color, rust_color * (0.6 + skin.look.b * 0.8), rusted * 0.9);
		skin.look.g = mix(skin.look.g * 0.75, 0.95, rusted);
		bare_metal = 1.0 - rusted;
		color *= mix(1.0, 0.72, bare_metal); // Metal reflects more than it glows with color of its own.
	}
	if (crag > 0.0) {
		float warp = texture(noise, UV * 0.05).r - 0.5;
		// Thin layers of warmer and cooler stone.
		float layers = texture(noise, vec2(UV.x * 0.004, UV.y * 0.07 + UV.x * 0.012 + warp * 0.5)).r - 0.5;
		color *= 1.0 + layers * vec3(0.75, 0.55, 0.4) * crag;
		// Moss lies on ledges and creeps down in damp streaks.
		float damp = texture(noise, vec2(UV.x * 0.05, UV.y * 0.018) + 0.6).r - 0.5;
#ifdef CLIFF
		vec4 form = broken.form;
		float fall_away = 1.0 - smoothstep(500.0, 1200.0, distance_to_eye);
		// Every broken face has its own tone, drifting between warm and cool, and hollows sink into deep, cool shade.
		float face = (form.g - 0.5) * 2.0 * fall_away;
		color *= 1.0 + face * vec3(0.30, 0.24, 0.18);
		float drift = texture(noise, vec2(UV.x + world_position.z * 0.3, world_position.y * 1.6) * 0.013).r - 0.5 + face * 0.16;
		color *= mix(vec3(0.90, 0.97, 1.09), vec3(1.10, 1.0, 0.88), smoothstep(-0.22, 0.22, drift));
		color *= mix(vec3(1.0), mix(vec3(0.55, 0.55, 0.64), vec3(1.34, 1.30, 1.24), smoothstep(0.10, 0.74, form.b)), fall_away);
		color *= mix(vec3(0.42, 0.40, 0.44), vec3(1.0), form.a);
		// Water runs down from the ledges: long dark streaks, a little greener at their edges.
		if (damp_rock > 0.0 && !crag_loose && distance_to_eye < 320.0) {
			float runs = texture(noise, vec2(UV.x * 0.085, UV.y * 0.0075)).r * 0.62 + texture(noise, vec2(UV.x * 0.34, UV.y * 0.018 + 0.37)).r * 0.38;
			float streak = smoothstep(0.53, 0.66, runs + (form.b - 0.5) * 0.06) * (1.0 - smoothstep(0.35, 0.7, ledge)) * damp_rock;
			color *= mix(vec3(1.0), vec3(0.50, 0.54, 0.56), streak);
			skin.look.g *= 1.0 - 0.3 * streak;
		}
		// Pale lichen in crusts on the outer faces.
		if (distance_to_eye < 110.0) {
			float crust = texture(noise, seen_from(abs(world_normal.x) > abs(world_normal.z) ? 0 : 2, world_position) * 0.33 + 0.2).r * 0.7 + texture(noise, world_position.xy * 1.7 + world_position.z).r * 0.3;
			crust = smoothstep(0.60, 0.68, crust + (form.b - 0.5) * 0.16) * (1.0 - smoothstep(40.0, 110.0, distance_to_eye)) * moss_amount;
			color = mix(color, dot(color, vec3(0.3, 0.5, 0.2)) * vec3(1.32, 1.26, 0.86), crust * 0.55);
		}
		skin.look.a *= mix(0.55, 1.08, form.b) * mix(0.6, 1.0, form.a);
		float moss = (ledge * 0.95 + damp * 1.7 + tone * 0.5 + (0.5 - skin.look.r) * 0.3 + (0.5 - form.b) * 0.3 + moss_amount - 1.10) * 0.6 + 0.85;
#else
		float moss = world_normal.y * 0.75 + damp * 1.5 + tone * 0.6 + (0.5 - skin.look.r) * 0.35 + moss_amount;
#endif
		moss = smoothstep(0.85, 1.1, moss) * step(0.001, moss_amount);
		color = mix(color, moss_color * (0.75 + skin.look.b * 0.5 + tone * 0.4), moss * 0.85 * crag);
		skin.look.g = mix(skin.look.g, 1.0, moss * crag);
	}
	vec3 shine = vec3(0.0);
	float upward = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float patches = mix(texture(noise, world_position.xz * 0.045).r, texture(noise, world_position.xz * 0.0022).r, far_mix);
	if (bare_metal > 0.0) {
		// Bare metal picks up a little of the sky, most at a slant.
		float slant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		shine = water_sheen * bare_metal * (1.0 - skin.look.g) * (0.05 + slant * 0.6);
	}
	// Land beside water: darkest under it and at its edge, drying as it rises. Nothing here follows
	// the moving waterline, or a line would seem to chase it.
	vec2 shore = strokes_follow_uv || distance_to_eye > 90.0 ? vec2(0.0) : shore_at(noise, world_position);
	if (shore.x > 0.0) {
		color = mix(color, color * color * 0.3 + color * 0.2, shore.x * (1.0 - wet_here * 0.6));
		skin.look.g = mix(skin.look.g, skin.look.g * 0.72, shore.x);
	}
	if (real && sheltered < 1.0 && distance_to_eye < 130.0) {
		float gleam = wear_on(noise, world_position, world_normal * (FRONT_FACING ? 1.0 : -1.0), smoothstep(0.0, 0.4, moss_amount), color, skin.look.g);
		shine += water_sheen * gleam * (0.01 + 0.2 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0)) * (1.0 - smoothstep(40.0, 90.0, distance_to_eye));
	}
	if (wet_here > 0.0) {
		// Wet things are darker and richer, and catch the sky at a glancing angle.
		float soak = wet_here * (strokes_follow_uv ? 0.5 : 1.0);
		color = mix(color, color * color * 0.55 + color * 0.38, soak);
		float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		float close = 1.0 - smoothstep(50.0, 130.0, distance_to_eye);
		shine += water_sheen * soak * grazing * close * (0.35 + tone * 0.7);
		if (!strokes_follow_uv) {
			float puddle = smoothstep(0.93, 0.98, upward) * smoothstep(0.6, 0.64, patches + tone * 0.06) * soak * close;
			color *= 1.0 - puddle * 0.65;
			shine += water_sheen * puddle * (0.12 + 1.1 * grazing);
			shine += water_sheen * rain_rings(world_position.xz, TIME) * smoothstep(0.85, 0.95, upward) * (0.15 + puddle * 0.8) * (1.0 - smoothstep(9.0, 22.0, distance_to_eye));
		}
	}
	if (snow_here > 0.0) {
		float settled = (snow_catch > 0.0 ? world_normal.y : upward) + (patches - 0.5) * 0.5 + tone * 0.25;
		settled = smoothstep(0.0, 0.22, settled + snow_catch - mix(1.25, 0.6, snow_here));
		if (!strokes_follow_uv) {
			// Windblown snow clings to steep rock in ragged ledges.
			float ledges = texture(noise, vec2((world_position.x + world_position.z) * 0.012, world_position.y * 0.055)).r;
			settled = max(settled, smoothstep(0.52, 0.66, ledges + tone * 0.22) * smoothstep(-0.05, 0.25, upward) * snow_here * 0.85);
		}
		settled *= strokes_follow_uv ? 0.45 : 1.0;
		settled *= 1.0 - smoothstep(0.1, 0.6, shore.x); // Lapping water melts it.
		color = mix(color, SNOW_COLOR * (1.0 + tone * 0.2), settled);
		shine *= 1.0 - settled;
	}
	if (shore.y > 0.0) {
		// Seen at a slant, damp ground catches a little of the sky.
		float slant = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		shine += water_sheen * shore.y * pow(slant, 4.0) * 0.3 * skin.look.a * (1.0 - smoothstep(50.0, 90.0, distance_to_eye));
	}
	float contact = 1.0;
	vec3 bounce = vec3(0.0);
	if (nearby_area.z > 0.0 && sheltered < 1.0 && distance_to_eye < 160.0) {
		nearby_at(world_position, world_normal * (FRONT_FACING ? 1.0 : -1.0), contact, bounce);
	}
	ALBEDO = max(color, vec3(0.0)) * contact;
	EMISSION = max(color, vec3(0.0)) * bounce * contact + glow_color * glow_energy * mix(glow_up_close, 1.0, smoothstep(3.0, 35.0, distance_to_eye)) + max(shine, vec3(0.0));
	bool land = blends_ground || surface_kind == 0 || (surface_kind >= 2 && surface_kind <= 5);
	ROUGHNESS = land && quiet_land > 0.5 ? 0.0 : 1.0; // 0 tells finish.gdshader to draw no lines.
	SPECULAR = 0.0;
	band_jitter = tone * 0.5 * strokes_here;
	realness = real ? 1.0 : 0.0;
	roughness_here = clamp(skin.look.g - wet_here * 0.35, 0.12, 1.0);
	vec3 outward = world_normal * (FRONT_FACING ? 1.0 : -1.0);
	vec3 bumped = normalize(outward + skin.tilt - outward * dot(skin.tilt, outward));
	bumpy_normal = real ? normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz) : NORMAL;
	if (real) {
		// In the shade, bumps facing the sky are lighter and hollows are darker.
		AO = clamp(skin.look.a * (0.88 + (bumped.y - outward.y) * 0.55), 0.2, 1.0);
		AO_LIGHT_AFFECT = 0.0;
	}
#ifdef CALM_MEADOW
	// Hills are lit as fully as the grass on them, and the bumps of the turf lie on top of that.
	vec3 slopes = normalize(mix(outward, fuller(outward), calm));
	NORMAL = normalize((VIEW_MATRIX * vec4(slopes, 0.0)).xyz);
	bumpy_normal = real ? normalize((VIEW_MATRIX * vec4(normalize(slopes + skin.tilt), 0.0)).xyz) : NORMAL;
	AO = mix(AO, AO * mix(0.8, 1.0, roots), calm);
	ROUGHNESS = calm > 0.5 ? 0.0 : ROUGHNESS; // No outlines around every blade standing in front of it.
#endif
	own_shade = blends_ground || kind < 0 ? vec3(0.0) : shade_shift(ALBEDO, SHADE_LEAN[kind], AO);
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME) * step(sheltered, 1.5) * sun_here * hole_sun;
}
