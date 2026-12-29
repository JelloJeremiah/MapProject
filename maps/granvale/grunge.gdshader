shader_type spatial;
render_mode cull_disabled;
// Everything built in Granvale. Metal, wood, planks, stone and cloth wear the materials that all maps share
// (art/materials). Corrugated tin, brick, plaster, concrete and glass are not among those, so they have Granvale's own
// pictures (art/models/granvale/textures.py). COLOR is the tint and, in alpha, how open to the sky a place is.
// UV2.x picks the material and UV2.y glows.

#define HAS_SURFACE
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
uniform float glow = 1.0; // How bright lamps are; the map turns this up after dark.
// How metallic each material can be, and whether only its gray parts take the tint.
const float METAL[13] = {0.45, 0.5, 0.15, 0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.7};
const float PAINTED[13] = {0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.7, 0.0, 0.0, 0.0, 0.0, 0.0};

// How deep each material's hollows are, in metres.
const float RELIEF[13] = {0.0, 0.02, 0.0, 0.0, 0.014, 0.005, 0.018, 0.014, 0.03, 0.008, 0.0, 0.0, 0.0};
// The shared material each one wears (PaintKit.Surface), or -1 for Granvale's own, and the metres before it repeats.
const int SHARED[13] = {8, -1, 8, 8, 7, 6, -1, -1, 1, -1, 9, -1, 8};
const float WIDTH[13] = {1.9, 2.0, 1.9, 1.5, 1.5, 0.8, 2.0, 2.0, 2.4, 2.0, 1.3, 2.0, 1.3};
// Shared materials bring only light and dark. This is the color each has before its tint.
const vec3 BASE[13] = {vec3(0.386, 0.348, 0.304), vec3(1.0), vec3(0.2, 0.115, 0.07), vec3(0.132, 0.116, 0.103), vec3(0.244, 0.17, 0.112), vec3(0.268, 0.195, 0.135),
	vec3(1.0), vec3(1.0), vec3(0.359, 0.296, 0.22), vec3(1.0), vec3(0.471, 0.435, 0.358), vec3(1.0), vec3(0.39, 0.36, 0.31)};
const float RUST[13] = {0.38, 0.0, 0.72, 0.22, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0}; // How much of each metal has rusted.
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

varying flat int layer;
varying vec3 place;
varying vec3 facing;
varying vec2 timber_place; // Beams and single boards only (see timber.gdshaderinc).
varying flat vec2 timber_size;

void vertex() {
	layer = int(round(UV2.x));
	timber_place = CUSTOM0.xy;
	timber_size = CUSTOM0.zw;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float away = length(VERTEX);
	bool shared = SHARED[layer] >= 0;
	bool turned = layer == 4 || layer == 5; // The shared grain runs up the picture, and on these models along it.
	float sheet = shared ? float(SHARED[layer]) + FROM_SHARED : float(layer);
	vec2 at = UV * 2.0 / WIDTH[layer]; // The models' UV counts two metres as one.
	at = turned ? at.yx : at;
	vec2 run = dFdx(at);
	vec2 fall = dFdy(at);
	bool sawn = timber_size.y > 0.0;
	bool cut = sawn && timber_size.x < 0.0 && layer == 5;
	float relief = cut ? 0.0 : RELIEF[layer] * depth_share(away);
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
	if (shared) {
		vec4 look = textureGrad(shared_surfaces, vec3(at, sheet - FROM_SHARED), run, fall);
		vec2 lean = textureGrad(shared_bumps, vec3(at, sheet - FROM_SHARED), run, fall).rg;
		bump = vec3(turned ? vec2(lean.y, 1.0 - lean.x) : vec2(lean.x, 1.0 - lean.y), look.g);
		look.b = layer == 10 ? mix(0.5, look.b, FABRIC_STREAKS[1]) : look.b;
		paint = BASE[layer] * (1.0 + (look.b - 0.5) * vec3(1.25, 1.15, 1.0)) * mix(0.68, 1.08, look.a);
		if (SHARED[layer] == 8) {
			// Rust starts in the roughest places, and more of it on some parts of a thing than on others.
			float spread = texture(noise, vec2(place.x + place.z, place.y) * 0.19).r - 0.5;
			rusted = smoothstep(-0.2, 0.2, look.g + spread * 0.5 - mix(0.95, 0.15, RUST[layer])) * step(0.001, RUST[layer]) * 0.9;
			bump.b = mix(look.g * 0.5 + 0.33, 0.95, rusted);
			bump.rg = mix(vec2(0.5), bump.rg, 0.4); // Old sheets are nearly flat.
			if (layer == 0) { // Seams, so that large walls are made of sheets a metre wide, every other row shifted.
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
		paint = BASE[layer];
		bump = vec3(0.5, 0.5, bump.b);
	}
	if (sawn && away < 60.0 && picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, dFdx(timber_place), dFdy(timber_place), right, up_way)) {
		timber = timber_at(noise, timber_place, timber_size, right, up_way, layer == 5 ? 1.0 : 0.0);
		timber.tint = pow(timber.tint, vec3(1.8)); // Wood is dark here, so wear must be stronger to show.
	}
	// Places lower than what lies around them see less of the sky.
	float hollow = 0.0;
	if (RELIEF[layer] > 0.0 && !cut) {
		hollow = clamp(((shared ? textureLod(shared_surfaces, vec3(at, sheet - FROM_SHARED), 5.0).r : textureLod(heights, vec3(at, sheet), 5.0).r) - height_in(sheet, at, run, fall)) * 1.3, 0.0, 1.0) * (1.0 - smoothstep(20.0, 60.0, away));
	}
	cloth = vec4(0.0);
	warp_way = vec3(0.0, 1.0, 0.0);
	weft_way = vec3(1.0, 0.0, 0.0);
	vec3 threads = vec3(0.0);
	if (layer == 10 && picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, run, fall, right, up_way)) {
		float size = WIDTH[layer] / (FABRIC_WIDTH[1] * 1.6);
		vec4 seen = textureGrad(fabrics, vec3(at * size, 1.0), run * size, fall * size);
		paint *= max(1.0 + (seen.b - 0.5) * 1.3, 0.0);
		warp_way = normalize(up_way);
		weft_way = normalize(right);
		threads = (weft_way * (seen.r * 2.0 - 1.0) + warp_way * (seen.g * 2.0 - 1.0)) * 0.7;
		cloth = cloth_of(1, seen.a);
	}
	vec3 color;
	if (shared) {
		color = mix(paint * COLOR.rgb * 2.0, RUST_COLOR * (paint / BASE[layer]) * (0.6 + COLOR.rgb), rusted);
	} else {
		float most = max(paint.r, max(paint.g, paint.b));
		rusted = smoothstep(0.3, 0.55, (most - min(paint.r, min(paint.g, paint.b))) / max(most, 0.001)) * PAINTED[layer];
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
	color *= mix(vec3(0.5, 0.45, 0.42), vec3(1.0), smoothstep(0.0, 0.8, COLOR.a)); // Soot gathers in corners.
	color *= timber.tint * (1.0 - hollow * 0.4);
	color *= 1.0 - wetness * 0.35;
	float snowy = snow_cover * smoothstep(0.35, 0.8, up + (blotch - 0.5) * 0.5) * COLOR.a;
	ALBEDO = mix(color, SNOW_COLOR, snowy);

	float rough = clamp(bump.b + settled * 0.3 - wetness * 0.35 * max(up, 0.0), 0.15, 1.0);
	METALLIC = METAL[layer] * (1.0 - rusted) * (1.0 - settled) * smoothstep(0.85, 0.4, rough) * (1.0 - snowy);
	ROUGHNESS = min(rough, 0.72); // 0.75 is taken: it marks characters.
	SPECULAR = 0.35;
	AO = COLOR.a * (1.0 - hollow * 0.55) * timber.open;
	AO_LIGHT_AFFECT = 0.25;
	vec3 tilt = vec3(bump.rg * 2.0 - 1.0, 0.0) * (1.0 - smoothstep(18.0, 45.0, away)) * 1.1;
	bumpy_normal = normalize(NORMAL + TANGENT * tilt.x + BINORMAL * tilt.y + timber.lean + threads);
	// In the shade, bumps facing the sky are lighter, so walls keep their shape without any sun.
	AO = clamp(AO * (0.92 + ((INV_VIEW_MATRIX * vec4(bumpy_normal, 0.0)).y - up) * 0.55), 0.0, 1.0);
	roughness_here = rough;
	realness = 1.0;
	band_jitter = (fine - 0.5) * 0.35;
	cloud_shade = cloud_shadow_at(noise, place.xz, TIME) * sun_here;
	EMISSION = COLOR.rgb * UV2.y * glow * mix(0.55, 1.0, smoothstep(3.0, 14.0, away));
}
