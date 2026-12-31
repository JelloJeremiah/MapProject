shader_type spatial;
render_mode cull_disabled;
// Everything built of whole models: Granvale and the towns in props/towns. Metal, wood, planks, brick, plaster, stone and cloth wear the materials that all maps
// share (art/materials). Corrugated tin, concrete and glass are not among those, so they have pictures of their own
// (art/models/granvale/textures.py). COLOR is the tint and, in alpha, how open to the sky a place is.
// UV2.x picks the material and UV2.y glows. The materials are LOOKS in art/models/granvale/kit.py: 0 plate, 1 corrugated,
// 2 rust, 3 iron, 4 planks, 5 wood, 6 brick, 7 plaster, 8 stone, 9 concrete, 10 canvas, 11 glass, 12 brass, 13 cut blocks,
// 14 old plaster with holes, showing the brick behind it, 15 slates, 16 copper gone green, 17 smooth white shell, 18 dark
// glass that mirrors the sky, 19 leaves.

#define HAS_SURFACE
#define OWN_SHADE
#define FABRIC
#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

uniform sampler2DArray colors : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray heights : repeat_enable, filter_linear_mipmap_anisotropic; // 1 is the surface, 0 the deepest hollow.
uniform sampler2DArray shared_surfaces : repeat_enable, filter_linear_mipmap_anisotropic; // Height, roughness, tint, openness.
uniform sampler2DArray shared_bumps : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 dust_color : source_color = vec3(0.68, 0.53, 0.38);
uniform float dust = 0.55; // Sand that has settled on everything.
uniform float plaster_wear = 0.8; // Chips, flakes and dirt on plaster.
uniform float crumble = 0.42; // How much old plaster has fallen off, baring the brick behind it.
uniform vec3 bare_tint : source_color = vec3(0.62, 0.55, 0.51); // Of that brick.
uniform vec3 mortar_color : source_color = vec3(0.62, 0.56, 0.48);
uniform float soot = 1.0; // How dark corners are with dirt.
uniform vec3 sky_color : source_color = vec3(0.55, 0.66, 0.78); // What glass mirrors.
uniform float glow = 1.0; // How bright lamps are; the map turns this up after dark.
// How metallic each material can be, and whether only its gray parts take the tint.
const float METAL[15] = {0.45, 0.5, 0.15, 0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.7, 0.0, 0.0};
const float PAINTED[15] = {0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};

// How deep each material's hollows are, in metres.
const float RELIEF[20] = {0.0, 0.02, 0.0, 0.0, 0.014, 0.005, 0.017, 0.005, 0.03, 0.008, 0.0, 0.0, 0.0, 0.022, 0.005, 0.0, 0.0, 0.0, 0.0, 0.0};
// The shared material each one wears (PaintKit.Surface), or -1 for Granvale's own, and the metres before it repeats.
const int SHARED[20] = {8, -1, 8, 8, 7, 6, 15, 11, 1, -1, 9, -1, 8, 13, 11, 1, 8, 11, 8, 3};
const float WIDTH[20] = {1.9, 2.0, 1.9, 1.5, 1.5, 0.8, 2.0, 3.0, 2.4, 2.0, 1.3, 2.0, 1.3, 2.0, 3.0, 2.4, 1.9, 4.0, 3.0, 0.7};
// Shared materials bring only light and dark. This is the color each has before its tint.
const vec3 BASE[20] = {vec3(0.386, 0.348, 0.304), vec3(1.0), vec3(0.2, 0.115, 0.07), vec3(0.132, 0.116, 0.103), vec3(0.244, 0.17, 0.112), vec3(0.268, 0.195, 0.135),
	vec3(0.34, 0.165, 0.105), vec3(0.528, 0.457, 0.353), vec3(0.359, 0.296, 0.22), vec3(1.0), vec3(0.471, 0.435, 0.358), vec3(1.0), vec3(0.39, 0.36, 0.31),
	vec3(0.36, 0.30, 0.225), vec3(0.528, 0.457, 0.353), vec3(0.34, 0.34, 0.35), vec3(0.42, 0.42, 0.40), vec3(0.46, 0.455, 0.44), vec3(0.12), vec3(0.42, 0.44, 0.36)};
const float RUST[20] = {0.38, 0.0, 0.72, 0.22, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0}; // How much of each metal has rusted.
const vec3 RUST_COLOR = vec3(0.147, 0.055, 0.022);
const float FROM_SHARED = 100.0; // Added to a sheet's number when it is one of the shared ones.

float height_in(float sheet, vec2 at, vec2 run, vec2 fall) {
	if (sheet >= FROM_SHARED) {
		return textureGrad(shared_surfaces, vec3(at, sheet - FROM_SHARED), run, fall).r;
	}
	return textureGrad(heights, vec3(at, sheet), run, fall).r;
}

#include "res://shaders/depth.gdshaderinc"
#include "res://shaders/timber.gdshaderinc"
#include "res://shaders/plaster.gdshaderinc"
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif

instance uniform float carriage = 0.0; // Windows of railway coaches: 1 shows a lit compartment, -1 dark and dusty glass.

varying flat int layer;
varying vec3 own_place;
varying vec3 own_facing;
varying vec3 place;
varying vec3 facing;
varying vec2 timber_place; // Beams and single boards only (see timber.gdshaderinc).
varying flat vec2 timber_size;

void vertex() {
	layer = int(round(UV2.x));
	own_place = VERTEX;
	own_facing = NORMAL;
	timber_place = CUSTOM0.xy;
	timber_size = CUSTOM0.zw;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// What can be seen of a coach's inside: the wall across the aisle, lamps along the ceiling, backs of seats and a few travelers.
// It lies behind the glass, so it shifts as the coach goes by.
vec3 compartment(vec3 at, vec3 out_way, vec3 look) {
	if (abs(out_way.x) < 0.5) {
		return vec3(0.34, 0.17, 0.07) * smoothstep(2.1, 3.0, at.y); // The end wall, with the light of the lamps above it.
	}
	vec3 deep = at + look * (1.3 / max(abs(look.x), 0.25));
	float lamp = abs(fract(deep.z / 2.2) - 0.5) * 2.2;
	vec3 light = vec3(1.0, 0.62, 0.3) * (0.16 + 0.5 * exp(-lamp * lamp * 2.2) * smoothstep(1.9, 2.95, deep.y));
	light += vec3(1.0, 0.78, 0.48) * smoothstep(0.17, 0.07, length(vec2(lamp, deep.y - 2.84))) * 1.1;
	vec3 seat = at + look * (0.5 / max(abs(look.x), 0.25));
	float place_here = fract(seat.z / 1.1) - 0.5;
	float who = fract(sin(floor(seat.z / 1.1) * 78.2 + sign(out_way.x) * 3.1) * 4375.5);
	float back = smoothstep(0.02, -0.02, max(abs(place_here * 1.1 + 0.3) - 0.09, seat.y - 2.52));
	float head = who > 0.55 ? smoothstep(0.02, -0.02, length(vec2(place_here * 1.1, seat.y - 2.5)) - 0.13) : 0.0;
	float body = who > 0.55 ? smoothstep(0.02, -0.02, max(abs(place_here * 1.1) - 0.21 + max(seat.y - 2.2, 0.0) * 0.5, seat.y - 2.38)) : 0.0;
	return light * (1.0 - 0.85 * max(back, max(head, body)));
}

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && is_cut_away(place, CAMERA_POSITION_WORLD, FRAGCOORD.xy, false)) {
		discard;
	}
#endif
	float away = length(VERTEX);
	int kind = layer;
	vec3 tint = COLOR.rgb;
	vec2 look_at = UV;
	bool plastered = kind == 7 || kind == 14;
	vec2 on_wall = vec2(UV.x, 1.0 - UV.y) * 2.0; // Metres along a wall and up from its foot.
	float strain = 0.0; // Plaster wears first in corners, under sills and along the foot of a wall.
	float hole_shade = 1.0;
	float hole_sun = 1.0;
	bool broken = false;
	if (plastered) {
		strain = 0.15 * smoothstep(0.8, 0.35, COLOR.a) + 0.10 * exp(-max(on_wall.y, 0.0) / 0.22);
	}
	if (kind == 14) {
		// Where plaster is gone the eye goes on, past the broken edge, to the brick behind it.
		vec3 along_wall;
		vec3 up_wall;
		float pull = strain * 0.6;
		float gone = plaster_gone(on_wall) + pull;
		strain += 0.5 * smoothstep(-0.05, -0.015, gone); // The skin goes first, so undercoat shows around each hole.
		bool has_ways = picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, dFdx(on_wall), dFdy(on_wall), along_wall, up_wall);
		if (gone > 0.0) {
			float thick = has_ways && parallax_steps > 0 ? PLASTER_THICK * depth_share(away) : 0.0;
			vec3 in_metres = way_across(-VIEW, NORMAL, thick);
			vec2 slide = has_ways ? vec2(dot(in_metres, along_wall), dot(in_metres, up_wall)) : vec2(0.0);
			for (int index = 1; index <= 5 && parallax_steps > 0; index++) {
				vec2 farther = on_wall + slide * float(index) / 5.0;
				if (plaster_gone(farther) + pull <= 0.0) {
					broken = true;
					on_wall = farther;
					break;
				}
			}
			if (!broken) {
				on_wall += slide;
				kind = 6;
				plastered = false;
				tint = bare_tint;
				hole_shade = mix(0.62, 1.0, smoothstep(0.0, 0.035, plaster_gone(on_wall) + pull)); // Dim right under the edge.
				vec3 to_sun = (VIEW_MATRIX * vec4(sun_way, 0.0)).xyz;
				if (parallax_steps >= 12 && has_ways && dot(to_sun, NORMAL) > 0.0) {
					vec3 out_to_sun = way_across(to_sun, NORMAL, thick);
					vec2 sunward = vec2(dot(out_to_sun, along_wall), dot(out_to_sun, up_wall));
					for (int index = 1; index <= 4; index++) {
						if (plaster_gone(on_wall + sunward * float(index) / 4.0) + pull <= 0.0) {
							hole_sun = 0.15;
						}
					}
				}
			}
			look_at = vec2(on_wall.x, 2.0 - on_wall.y) * 0.5;
		}
	}
	bool shared = SHARED[kind] >= 0;
	bool turned = kind == 4 || kind == 5; // The shared grain runs up the picture, and on these models along it.
	float sheet = shared ? float(SHARED[kind]) + FROM_SHARED : float(kind);
	vec2 at = look_at * 2.0 / WIDTH[kind]; // The models' UV counts two metres as one.
	vec2 run = dFdx(UV) * 2.0 / WIDTH[kind]; // Not from `at`, which jumps at the edge of a hole.
	vec2 fall = dFdy(UV) * 2.0 / WIDTH[kind];
	if (turned) {
		at = at.yx;
		run = run.yx;
		fall = fall.yx;
	}
	bool sawn = timber_size.y > 0.0;
	bool cut = sawn && timber_size.x < 0.0 && kind == 5;
	float relief = cut ? 0.0 : RELIEF[kind] * depth_share(away);
	float sun_here = 1.0;
	vec3 right;
	vec3 up_way;
	if (parallax_steps > 0 && relief > 0.001 && picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, run, fall, right, up_way)) {
		float depth;
		sun_here = sink_flat(sheet, at, right, up_way, relief, VIEW, NORMAL, (VIEW_MATRIX * vec4(sun_way, 0.0)).xyz, run, fall, depth);
		sun_here = mix(1.0, sun_here, depth_share(away));
	}
	vec3 paint;
	vec3 bump; // How far it leans, from 0 to 1 with 0.5 for flat, and roughness.
	float rusted = 0.0;
	float mortar = 0.0;
	vec3 flaked = vec3(0.0); // How far the edges of flakes lean.
	if (shared) {
		vec4 look = textureGrad(shared_surfaces, vec3(at, sheet - FROM_SHARED), run, fall);
		vec2 lean = textureGrad(shared_bumps, vec3(at, sheet - FROM_SHARED), run, fall).rg;
		bump = vec3(turned ? vec2(lean.y, 1.0 - lean.x) : vec2(lean.x, 1.0 - lean.y), look.g);
		look.b = kind == 10 ? mix(0.5, look.b, FABRIC_STREAKS[1]) : look.b;
		paint = BASE[kind] * (1.0 + (look.b - 0.5) * vec3(1.25, 1.15, 1.0)) * mix(0.68, 1.08, look.a);
		if (SHARED[kind] >= 13) { // Laid in rows, with mortar in the low places.
			paint *= vec3(1.0) + (look.b - 0.5) * vec3(0.0, 0.35, 0.45) * (kind == 6 ? 1.0 : 0.25); // Dark bricks are redder.
			mortar = 1.0 - smoothstep(0.22, 0.40, look.r);
		}
		if (kind < 15 && soot < 1.0) { // Where things are looked after, metal and stone are nearly even.
			float even = mix(0.25, 1.0, soot);
			paint = mix(BASE[kind], paint, even);
			look.g = mix(0.4, look.g, even);
			bump.rg = mix(vec2(0.5), bump.rg, mix(0.4, 1.0, soot));
		}
		if (kind == 15) { // Slates in rows, every other one shifted. Each is a stone of its own, and lies on the row below it.
			vec2 rows = on_wall / vec2(0.26, 0.2);
			rows.x += 0.5 * mod(floor(rows.y), 2.0);
			vec2 slate = fract(rows);
			float own = fract(sin(dot(floor(rows), vec2(12.99, 78.23))) * 43758.5453);
			vec2 blur = max(fwidth(on_wall) / vec2(0.26, 0.2), vec2(0.001));
			float near = 1.0 - smoothstep(0.25, 0.9, max(blur.x, blur.y)); // Farther off, only their average.
			float gap = max(1.0 - smoothstep(0.03, 0.05 + blur.x, 0.5 - abs(slate.x - 0.5)), 1.0 - smoothstep(0.05, 0.12 + blur.y, slate.y));
			paint *= mix(0.86, mix(0.78, 1.2, own) * (1.0 - gap * 0.55), near);
			bump.b = mix(0.8, 0.5 + own * 0.35, near);
		} else if (kind == 16) { // Green copper, with darker streaks where the rain runs and brown where hands or feet rub.
			float runs = texture(noise, on_wall * vec2(1.7, 0.09)).r;
			paint *= mix(0.78, 1.18, smoothstep(0.3, 0.7, runs));
			paint = mix(paint, vec3(0.30, 0.19, 0.12), smoothstep(0.62, 0.8, runs * 0.6 + look.b * 0.4) * 0.45);
			bump = vec3(mix(vec2(0.5), bump.rg, 0.25), 0.6);
		} else if (kind == 17) { // Cast in one piece: hardly any grain, and fine joints every three metres.
			paint = mix(BASE[17], paint, 0.18);
			vec2 off = 0.5 - abs(fract(on_wall / 3.0) - 0.5);
			vec2 blur = max(fwidth(on_wall) / 3.0, vec2(0.0005));
			vec2 line = (1.0 - smoothstep(vec2(0.0015), vec2(0.0025) + blur, off)) * clamp(0.004 / blur, 0.0, 1.0);
			paint *= 1.0 - max(line.x, line.y) * 0.3;
			bump = vec3(mix(vec2(0.5), bump.rg, 0.08), 0.42);
		} else if (kind == 18) {
			paint = BASE[18];
			bump = vec3(0.5, 0.5, 0.16);
		} else if (kind == 19) {
			paint *= mix(0.7, 1.25, texture(noise, on_wall * 2.1).r);
			bump.b = 1.0;
		}
		if (plastered) {
			float cloud = texture(noise, on_wall * 0.13 + 0.6).r;
			float grit = texture(noise, on_wall * 2.3 + 0.2).r;
			float wash = texture(noise, on_wall * vec2(1.1, 0.35) + 0.45).r * 0.6 + texture(noise, on_wall * vec2(4.3, 1.1)).r * 0.4 - 0.5;
			float bare = limewash(paint, on_wall, strain, wash, cloud, grit);
			bump.b = mix(bump.b, 1.0, bare);
			flaked = lean_of(-0.0025 * bare, dFdx(VERTEX), dFdy(VERTEX), NORMAL) * (1.0 - smoothstep(6.0, 18.0, away));
			// Smoke and dust in the corners, splashes at the foot, and rain running down.
			float splash = 1.0 - smoothstep(0.0, 0.55, on_wall.y + (cloud - 0.5) * 0.7 + (grit - 0.5) * 0.25);
			float runs = smoothstep(0.42, 0.72, texture(noise, on_wall * vec2(1.9, 0.07)).r * 0.8 + grit * 0.2);
			float dirt = smoothstep(0.75, 0.25, COLOR.a) * (0.3 + grit * 0.5) + splash * 0.42 + runs * 0.22;
			paint *= mix(vec3(1.0), vec3(0.50, 0.42, 0.33), clamp(dirt * (0.35 + 0.65 * plaster_wear), 0.0, 0.85));
			paint *= broken ? vec3(0.74, 0.70, 0.66) : vec3(1.0); // The raw side of the plaster.
		}
		if (SHARED[kind] == 8 && kind < 15) {
			// Rust starts in the roughest places, and more of it on some parts of a thing than on others.
			float spread = texture(noise, vec2(place.x + place.z, place.y) * 0.19).r - 0.5;
			rusted = smoothstep(-0.2, 0.2, look.g + spread * 0.5 - mix(0.95, 0.15, RUST[kind])) * step(0.001, RUST[kind]) * 0.9 * smoothstep(0.0, 0.6, soot);
			bump.b = mix(look.g * 0.5 + 0.33, 0.95, rusted);
			bump.rg = mix(vec2(0.5), bump.rg, 0.4); // Old sheets are nearly flat.
			if (kind == 0) { // Seams, so that large walls are made of sheets a metre wide, every other row shifted.
				vec2 sheets = UV * 2.0;
				sheets.x += 0.5 * mod(floor(sheets.y), 2.0);
				vec2 off = 0.5 - abs(fract(sheets) - 0.5);
				vec2 blur = max(fwidth(UV * 2.0), vec2(0.001));
				vec2 line = (1.0 - smoothstep(vec2(0.005), vec2(0.007) + blur, off)) * clamp(0.014 / blur, 0.0, 1.0);
				float seam = max(line.x, line.y);
				rusted = max(rusted, (1.0 - smoothstep(0.0, 0.07, min(off.x, off.y))) * smoothstep(0.35, 0.65, look.b + spread) * 0.8);
				paint *= 1.0 - seam * 0.6;
			}
		}
	} else {
		paint = textureGrad(colors, vec3(at, sheet), run, fall).rgb;
		bump = textureGrad(bumps, vec3(at, sheet), run, fall).rgb;
	}
	Timber timber = Timber(vec3(1.0), vec3(0.0), 1.0);
	if (cut) { // Rings instead of grain.
		paint = BASE[kind];
		bump = vec3(0.5, 0.5, bump.b);
	}
	if (sawn && away < 60.0 && picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, dFdx(timber_place), dFdy(timber_place), right, up_way)) {
		timber = timber_at(noise, timber_place, timber_size, right, up_way, kind == 5 ? 1.0 : 0.0);
		timber.tint = pow(timber.tint, vec3(1.8)); // Wood is dark here, so wear must be stronger to show.
	}
	// Places lower than what lies around them see less of the sky.
	float hollow = 0.0;
	if (RELIEF[kind] > 0.0 && !cut) {
		hollow = clamp(((shared ? textureLod(shared_surfaces, vec3(at, sheet - FROM_SHARED), 5.0).r : textureLod(heights, vec3(at, sheet), 5.0).r) - height_in(sheet, at, run, fall)) * 1.3, 0.0, 1.0) * (1.0 - smoothstep(20.0, 60.0, away));
	}
	cloth = vec4(0.0);
	warp_way = vec3(0.0, 1.0, 0.0);
	weft_way = vec3(1.0, 0.0, 0.0);
	vec3 threads = vec3(0.0);
	if (kind == 10 && picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, run, fall, right, up_way)) {
		float size = WIDTH[kind] / (FABRIC_WIDTH[1] * 1.6);
		vec4 seen = textureGrad(fabrics, vec3(at * size, 1.0), run * size, fall * size);
		paint *= max(1.0 + (seen.b - 0.5) * 1.3, 0.0);
		warp_way = normalize(up_way);
		weft_way = normalize(right);
		threads = (weft_way * (seen.r * 2.0 - 1.0) + warp_way * (seen.g * 2.0 - 1.0)) * 0.7;
		cloth = cloth_of(1, seen.a);
	}
	vec3 color;
	if (shared) {
		color = mix(paint * tint * 2.0, RUST_COLOR * (paint / BASE[kind]) * (0.6 + tint), rusted);
		color = mix(color, mortar_color * (0.55 + 0.7 * dot(tint, vec3(0.3, 0.59, 0.11))), mortar) * hole_shade;
	} else {
		float most = max(paint.r, max(paint.g, paint.b));
		rusted = smoothstep(0.3, 0.55, (most - min(paint.r, min(paint.g, paint.b))) / max(most, 0.001)) * (kind > 14 ? 0.0 : PAINTED[min(kind, 14)]);
		paint = mix(paint, vec3(dot(paint, vec3(0.3, 0.55, 0.15))), rusted * 0.12); // Calmer rust than the pictures have.
		color = paint * mix(COLOR.rgb * 2.0, vec3(0.85), rusted);
	}
	// Broad fading and dampness, so that no wall shows the picture repeating.
	float broad = texture(noise, vec2(place.x + place.z, place.y * 0.7) * 0.061).r;
	color *= mix(0.8, 1.16, smoothstep(0.25, 0.75, broad));

	float up = (INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : NORMAL, 0.0)).y;
	float blotch = texture(noise, place.xz * 0.11 + place.y * 0.07).r;
	float fine = texture(noise, place.xz * 0.47 + place.yy * 0.31).r;
	float settled = dust * smoothstep(0.35, 0.95, up) * smoothstep(0.25, 0.7, blotch * 0.6 + fine * 0.5);
	settled = max(settled, dust * smoothstep(1.1, 0.0, place.y + blotch * 0.7) * 0.6 * step(-0.3, place.y)); // Kicked up along the foot of walls.
	color = mix(color, dust_color * (0.6 + fine * 0.6), settled * COLOR.a);
	color *= mix(mix(vec3(0.84), vec3(0.5, 0.45, 0.42), soot), vec3(1.0), smoothstep(0.0, 0.8, COLOR.a)); // Soot gathers in corners.
	color *= timber.tint * (1.0 - hollow * 0.4);
	float worn = clamp(bump.b, 0.0, 1.0);
	float gleam = away < 130.0 ? wear_on(noise, place, normalize(facing) * (FRONT_FACING ? 1.0 : -1.0), 0.25, color, worn) : 0.0;
	bump.b = worn;
	color *= 1.0 - wetness * 0.35;
	float snowy = snow_cover * smoothstep(0.35, 0.8, up + (blotch - 0.5) * 0.5) * COLOR.a;
	ALBEDO = mix(color, SNOW_COLOR, snowy);

	float rough = clamp(bump.b + settled * 0.3 - wetness * 0.35 * max(up, 0.0), 0.15, 1.0);
	METALLIC = (kind == 16 ? 0.25 : (kind > 14 ? 0.0 : METAL[min(kind, 14)])) * (1.0 - rusted) * (1.0 - settled) * smoothstep(0.85, 0.4, rough) * (1.0 - snowy);
	ROUGHNESS = min(rough, 0.72); // 0.75 is taken: it marks characters.
	SPECULAR = 0.35;
	AO = COLOR.a * (1.0 - hollow * 0.55) * timber.open;
	AO_LIGHT_AFFECT = 0.25;
	vec3 tilt = vec3(bump.rg * 2.0 - 1.0, 0.0) * (1.0 - smoothstep(18.0, 45.0, away)) * 1.1;
	bumpy_normal = normalize(NORMAL + TANGENT * tilt.x + BINORMAL * tilt.y + timber.lean + threads + flaked);
	// In the shade, bumps facing the sky are lighter, so walls keep their shape without any sun.
	AO = clamp(AO * (0.92 + ((INV_VIEW_MATRIX * vec4(bumpy_normal, 0.0)).y - up) * 0.55), 0.0, 1.0);
	roughness_here = rough;
	// Tin shades like other metal and concrete like stone. Glass and leaves are left alone.
	vec3 lean = shared ? SHADE_LEAN[SHARED[kind]] : (kind == 1 ? SHADE_LEAN[8] : (kind == 9 ? SHADE_LEAN[1] : vec3(0.0)));
	lean = kind == 16 ? COPPER_LEAN : (kind == 12 ? BRASS_LEAN : (kind == 18 ? vec3(0.0) : lean));
	own_shade = shade_shift(ALBEDO, mix(lean, SHADE_LEAN[8], rusted * step(0.001, lean.g)), AO);
	realness = 1.0;
	band_jitter = (fine - 0.5) * 0.35;
	cloud_shade = cloud_shadow_at(noise, place.xz, TIME) * sun_here * hole_sun;
	EMISSION = COLOR.rgb * UV2.y * glow * mix(0.55, 1.0, smoothstep(3.0, 14.0, away));
	if (kind != 18 && away < 160.0) {
		EMISSION += ALBEDO * glow_at(place, normalize(facing) * (FRONT_FACING ? 1.0 : -1.0)) * mix(0.5, 1.0, COLOR.a);
	}
	if (kind == 18) { // The sky and the land in the glass, stronger along it than straight on.
		vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, normalize(NORMAL)), 0.0)).xyz;
		float edge = 0.12 + 0.75 * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
		float ripple = texture(noise, place.xz * 0.05 + place.yy * 0.09).r - 0.5;
		vec3 mirrored = mix(vec3(0.10, 0.11, 0.09), sky_color, smoothstep(-0.12, 0.2, back.y + ripple * 0.3)) * mix(0.75, 1.15, smoothstep(0.1, 0.9, back.y));
		EMISSION += mirrored * edge * (1.0 - snowy) * COLOR.a * dot(sky_color, vec3(0.6));
	}
	if (carriage != 0.0 && UV2.y > 0.1) {
		EMISSION = carriage > 0.0 ? compartment(own_place, normalize(own_facing), normalize(own_place - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz)) * glow : vec3(0.0);
		ALBEDO = mix(vec3(0.035, 0.04, 0.045), dust_color, 0.12 + settled * 0.3 + blotch * 0.1);
		METALLIC = 0.0;
		roughness_here = 0.3;
		ROUGHNESS = 0.3;
	}
}
