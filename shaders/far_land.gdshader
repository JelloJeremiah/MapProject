shader_type spatial;
render_mode cull_disabled;
// The land around a map. Nothing is painted by hand: rock, scree, snow, meadow, forest floor, rivers and fields all follow
// from how high, steep, sheltered and damp a place is.
// ROUGHNESS 0 tells the outline pass to leave it alone.

#include "res://shaders/graphic_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/graphic_meadow.gdshaderinc"
#include "res://shaders/painted_fields.gdshaderinc"
#include "res://shaders/far_air.gdshaderinc"

uniform vec3 rock_color : source_color = vec3(0.45, 0.42, 0.45);
uniform vec3 snow_color : source_color = vec3(0.85, 0.85, 0.9);
uniform vec3 grass_color : source_color = vec3(0.4, 0.6, 0.3);
uniform vec3 high_color : source_color = vec3(0.6, 0.6, 0.35); // Meadows above the forests, and thin soil.
uniform vec3 pine_color : source_color = vec3(0.2, 0.4, 0.3);
uniform vec3 soil_color : source_color = vec3(0.6, 0.5, 0.35);
uniform vec3 water_color : source_color = vec3(0.3, 0.5, 0.6);
uniform sampler2DArray crag_form : repeat_enable, filter_linear_mipmap_anisotropic; // The same broken rock as cliffs nearby (cliff.gdshaderinc).
uniform sampler2DArray crag_lean : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int crag_kind = 0;
uniform float crag_dip = 0.17;
uniform vec2 towns[4];
uniform bool mirrored = false; // The copy that a lake reflects: its lake beds sink out of the way.

varying vec3 world_position;
varying float mountain_sun;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = height_there(place.xz);
	VERTEX.y = base + height - (mirrored && height < 0.0 ? 900.0 : 0.0);
	world_position = vec3(place.x, height, place.z);
	mountain_sun = open_to_sun(place.xz, 4.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

// The lean of noise, for bumps finer than the land itself.
vec2 lean(vec2 at, float size) {
	const float STEP = 0.004;
	float here = texture(noise, at * size).r;
	return vec2(texture(noise, at * size + vec2(STEP, 0.0)).r - here, texture(noise, at * size + vec2(0.0, STEP)).r - here) / STEP;
}

// A mountainside broken like rock up close, only as large as houses. `wide` is how many metres one picture covers.
// xy is the lean toward east and south, z how open the spot is and w its own tone.
vec4 broken_at(vec3 place, vec2 sides, float wide) {
	vec4 found = vec4(0.0);
	sides = max(sides - 0.2, vec2(0.0)); // Mostly one side counts, and the other is not even looked up.
	sides /= sides.x + sides.y;
	for (int side = 0; side < 2; side++) {
		if (sides[side] > 0.0) {
			vec2 on = vec2(side == 0 ? place.z : place.x, place.y);
			on.y += on.x * crag_dip;
			vec3 spot = vec3(on / vec2(wide, wide * 0.5) + float(side) * 0.37, float(crag_kind));
			vec4 form = texture(crag_form, spot);
			vec2 lean_here = texture(crag_lean, spot).rg * 2.0 - 1.0;
			found += sides[side] * vec4(side == 0 ? vec2(0.0, -lean_here.x) : vec2(-lean_here.x, 0.0), form.b * mix(0.7, 1.0, form.a) - lean_here.y * 0.25, form.g);
		}
	}
	return found;
}

// Gullies and ribs run straight down a steep side. z above 0 is a rib, and xy is how its flanks lean.
vec3 gullies_at(vec3 place, vec2 sides, float wander) {
	vec3 found = vec3(0.0);
	for (int side = 0; side < 2; side++) {
		if (sides[side] <= 0.0) {
			continue;
		}
		float on = (side == 0 ? place.z : place.x) + wander * 60.0;
		float next = on + 9.0;
		float large = texture(noise, vec2(on * 0.0030, place.y * 0.0006 + float(side) * 0.5)).r - 0.5;
		float small = texture(noise, vec2(on * 0.0105, place.y * 0.0017 + float(side) * 0.3)).r - 0.5;
		float large_next = texture(noise, vec2(next * 0.0030, place.y * 0.0006 + float(side) * 0.5)).r - 0.5;
		float small_next = texture(noise, vec2(next * 0.0105, place.y * 0.0017 + float(side) * 0.3)).r - 0.5;
		float falls = (large + small * 0.5 - large_next - small_next * 0.5) * 6.5;
		found += sides[side] * vec3(side == 0 ? vec2(0.0, falls) : vec2(falls, 0.0), large + small * 0.5);
	}
	return found;
}

void fragment() {
	vec2 at = world_position.xz;
	vec2 there = picture_at(at);
	float height = world_position.y;
	vec4 land = texture(ground, there);
	vec4 grown = texture(growth, there);
	vec2 tilt = turned_back(land.xy * 2.0 - 1.0);
	float away = length(VERTEX);
	float wide = texture(noise, at * 0.0011).r - 0.5;
	float fine = texture(noise, at * 0.0052 + 0.3).r - 0.5;
	float small = texture(noise, at * 0.021 + 0.7).r - 0.5;
	float hollow = land.z * 2.0 - 1.0;
	float upness = sqrt(max(1.0 - dot(tilt, tilt), 0.02));

	// On steep land, the shape of the rock itself: ribs and gullies, walls and ledges.
	float steep = smoothstep(0.90, 0.76, upness);
	vec3 gully = vec3(0.0);
	vec4 broken = vec4(0.0, 0.0, 0.5, 0.5);
	if (steep > 0.0) {
		vec2 sides = pow(abs(tilt), vec2(3.0)) + 0.0001;
		sides /= sides.x + sides.y;
		sides = max(sides - 0.1, vec2(0.0));
		sides /= sides.x + sides.y;
		gully = gullies_at(world_position, sides, fine) * steep;
		vec4 walls = broken_at(world_position, sides, 1250.0);
		float close = 1.0 - smoothstep(2200.0, 3000.0, away);
		if (close > 0.0) {
			walls = mix(walls, broken_at(world_position, sides, 390.0), 0.32 * close);
		}
		broken = mix(broken, walls, steep);
	}
	float rib = gully.z;
	float ledge = broken.z - 0.5;

	// Rock shows where soil cannot hold. High up, soil is thinner.
	float bare = smoothstep(0.80, 0.70, upness + fine * 0.16 + small * 0.08 + hollow * 0.05 - rib * 0.22 + ledge * 0.05 - smoothstep(250.0, 700.0, height) * 0.09);
	// Gullies carry loose stone down below the walls.
	float scree = smoothstep(0.05, 0.4, hollow + fine * 0.5 - rib * 1.6) * smoothstep(0.95, 0.86, upness) * smoothstep(120.0, 330.0, height) * (1.0 - bare * 0.6);
	// Snow lies above its line, slides off steep rock and stays longest in hollows.
	float white = smoothstep(-25.0, 45.0, height - snowline + wide * 190.0 + fine * 130.0 + hollow * 170.0 - smoothstep(0.78, 0.55, upness) * 330.0 - rib * 420.0 + ledge * 330.0 * bare); // It is caught in cracks and on ledges.
	white = max(white, snow_cover * smoothstep(0.45, 0.7, upness + fine * 0.2));

	// Bumps finer than the land: strong on rock, faint on meadows, and gone before they could shimmer.
	float near_enough = 1.0 - smoothstep(2200.0, 4500.0, away);
	vec2 rough = lean(at, 0.0052) * 0.05 + lean(at, 0.021) * 0.035 * near_enough;
	tilt += (broken.xy * 0.75 + clamp(gully.xy, vec2(-0.7), vec2(0.7))) * bare * (1.0 - white * 0.4);
	tilt += rough * mix(0.08, 1.0, bare) * (1.0 - white * 0.6);
	vec3 normal = normalize(vec3(tilt.x, upness, tilt.y));

	vec3 meadow = grass_color * far_meadow_tone(noise, at) * (1.0 + small * 0.12 * near_enough);
	float open = painted_fields * (1.0 - bare) * (1.0 - white);
	if (open > 0.0) { // The same painted grass as on the map itself, so there is no line between the two.
		vec3 spot = vec3(at.x, base + height, at.y);
		vec3 ray = normalize(spot - CAMERA_POSITION_WORLD);
		vec3 drawn = field_tone(at, ray, normal, away, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), 0.3);
		meadow *= mix(vec3(1.0), drawn, open * (1.0 - smoothstep(1400.0, 3200.0, away)));
	}
	meadow = mix(meadow, high_color * (1.0 + fine * 0.3), smoothstep(200.0, 480.0, height + fine * 160.0) * 0.75);
	// Layers in the rock, bent and broken, and washes of warm and cool.
	float layers = texture(noise, vec2(0.13, (height + wide * 210.0 + fine * 50.0) * 0.0105)).r - 0.5;
	vec3 stone = rock_color * (1.0 + layers * 0.75 + small * 0.2) * (1.0 + wide * vec3(0.25, 0.1, -0.1));
	stone *= 1.0 + (broken.w - 0.5) * vec3(0.75, 0.62, 0.48);
	stone *= mix(vec3(0.56, 0.57, 0.68), vec3(1.22, 1.18, 1.12), smoothstep(0.22, 0.72, broken.z + rib * 0.5));
	vec3 color = mix(meadow, mix(stone, rock_color, 0.4) * 1.18, scree * 0.8);
	color = mix(color, stone, bare);

	// Fields around towns: strips that follow their own direction in each piece of land.
	for (int town = 0; town < 4; town++) {
		float from_town = distance(at, towns[town]) + fine * 160.0;
		if (from_town < 420.0) {
			vec2 piece = floor((at + fine * 14.0) / 92.0);
			float chance = fract(sin(dot(piece, vec2(127.1, 311.7))) * 43758.5);
			vec2 row = vec2(cos(chance * 6.3), sin(chance * 6.3));
			float strip = fract(sin(floor(dot(at, row) / 23.0) * 91.7 + chance * 40.0) * 4375.5);
			vec3 crop = mix(mix(meadow * 1.12, soil_color, step(0.55, strip)), soil_color * vec3(1.2, 1.12, 0.75), step(0.8, strip));
			color = mix(color, crop, smoothstep(420.0, 330.0, from_town) * smoothstep(0.95, 0.985, upness) * smoothstep(2.0, 5.0, height) * 0.8);
		}
	}
	// Below trees the ground is as dark as the forest, so nothing shines through between them. Where trees no longer stand, it is the forest.
	float wood = smoothstep(0.3, 0.6, grown.r + small * 0.35);
	vec3 crowns = pine_color * (0.78 + small * 0.9 + fine * 0.35);
	color = mix(color, crowns, wood * (1.0 - white * 0.7));
	color = mix(color, snow_color, white);
	// Shores of gravel, then the river.
	float bank = smoothstep(0.1, 0.35, land.a) + smoothstep(3.2, 0.6, height) * smoothstep(-0.4, 0.4, height);
	color = mix(color, soil_color * 1.1, clamp(bank, 0.0, 1.0) * 0.6 * (1.0 - white));
	float river = smoothstep(0.35, 0.6, land.a);
	color = mix(color, water_color, river);

	ALBEDO = color * mix(vec3(0.86, 0.95, 1.02), vec3(1.0), white * 0.6);
	middle_tone = color * 0.82;
	bright_tone = color * vec3(1.14, 1.08, 0.98);
	normal = normalize(mix(normalize(vec3(normal.x * 1.3, normal.y, normal.z * 1.3)), vec3(0.0, 1.0, 0.0), river));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	form_normal = NORMAL;
	tone_nudge = (fine * 0.14 + small * 0.1) * mix(0.25, 1.0, max(bare, wood));
	cloud_shade = mountain_sun * mix(1.0, cloud_shadow_at(noise, at * 0.22, TIME * 0.35), 0.8);
	AO = clamp(1.0 - hollow * 0.55, 0.35, 1.0);
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	FOG = veil(at, height, CAMERA_POSITION_WORLD);
}
