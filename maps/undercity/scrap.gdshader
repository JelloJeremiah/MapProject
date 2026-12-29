shader_type spatial;
// Scavenged metal, wood and cloth with physically based light: rust is rough and dull, bare metal
// shines and mirrors its surroundings. Brush marks keep it at home among the painted maps.
// COLOR is the paint. UV.x is how metallic the piece is. UV.y is how rough: above 0.93 means cloth.

#include "res://shaders/weather.gdshaderinc"

uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
// Painted by make_roughness_maps.gd. Red: roughness. Green: where rust or dirt settles. Blue: height.
uniform sampler2D metal_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap_anisotropic; // The shared materials, for timber.
uniform sampler2D cloth_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 rust_dark : source_color = vec3(0.27, 0.17, 0.125);
uniform vec3 rust_light : source_color = vec3(0.5, 0.315, 0.2);
uniform float rust_amount = 0.5;
uniform float bumps = 0.012; // Depth of dents and flakes, in metres.
uniform bool moves = false; // Turning things carry their rust along with them.

const float METAL_RELIEF = 0.016; // How deep dents and flaked paint go, in metres.

float height_in(float unused, vec2 at, vec2 run, vec2 fall) {
	if (unused > 0.0) {
		return textureGrad(surfaces, vec3(at, unused), run, fall).r;
	}
	// Wider steps blur the finest grit, which would only shimmer.
	return clamp((textureGrad(metal_map, at, run * 3.0, fall * 3.0).b - 0.35) * 2.6, 0.0, 1.0);
}

#include "res://shaders/depth.gdshaderinc"
#include "res://shaders/timber.gdshaderinc"
#include "res://shaders/fabric.gdshaderinc"
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif

const float TIMBER = 6.0; // Wood among the shared materials, and how many metres it covers.
const float TIMBER_WIDTH = 0.8;
const float TIMBER_RELIEF = 0.007;

varying vec3 place;
varying vec3 facing;
varying vec2 timber_place; // Beams and boards only (see timber.gdshaderinc).
varying flat vec2 timber_size;

void vertex() {
	timber_place = CUSTOM0.xy;
	timber_size = CUSTOM0.zw;
	place = moves ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = moves ? NORMAL : normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float around(sampler2D picture, vec3 at, vec3 weights) {
	return texture(picture, at.zy).r * weights.x + texture(picture, at.xz).r * weights.y + texture(picture, at.xy).r * weights.z;
}

vec3 map_around(sampler2D picture, vec3 at, vec3 weights) {
	return texture(picture, at.zy).rgb * weights.x + texture(picture, at.xz).rgb * weights.y + texture(picture, at.xy).rgb * weights.z;
}

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && is_cut_away(place, CAMERA_POSITION_WORLD, FRAGCOORD.xy, false)) {
		discard;
	}
#endif
	vec3 weights = pow(abs(facing), vec3(4.0));
	weights /= weights.x + weights.y + weights.z;
	float away = length(VERTEX);
	float metal = UV.x;
	vec3 deep = place;
	float hollow = 0.0;
	if (metal > 0.05 && !moves && parallax_steps > 0 && away < PARALLAX_REACH) {
		int side = weights.y >= max(weights.x, weights.z) ? 1 : (weights.x > weights.z ? 0 : 2);
		vec3 slide = way_across(normalize(place - CAMERA_POSITION_WORLD), facing * (FRONT_FACING ? 1.0 : -1.0), METAL_RELIEF * depth_share(away));
		vec3 along = dFdx(place) * 0.5;
		vec3 down = dFdy(place) * 0.5;
		vec3 at = place * 0.5;
		vec3 shift = slide * 0.5;
		float depth = side == 1 ? sink_into(0.0, at.xz, shift.xz, along.xz, down.xz)
				: (side == 0 ? sink_into(0.0, at.zy, shift.zy, along.zy, down.zy) : sink_into(0.0, at.xy, shift.xy, along.xy, down.xy));
		deep = place + slide * depth;
		hollow = smoothstep(0.4, 0.95, depth) * depth_share(away);
	}
	float strokes = around(brush, place * 0.42, weights);
	float blotches = around(noise, place * 0.13, weights);
	// Rain has drawn the rust downward in streaks.
	float streaks = around(noise, place * vec3(0.55, 0.05, 0.55), weights);
	Timber timber = Timber(vec3(1.0), vec3(0.0), 1.0);
	Weave weave = Weave(vec3(0.0), 0.5, 0.5, vec3(0.0), vec3(0.0));
	vec3 grain; // Roughness, dirt and height from the maps.
	if (timber_size.y > 0.0) {
		vec2 at = timber_place.yx / TIMBER_WIDTH + fract(timber_size.y) * vec2(7.3, 3.1);
		vec2 run = dFdx(timber_place.yx) / TIMBER_WIDTH;
		vec2 fall = dFdy(timber_place.yx) / TIMBER_WIDTH;
		vec3 across_way;
		vec3 grain_way;
		picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, run, fall, across_way, grain_way);
		vec4 look;
		if (timber_size.x < 0.0) {
			look = textureLod(surfaces, vec3(at, TIMBER), 7.0); // A cut end has rings instead of grain.
		} else {
			if (parallax_steps > 0 && away < PARALLAX_REACH) {
				float depth;
				sink_flat(TIMBER, at, across_way, grain_way, TIMBER_RELIEF * depth_share(away), VIEW, NORMAL, -NORMAL, run, fall, depth);
				hollow = smoothstep(0.4, 0.95, depth) * depth_share(away);
			}
			look = textureGrad(surfaces, vec3(at, TIMBER), run, fall);
		}
		timber = timber_at(noise, timber_place, timber_size, grain_way * TIMBER_WIDTH, across_way * TIMBER_WIDTH, 1.0);
		timber.tint *= (1.0 + (look.b - 0.5) * vec3(1.25, 1.15, 1.0)) * mix(0.68, 1.08, look.a);
		grain = vec3(0.7 + look.g * 0.25, 0.0, look.r);
	} else if (metal > 0.05) {
		grain = map_around(metal_map, deep * 0.5, weights);
	} else if (UV.y > 0.93) {
		grain = map_around(cloth_map, place * 1.6, weights);
		grain.b = 0.5; // The old painted weave gives way to real threads.
		vec3 sides = max(weights - 0.06, vec3(0.0));
		weave = weave_around(1, 1.6, place, dFdx(place), dFdy(place), sides / (sides.x + sides.y + sides.z));
		float edge = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
		timber.tint *= max(1.0 + (weave.shade - 0.5) * 1.3, 0.0) * (1.0 + 0.35 * edge * edge); // Loose hairs are lighter at the edges.
	} else if (UV.y < 0.89) {
		// Wood of any other shape: the same grain, from three sides.
		vec3 at = place / TIMBER_WIDTH;
		vec4 look = texture(surfaces, vec3(at.zy, TIMBER)) * weights.x + texture(surfaces, vec3(at.xz, TIMBER)) * weights.y + texture(surfaces, vec3(at.xy, TIMBER)) * weights.z;
		timber.tint *= (1.0 + (look.b - 0.5) * vec3(1.25, 1.15, 1.0)) * mix(0.68, 1.08, look.a);
		grain = vec3(0.7 + look.g * 0.25, 0.0, look.r);
	} else {
		grain = map_around(wood_map, place * 0.9, weights);
	}
	float is_metal = step(0.05, metal);
	float rust = smoothstep(0.3, 0.8, blotches * 0.45 + streaks * 0.37 + grain.g * 0.18 + (rust_amount - 0.5) * 0.4) * is_metal;
	float worn = smoothstep(0.42, 0.3, grain.r) * (1.0 - rust) * is_metal;

	vec3 color = COLOR.rgb * (0.95 + strokes * 0.7);
	color = mix(color, mix(rust_dark, rust_light, strokes * 0.6 + blotches * 0.4), rust * 0.75);
	color = mix(color, vec3(0.42, 0.41, 0.4), worn * 0.45);
	color *= 1.0 - grain.g * 0.22 * (1.0 - is_metal);
	// Mud and soot gather low down.
	color *= mix(0.65, 1.0, smoothstep(-0.2, 1.3, place.y + strokes * 0.5));
	color *= timber.tint * (1.0 - hollow * 0.42);
	color *= 1.0 - wetness * 0.35;

	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float settled = snow_cover * smoothstep(0.35, 0.8, up + (blotches - 0.5) * 0.5);
	ALBEDO = mix(color, SNOW_COLOR, settled);
	METALLIC = metal * mix(0.5, 0.05, rust) * (1.0 - settled);
	ROUGHNESS = clamp(mix(grain.r, max(grain.r, 0.86), max(rust, settled)) - wetness * 0.3 * max(up, 0.0), 0.26, 1.0);
	SPECULAR = 0.4;

	// Dents and flaking paint, from how the height changes between neighboring pixels.
	float height = (grain.b + rust * 0.25) * bumps * (1.0 - smoothstep(6.0, 22.0, away));
	vec3 across = dFdx(VERTEX);
	vec3 along = dFdy(VERTEX);
	vec3 one = cross(along, NORMAL);
	vec3 two = cross(NORMAL, across);
	float size = dot(across, one);
	vec3 tilt = sign(size) * (dFdx(height) * one + dFdy(height) * two);
	NORMAL = normalize(abs(size) * NORMAL - clamp(tilt, vec3(-abs(size)), vec3(abs(size))));
	NORMAL = normalize(NORMAL + timber.lean + (moves ? vec3(0.0) : (VIEW_MATRIX * vec4(weave.lean * 0.7, 0.0)).xyz));
}
