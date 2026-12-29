// Woven cloth, shared by maps and characters: threads that go over and under each other, and light that runs along them.
// Light shines across a thread and not along it, so woven cloth has soft bands of shine where stone would have a spot,
// and loose hairs catch the light at the edges. The weaves are made by tools/material_kit/make_fabrics.py.
// A shader sets `cloth`, `warp_way` and `weft_way` in fragment() and adds cloth_shine() in light().

#include "res://shaders/picture_ways.gdshaderinc"

uniform sampler2DArray fabrics : repeat_enable, filter_linear_mipmap_anisotropic; // Lean, light and dark, which thread is on top.

varying vec4 cloth; // Shine, how narrow it is, soft hairs, and how much of the upright thread shows. All 0: not cloth.
varying vec3 warp_way; // Which way the upright and the lying threads run, as seen by the camera.
varying vec3 weft_way;

// In the order of PaintKit.Fabric: linen, canvas, twill, wool, knit, satin.
const float FABRIC_WIDTH[6] = {0.26, 0.32, 0.22, 0.30, 0.26, 0.15}; // Metres before each repeats.
const float FABRIC_SHINE[6] = {0.10, 0.06, 0.12, 0.02, 0.04, 0.60};
const float FABRIC_TIGHT[6] = {14.0, 10.0, 18.0, 6.0, 8.0, 34.0};
const float FABRIC_FUZZ[6] = {0.10, 0.08, 0.10, 0.45, 0.32, 0.06};
const float FABRIC_STREAKS[6] = {0.7, 0.45, 0.3, 0.3, 0.2, 0.12}; // How much broad, uneven thread shows from afar.

vec4 cloth_of(int kind, float upright) {
	return vec4(FABRIC_SHINE[kind], FABRIC_TIGHT[kind], FABRIC_FUZZ[kind], upright);
}

struct Weave {
	vec3 lean; // How far threads lean, in the directions `at` is measured in.
	float shade; // 0.5 leaves the color as it is.
	float upright;
	vec3 warp;
	vec3 weft;
};

// Wraps a weave around anything from three sides, skipping the sides that do not show.
Weave weave_around(int kind, float scale, vec3 at, vec3 along, vec3 down, vec3 sides) {
	float size = 1.0 / (FABRIC_WIDTH[kind] * scale);
	at *= size;
	along *= size;
	down *= size;
	vec3 lean = vec3(0.0);
	vec2 look = vec2(0.0);
	float layer = float(kind);
	if (sides.x > 0.0) {
		vec4 seen = textureGrad(fabrics, vec3(at.zy, layer), along.zy, down.zy);
		lean += vec3(0.0, seen.g * 2.0 - 1.0, seen.r * 2.0 - 1.0) * sides.x;
		look += seen.ba * sides.x;
	}
	if (sides.y > 0.0) {
		vec4 seen = textureGrad(fabrics, vec3(at.xz, layer), along.xz, down.xz);
		lean += vec3(seen.r * 2.0 - 1.0, 0.0, seen.g * 2.0 - 1.0) * sides.y;
		look += seen.ba * sides.y;
	}
	if (sides.z > 0.0) {
		vec4 seen = textureGrad(fabrics, vec3(at.xy, layer), along.xy, down.xy);
		lean += vec3(seen.r * 2.0 - 1.0, seen.g * 2.0 - 1.0, 0.0) * sides.z;
		look += seen.ba * sides.z;
	}
	bool flat_side = sides.y >= max(sides.x, sides.z);
	return Weave(lean, look.x, look.y, flat_side ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0),
			!flat_side && sides.x > sides.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
}

float across_thread(vec3 thread, vec3 halfway, float tight) {
	float along = dot(thread, halfway);
	return pow(max(1.0 - along * along, 0.0), tight);
}

// What cloth sends back besides its plain color: x is shine along the threads, y the glow of soft hairs at the edges.
vec2 cloth_shine(vec3 outward, vec3 light, vec3 view) {
	vec3 halfway = normalize(light + view);
	float facing = dot(outward, light);
	float shine = mix(across_thread(weft_way, halfway, cloth.y), across_thread(warp_way, halfway, cloth.y), cloth.w);
	// Threads lie flat, so shine also needs the cloth itself to face the right way.
	shine *= cloth.x * pow(max(dot(outward, halfway), 0.0), 3.0) * smoothstep(-0.05, 0.35, facing);
	float edge = 1.0 - clamp(dot(outward, view), 0.0, 1.0);
	return vec2(shine, cloth.z * edge * edge * smoothstep(-0.4, 0.6, facing));
}
