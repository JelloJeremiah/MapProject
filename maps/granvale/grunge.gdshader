shader_type spatial;
render_mode cull_disabled;
// Everything built in Granvale: twelve grimy materials painted by art/models/granvale/textures.py and finished in
// Photoshop. COLOR is the tint and, in alpha, how open to the sky a place is. UV2.x picks the material and UV2.y glows.

#define HAS_SURFACE
#define FABRIC
#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

uniform sampler2DArray colors : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray heights : repeat_enable, filter_linear_mipmap_anisotropic; // 1 is the surface, 0 the deepest hollow.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 dust_color : source_color = vec3(0.68, 0.53, 0.38);
uniform float dust = 0.55; // Sand that has settled on everything.
uniform float glow = 1.0; // How bright lamps are; the map turns this up after dark.
// How metallic each material can be, and whether only its gray parts take the tint.
const float METAL[12] = {0.45, 0.5, 0.15, 0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3};
const float PAINTED[12] = {1.0, 1.0, 0.0, 0.5, 0.0, 0.0, 0.0, 0.7, 0.0, 0.0, 0.0, 0.0};

// How deep each material's hollows are, in metres.
const float RELIEF[12] = {0.005, 0.02, 0.0, 0.0, 0.012, 0.007, 0.018, 0.014, 0.03, 0.008, 0.0, 0.0};

float height_in(float sheet, vec2 at, vec2 run, vec2 fall) {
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
	float sheet = float(layer);
	vec2 run = dFdx(UV);
	vec2 fall = dFdy(UV);
	vec2 at = UV;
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
	vec3 paint = textureGrad(colors, vec3(at, sheet), run, fall).rgb;
	vec3 bump = textureGrad(bumps, vec3(at, sheet), run, fall).rgb;
	Timber timber = Timber(vec3(1.0), vec3(0.0), 1.0);
	if (cut) { // Rings instead of grain.
		paint = textureLod(colors, vec3(at, sheet), 7.0).rgb;
		bump = vec3(0.5, 0.5, bump.b);
	}
	if (sawn && away < 60.0 && picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, dFdx(timber_place), dFdy(timber_place), right, up_way)) {
		timber = timber_at(noise, timber_place, timber_size, right, up_way, layer == 5 ? 1.0 : 0.0);
		timber.tint = pow(timber.tint, vec3(1.8)); // Wood is dark here, so wear must be stronger to show.
	}
	// Places lower than what lies around them see less of the sky.
	float hollow = 0.0;
	if (RELIEF[layer] > 0.0 && !cut) {
		hollow = clamp((textureLod(heights, vec3(at, sheet), 5.0).r - height_in(sheet, at, run, fall)) * 1.3, 0.0, 1.0) * (1.0 - smoothstep(20.0, 60.0, away));
	}
	cloth = vec4(0.0);
	warp_way = vec3(0.0, 1.0, 0.0);
	weft_way = vec3(1.0, 0.0, 0.0);
	vec3 threads = vec3(0.0);
	if (layer == 10 && picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, run, fall, right, up_way)) {
		// Canvas: one step in the picture is two metres of cloth.
		float size = 2.0 / (FABRIC_WIDTH[1] * 1.6);
		vec4 seen = textureGrad(fabrics, vec3(at * size, 1.0), run * size, fall * size);
		paint *= max(1.0 + (seen.b - 0.5) * 1.3, 0.0);
		warp_way = normalize(up_way);
		weft_way = normalize(right);
		threads = (weft_way * (seen.r * 2.0 - 1.0) + warp_way * (seen.g * 2.0 - 1.0)) * 0.7;
		cloth = cloth_of(1, seen.a);
	}
	float most = max(paint.r, max(paint.g, paint.b));
	float rusted = smoothstep(0.3, 0.55, (most - min(paint.r, min(paint.g, paint.b))) / max(most, 0.001)) * PAINTED[layer];
	paint = mix(paint, vec3(dot(paint, vec3(0.3, 0.55, 0.15))), rusted * 0.12 + (layer == 2 ? 0.2 : 0.0)); // Calmer rust than the pictures have.
	vec3 color = paint * mix(COLOR.rgb * 2.0, vec3(0.85), rusted);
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
