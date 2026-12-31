#ifndef WEAR_INCLUDED
#define WEAR_INCLUDED
// What years do to the foot of a building and to the ground around it. MapWear works out where; this says how it looks.
// Include it after nearby.gdshaderinc, which knows the ground's height and color.

global uniform sampler2D wear_map : repeat_disable, filter_linear; // How near a wall is, damp, trodden, stained with oil or soot.
global uniform float wear_amount; // `ground_wear` of the map. 0 is none.

const float WALL_REACH = 1.6; // Metres, as REACH in map_wear.gd.

// Changes the color and roughness of a surface. Returns how much it gleams.
float wear_on(sampler2D noise_picture, vec3 place, vec3 normal, float moss_here, inout vec3 color, inout float rough) {
	if (wear_amount <= 0.0 || nearby_area.z <= 0.0) {
		return 0.0;
	}
	// Asked a little in front of a wall, so its outside and inside get different answers.
	vec2 uv = (place.xz + normal.xz * 0.3 - nearby_area.xy) * nearby_area.zw;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 0.0;
	}
	vec4 wear = textureLod(wear_map, uv, 0.0);
	if (max(max(wear.r, wear.g), max(wear.b, wear.a)) < 0.02) {
		return 0.0;
	}
	vec3 land_here = textureLod(land_map, uv, 0.0).rgb; // Below grass the soil is brown all the same.
	vec3 soil = mix(land_here, dot(land_here, vec3(0.3, 0.5, 0.2)) * vec3(1.32, 0.98, 0.70), 0.75) * 0.46;
	float above = place.y - textureLod(land_map, uv, 0.0).a;
	float broad = texture(noise_picture, place.xz * 0.19 + place.y * 0.07).r - 0.5;
	float mid = texture(noise_picture, place.xz * 0.83 + place.y * 0.31).r - 0.5;
	float grit = texture(noise_picture, vec2(place.x + place.z * 0.7, place.z - place.x * 0.3 + place.y) * 3.1).r - 0.5;
	float gleam = 0.0;
	float level = smoothstep(0.55, 0.8, normal.y);
	if (level > 0.0 && above < 0.8) {
		float here = level * min(wear_amount, 1.5);
		// Dust and soil that gathered against the wall.
		float away = (1.0 - wear.r) * WALL_REACH;
		float gathered = (1.0 - smoothstep(0.10, 0.62, away + mid * 0.5 + broad * 0.3)) * step(0.02, wear.r) * (1.0 - wear.b * 0.8);
		color = mix(color, soil * (1.0 + grit * 0.8), gathered * 0.62 * min(here, 1.0));
		// A line under the eaves where drops wash the fine soil out and leave the gravel.
		float line = (1.0 - smoothstep(0.05, 0.17, abs(away - 0.72 - broad * 0.25))) * (0.35 + wear.g) * (1.0 - wear.b);
		color *= 1.0 + (grit * 2.2 - 0.12) * line * here;
		// Trodden ground is packed, paler and even.
		float packed = smoothstep(0.15, 0.7, wear.b + mid * 0.4 + broad * 0.3);
		color = mix(color, soil * 1.75 * (1.0 + grit * 0.25), packed * 0.42 * min(here, 1.0));
		// Damp ground is dark, and holds a little water in its hollows.
		float mud = smoothstep(0.22, 0.62, wear.g + mid * 0.5 + broad * 0.3) * min(here, 1.0);
		color = mix(color, color * color * 0.4 + color * 0.42, mud);
		float pool = smoothstep(0.80, 0.98, wear.g + broad * 0.7 + mid * 0.3) * min(here, 1.0);
		color *= 1.0 - pool * 0.35;
		rough = mix(rough, 0.42, mud * 0.7);
		color = mix(color, vec3(0.055, 0.085, 0.022), smoothstep(0.02, 0.25, mid + broad * 0.6) * mud * (1.0 - pool) * (1.0 - packed) * moss_here * 0.6);
		// Oil soaks in, in blotches with a ring of drops around them.
		float oil = max(smoothstep(0.42, 0.56, wear.a + broad * 0.9 + mid * 0.45), smoothstep(0.30, 0.36, grit + wear.a * 0.12) * step(0.12, wear.a) * 0.8) * here;
		color = mix(color, vec3(0.022, 0.019, 0.017), clamp(oil * 0.72, 0.0, 0.85));
		rough = mix(rough, 0.34, clamp(oil, 0.0, 1.0));
		gleam = max(pool * 0.6, oil * 0.25);
	}
	float side = 1.0 - smoothstep(0.35, 0.6, abs(normal.y));
	if (side > 0.0 && above > -0.8 && above < 4.0) {
		float along = place.x * 0.83 + place.z * 0.71;
		float ragged = (texture(noise_picture, vec2(along * 0.55, place.y * 0.12)).r - 0.5) * 0.9 + (texture(noise_picture, vec2(along * 2.3, place.y * 0.5)).r - 0.5) * 0.4;
		float outside = smoothstep(0.45, 0.75, wear.r) * side * min(wear_amount, 1.5);
		// Rain throws soil against the foot of the wall. It dries there and stays.
		float splash = 1.0 - smoothstep(0.12, 0.95 + wear.g * 0.4, above + ragged * 0.75);
		color = mix(color, soil * (1.15 + grit * 0.5), clamp(splash * outside * 0.85, 0.0, 0.85));
		// Water climbs in the wall where the ground never dries, and leaves a pale line of salt where it stops.
		float climbs = 0.25 + wear.g * 1.5;
		float damp = (1.0 - smoothstep(climbs - 0.12, climbs + 0.05, above + ragged * 0.6)) * smoothstep(0.15, 0.45, wear.g) * outside;
		float salt = (1.0 - smoothstep(0.02, 0.09, abs(above + ragged * 0.6 - climbs - 0.03))) * smoothstep(0.15, 0.45, wear.g) * outside;
		color *= mix(vec3(1.0), vec3(0.60, 0.61, 0.58), clamp(damp, 0.0, 1.0));
		color = mix(color, color * 1.35 + 0.025, clamp(salt * 0.55, 0.0, 1.0));
		float green = damp * smoothstep(-0.12, 0.2, mid + grit * 0.4 + (climbs * 0.5 - above) * 0.4) * moss_here;
		color = mix(color, vec3(0.075, 0.105, 0.03) * (1.0 + grit), clamp(green * 0.7, 0.0, 0.8));
		rough = mix(rough, rough * 0.75, clamp(damp, 0.0, 1.0));
		// Smoke stains whatever stands beside a fire or an engine.
		float soot = wear.a * side * smoothstep(3.4, 0.4, above + ragged * 1.2) * min(wear_amount, 1.2);
		color *= mix(vec3(1.0), vec3(0.24, 0.22, 0.21), clamp(soot * 0.85, 0.0, 0.9));
	}
	return gleam;
}
#endif
