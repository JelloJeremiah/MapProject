shader_type spatial;
render_mode cull_disabled;
// Guns, drawn like the metal characters wear. Color and shine come from the corners of the model
// (art/characters/jericho/gun/export_game.py), so there are no pictures. The scarf's end hangs down whichever way the gun points.

#define METAL
#define VERTEX_PAINT

uniform float hangs = 0.0; // 1 for the strip of cloth.
const vec3 KNOT = vec3(0.0, -0.108, 0.135); // Where the strip is tied.

mat3 hang(vec3 at, mat3 model, float time) {
	if (hangs <= 0.0) {
		return mat3(1.0);
	}
	float along = length(at - KNOT);
	vec3 down = normalize(transpose(model) * vec3(0.0, -1.0, 0.0));
	down = normalize(down + vec3(0.10 * sin(time * 1.7 - along * 14.0), 0.0, 0.08 * sin(time * 1.3 + 1.0 - along * 11.0)) * hangs);
	// The shortest turn from hanging under a level gun to hanging under this one, growing along the first few centimetres.
	vec3 axis = cross(vec3(0.0, -1.0, 0.0), down);
	float angle = atan(length(axis), -down.y) * smoothstep(0.012, 0.075, along);
	axis = length(axis) < 0.0001 ? vec3(1.0, 0.0, 0.0) : normalize(axis);
	float c = cos(angle);
	float s = sin(angle);
	mat3 across = mat3(vec3(0.0, axis.z, -axis.y), vec3(-axis.z, 0.0, axis.x), vec3(axis.y, -axis.x, 0.0));
	return mat3(1.0) + across * s + across * across * (1.0 - c);
}

#include "res://shaders/gun_build.gdshaderinc"
#include "res://shaders/ink_surface.gdshaderinc"
