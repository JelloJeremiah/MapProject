shader_type spatial;
render_mode cull_disabled;
// Trees of the far land, one by one or a patch at a time.
// COLOR: a number of its own for each tree, height from foot to tip, 1 for broad leaves.
// INSTANCE_CUSTOM: a number of its own for each patch, how near the treeline, how deep in the forest, broad leaves.
// ROUGHNESS 0 tells the outline pass to leave them alone.

#include "res://shaders/graphic_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/far_air.gdshaderinc"

uniform vec3 pine_color : source_color = vec3(0.2, 0.4, 0.3);
uniform vec3 leaf_color : source_color = vec3(0.4, 0.6, 0.3);
uniform vec3 autumn_color : source_color = vec3(0.8, 0.5, 0.2);
uniform vec3 snow_color : source_color = vec3(0.85, 0.85, 0.9);
uniform bool is_patch = false;

varying vec3 world_position;
varying float mountain_sun;
varying vec3 dye;
varying vec3 facing;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (is_patch) {
		// Every tree of a patch stands on the ground below it, not on one flat plate.
		float own = place.y - root.y;
		vec2 foot = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xz;
		place.y = base + height_there(foot) + own - 0.5;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
	}
	world_position = place - vec3(0.0, base, 0.0);
	mountain_sun = open_to_sun(world_position + vec3(0.0, 6.0, 0.0));
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float own_tone = fract(COLOR.r + INSTANCE_CUSTOM.r * 7.3);
	// Woods change color slowly over the land, and a little from tree to tree.
	float drift = textureLod(noise, root.xz * 0.0019, 0.0).r;
	vec3 needles = pine_color * mix(0.86, 1.18, own_tone) * mix(vec3(0.95, 1.0, 1.08), vec3(1.12, 1.06, 0.86), smoothstep(0.4, 0.62, drift));
	vec3 leaves = mix(leaf_color, autumn_color, step(0.91, own_tone) * step(0.48, drift)) * mix(0.8, 1.08, own_tone);
	dye = mix(needles, leaves, COLOR.b);
}

void fragment() {
	float white = snow_cover * smoothstep(0.1, 0.5, facing.y + COLOR.g * 0.4 - 0.2);
	white = max(white, smoothstep(snowline * 0.72, snowline, world_position.y) * smoothstep(0.4, 0.8, COLOR.g) * 0.7);
	vec3 color = mix(dye, snow_color, white);
	// Darker toward the foot, where trees stand close.
	float open_air = mix(0.45, 1.0, smoothstep(0.05, 0.75, COLOR.g));
	ALBEDO = color * vec3(0.8, 0.95, 1.0) * open_air;
	middle_tone = color * 0.85 * open_air;
	bright_tone = color * vec3(1.35, 1.25, 0.95);
	// The lie of the land counts too, so a wooded slope as a whole is sunny or shaded.
	vec2 tilt = turned_back(textureLod(ground, picture_at(world_position.xz), 1.0).xy * 2.0 - 1.0);
	vec3 slope = vec3(tilt.x, sqrt(max(1.0 - dot(tilt, tilt), 0.02)), tilt.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(facing * 0.75 + slope * 0.9), 0.0)).xyz);
	form_normal = NORMAL;
	tone_nudge = (COLOR.r - 0.5) * 0.2;
	cloud_shade = mountain_sun * mix(1.0, cloud_shadow_at(noise, world_position.xz * 0.22, TIME * 0.35), 0.8);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	FOG = veil(world_position.xz, world_position.y, CAMERA_POSITION_WORLD);
}
