shader_type spatial;
render_mode cull_disabled;
// Everything built in Granvale: twelve grimy materials painted by art/models/granvale/textures.py and finished in
// Photoshop. COLOR is the tint and, in alpha, how open to the sky a place is. UV2.x picks the material and UV2.y glows.

#define HAS_SURFACE
#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

uniform sampler2DArray colors : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 dust_color : source_color = vec3(0.68, 0.53, 0.38);
uniform float dust = 0.55; // Sand that has settled on everything.
uniform float glow = 1.0; // How bright lamps are; the map turns this up after dark.
// How metallic each material can be, and whether only its gray parts take the tint.
const float METAL[12] = {0.45, 0.5, 0.15, 0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3};
const float PAINTED[12] = {1.0, 1.0, 0.0, 0.5, 0.0, 0.0, 0.0, 0.7, 0.0, 0.0, 0.0, 0.0};

varying flat int layer;
varying vec3 place;
varying vec3 facing;

void vertex() {
	layer = int(round(UV2.x));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float away = length(VERTEX);
	vec3 paint = texture(colors, vec3(UV, float(layer))).rgb;
	vec3 bump = texture(bumps, vec3(UV, float(layer))).rgb;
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
	color *= 1.0 - wetness * 0.35;
	float snowy = snow_cover * smoothstep(0.35, 0.8, up + (blotch - 0.5) * 0.5) * COLOR.a;
	ALBEDO = mix(color, SNOW_COLOR, snowy);

	float rough = clamp(bump.b + settled * 0.3 - wetness * 0.35 * max(up, 0.0), 0.15, 1.0);
	METALLIC = METAL[layer] * (1.0 - rusted) * (1.0 - settled) * smoothstep(0.85, 0.4, rough) * (1.0 - snowy);
	ROUGHNESS = min(rough, 0.72); // 0.75 is taken: it marks characters.
	SPECULAR = 0.35;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.25;
	vec3 tilt = vec3(bump.rg * 2.0 - 1.0, 0.0) * (1.0 - smoothstep(18.0, 45.0, away)) * 1.1;
	bumpy_normal = normalize(NORMAL + TANGENT * tilt.x + BINORMAL * tilt.y);
	roughness_here = rough;
	realness = 1.0;
	band_jitter = (fine - 0.5) * 0.35;
	cloud_shade = cloud_shadow_at(noise, place.xz, TIME);
	EMISSION = COLOR.rgb * UV2.y * glow * mix(0.55, 1.0, smoothstep(3.0, 14.0, away));
}
