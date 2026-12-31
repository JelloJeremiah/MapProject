// Leaves of the graphic trees: clear balls of foliage, each with its own light and shade, edged with single leaves.
// Every leaf is a small flat shape that turns to the camera, and takes one tone as a whole. Nothing is see-through.
// CUSTOM0 is the middle of the leaf's clump and its size. UV2 is where this corner sits around the leaf's middle.
// UV.x is 1 on petals and 2 on the golden heart of a flower (GraphicPlants).
// With CUT_LEAVES, UV is the place in art/leaves.png, below 0 on solid parts, and petals and hearts are 3 and 4.
// COLOR: a random number, how light the clump is, how closed in the spot is, another random number.
// ROUGHNESS 0 tells the outline pass to leave these alone.

#include "res://shaders/graphic_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"
#ifdef CUTAWAY
#include "res://shaders/cutaway.gdshaderinc"
#endif

global uniform float wind_strength;
global uniform vec4 grass_press; // Where feet last touched the ground, and how hard they press.

uniform vec3 bright_color : source_color = vec3(0.62, 0.78, 0.25);
uniform vec3 middle_color : source_color = vec3(0.33, 0.58, 0.22);
uniform vec3 shade_color : source_color = vec3(0.13, 0.4, 0.33);
uniform vec3 deep_color : source_color = vec3(0.07, 0.27, 0.28);
uniform vec4 crown = vec4(0.0, 5.0, 0.0, 3.0); // Middle of the whole crown, and half its height.
uniform vec3 blossom_color : source_color = vec3(1.0, 0.95, 0.85);
uniform float give = 0.0; // Small plants bend away from feet and in gusts: how easily. 0 for trees.
uniform vec4 thins = vec4(0.0); // Undergrowth thins out with distance, see THIN_SMALL in map_undergrowth.gd. 0 for trees.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

#ifdef CUT_LEAVES
uniform sampler2D sprays : repeat_disable, filter_linear_mipmap_anisotropic; // Made by tools/material_kit/make_leaves.py.
#endif

varying vec3 world_position;
varying float upward;
varying float high; // From the foot of the crown, 0, to its top, 1.

// The share of plants still standing this far away. The same sum as `_standing` in map_undergrowth.gd.
float standing(float away) {
	float left = mix(1.0, thins.z, smoothstep(thins.x, thins.y, away));
	return thins.w > 0.0 ? left * (1.0 - smoothstep(thins.w * 0.7, thins.w, away)) : left;
}

void vertex() {
	float grown = 1.0;
	if (thins.y > 0.0) {
		// Plants shrink into the ground one by one, and those left grow a little to fill the gaps. Measured from the
		// viewer, also while drawing shadows.
		float left = standing(distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
		grown = smoothstep(0.0, 0.08, left * 1.08 - INSTANCE_CUSTOM.r) * min(inversesqrt(max(left, 0.1)), 1.4);
	}
	vec3 middle = CUSTOM0.xyz * grown;
	float size = CUSTOM0.w * grown;
	vec3 clump = (MODEL_MATRIX * vec4(middle, 1.0)).xyz;
	// A whole clump rocks slowly as one; its leaves flutter a little on top.
	float rock = sin(TIME * 0.8 + clump.x * 0.5 + clump.z * 0.4) * 0.07 + sin(TIME * 1.7 + clump.y * 1.3 + clump.x) * 0.025;
	float flutter = sin(TIME * 4.0 + COLOR.a * 40.0) * 0.018 * step(0.0001, dot(UV2, UV2));
	vec3 moved = VERTEX * grown - middle;
	// A clump the camera is inside of folds away, so it never blocks the view.
	float open = smoothstep(size * 1.05, size * 1.7, distance(clump, CAMERA_POSITION_WORLD) / length(MODEL_MATRIX[1].xyz));
	moved *= open;
	vec4 place = MODEL_MATRIX * vec4(middle + moved, 1.0);
	place.xyz += vec3(rock + flutter, flutter, rock * 0.6 - flutter) * wind_strength;
	// The gust that rolls through the grass pushes the crown too, more at the top.
	vec2 wind = wind_at(noise, clump.xz, TIME);
	place.xz += GUST_WAY * (wind.x * 0.13 + (wind.y - 0.5) * 0.05) * clamp(middle.y / crown.y, 0.3, 1.5) * wind_strength;
	if (give > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		float tall = max(place.y - root.y, 0.0);
		vec2 away = root.xz - grass_press.xz;
		float near = (1.0 - smoothstep(0.3, 1.1, length(away))) * (1.0 - smoothstep(0.6, 1.4, abs(root.y - grass_press.y)));
		vec2 lean = (normalize(away + vec2(0.001)) * near * grass_press.w * 0.8 + GUST_WAY * (wind.x * 0.35 + (wind.y - 0.5) * 0.3) * wind_strength) * give;
		place.xz += lean * tall;
		place.y -= dot(lean, lean) * tall * 0.4;
	}
	world_position = place.xyz;
	vec4 seen = VIEW_MATRIX * place;
	seen.xy += UV2 * grown * open * length(MODEL_MATRIX[1].xyz);
	// Light falls on the crown as one big shape first, and on each clump second. Clumps lit only by
	// themselves look like a row of targets.
	vec3 from_crown = (middle + moved) / max(grown, 0.01) - crown.xyz;
	vec3 form = normalize(normalize(NORMAL) * 0.6 + normalize(from_crown + vec3(0.0, 0.001, 0.0)) * 0.55);
	high = clamp(from_crown.y / crown.w * 0.5 + 0.5, 0.0, 1.0);
	upward = normalize(MODEL_NORMAL_MATRIX * form).y;
	form_normal = MODELVIEW_NORMAL_MATRIX * form;
	// Godot turns VERTEX by MODELVIEW_MATRIX afterward.
	VERTEX = (inverse(MODELVIEW_MATRIX) * seen).xyz;
}

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && is_cut_away(world_position, CAMERA_POSITION_WORLD, FRAGCOORD.xy, false)) {
		discard;
	}
#endif
	float luck = COLOR.r - 0.5;
	float detail = 1.0; // Veins and the shaded half of each leaf.
	float twig = 0.0;
	float flower = UV.x;
#ifdef CUT_LEAVES
	flower = UV.x - 2.0;
	if (UV.x >= 0.0 && UV.x < 2.0) {
		vec3 drawn = texture(sprays, UV).rgb;
		// The picture holds distances, so edges stay clean at any size. Far off leaves grow a little, or crowns would thin out.
		float edge = mix(0.5, 0.36, smoothstep(10.0, 45.0, -VERTEX.z));
		ALPHA = clamp((drawn.r - edge) / max(fwidth(drawn.r), 0.02) + 0.5, 0.0, 1.0);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		ALPHA_ANTIALIASING_EDGE = 0.3;
		ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(sprays, 0));
		luck = luck * 0.45 + (drawn.g - 0.5) * 0.75; // Every leaf has a tone of its own.
		detail = mix(0.84, 1.0, smoothstep(0.32, 0.46, drawn.b)) + smoothstep(0.6, 0.8, drawn.b) * 0.16;
		twig = smoothstep(0.27, 0.22, drawn.b);
	}
#endif
	float clump_tone = COLOR.g - 0.5;
	// Shade is light from the sky: most on top of the crown, least underneath and between clumps.
	float sky = (upward * 0.5 + 0.5) * 0.5 + COLOR.b * 0.3 + high * 0.2 + luck * 0.2;
	float open_air = smoothstep(0.35, 0.85, sky);
	vec3 dye = vec3(1.0 + clump_tone * 0.22, 1.0 + clump_tone * 0.1, 1.0 - clump_tone * 0.12) * (1.0 + luck * 0.07) * detail;
	dye = mix(dye, vec3(0.95, 0.55, 0.45), twig);
	vec3 middle_dye = middle_color;
	vec3 bright_dye = bright_color;
	vec3 shade_dye = mix(deep_color, shade_color, open_air);
	if (flower > 0.5) {
		vec3 petal = flower > 1.5 ? vec3(0.95, 0.62, 0.12) : blossom_color;
		middle_dye = petal * 0.8;
		bright_dye = petal;
		shade_dye = petal * vec3(0.85, 0.85, 0.95);
	}
	float snowy = snow_cover * smoothstep(0.0, 0.25, upward + luck * 0.5);
	float soaked = 1.0 - wetness * 0.25;
	middle_tone = mix(middle_dye * dye * soaked, SNOW_COLOR * 0.9, snowy);
	bright_tone = mix(bright_dye * dye * soaked, SNOW_COLOR, snowy);
	ALBEDO = mix(shade_dye * dye * soaked, SNOW_COLOR, snowy * 0.85);
	float contact;
	vec3 bounce;
	nearby_at(world_position, normalize((INV_VIEW_MATRIX * vec4(form_normal, 0.0)).xyz), contact, bounce);
	EMISSION = middle_color * bounce;
	NORMAL = normalize(form_normal);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	AO = mix(0.42, 1.0, open_air);
	AO_LIGHT_AFFECT = 0.0;
	tone_nudge = luck * 0.3 - (1.0 - COLOR.b) * 0.35;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
