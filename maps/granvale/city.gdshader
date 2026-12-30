shader_type spatial;
render_mode cull_disabled;
// Oreskos from afar: lit windows by the thousand, and golden light, seen through its own smoke. The engine's fog lies over it
// as over the land around it, so it stands on that land instead of in front of it.
// UV2.x is 6 for walls with windows. UV2.y glows. Cars and trains use it too: see `travels`.

uniform vec3 air_color : source_color = vec3(0.75, 0.6, 0.48); // The map sets this to the color of the air between.
uniform vec3 lit_smoke : source_color = vec3(0.62, 0.36, 0.2); // Smoke with the city's light in it, at night.
uniform float smog = 0.5;
uniform float lights = 1.0;
uniform float ground_level = 0.0;
uniform float night = 0.0;
uniform float floodlit = 0.0; // Airships: how strongly the city lights them from below after dark.
uniform bool travels = false; // Cars: INSTANCE_CUSTOM holds where each starts, how far it goes and how fast.

varying vec3 there;
varying float sort;

void vertex() {
	if (travels) {
		VERTEX.x += fract(INSTANCE_CUSTOM.x + TIME * INSTANCE_CUSTOM.z / INSTANCE_CUSTOM.y) * INSTANCE_CUSTOM.y;
	}
	there = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sort = UV2.x;
}

float dice(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 color = mix(vec3(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1))), COLOR.rgb, 1.2);
	vec3 shine = COLOR.rgb * COLOR.rgb * UV2.y * mix(0.18, 1.7, night);
	if (abs(sort - 6.0) < 0.5 && abs(NORMAL.y) < 0.9) {
		vec2 grid = UV * 2.4 / vec2(4.6, 5.2);
		vec2 cell = floor(grid);
		vec2 within = abs(fract(grid) - 0.5);
		float blur = clamp(max(fwidth(grid.x), fwidth(grid.y)), 0.02, 1.0);
		float pane = smoothstep(0.3 + blur, 0.3 - blur, within.x) * smoothstep(0.34 + blur, 0.34 - blur, within.y);
		float share = mix(0.12, 0.42, night);
		// Whole floors and corners of a building are busier than others.
		share *= 0.35 + 1.3 * dice(floor(cell / vec2(5.0, 3.0)) + 7.0);
		float lit = step(1.0 - share, dice(cell));
		// Windows smaller than a point on the screen would flicker. There, only the average of many is drawn.
		float single = 1.0 - smoothstep(0.35, 0.9, blur);
		float seen_dark = mix(0.4 * (1.0 - share), pane * (1.0 - lit), single);
		float seen_lit = mix(0.4 * share, pane * lit * (0.55 + 0.9 * dice(cell + 4.0)), single);
		// Every quarter has a color of its own; most are warm.
		float quarter = dice(floor(there.xz / 110.0) + 3.0);
		vec3 lamp = quarter < 0.78 ? vec3(1.0, 0.6, 0.26) : (quarter < 0.88 ? vec3(0.4, 0.82, 0.8) : vec3(1.0, 0.8, 0.55));
		lamp = mix(lamp, vec3(1.0, 0.56, 0.24), step(0.35, dice(cell + 21.0)) * 0.7);
		color = mix(color, color * 0.4, seen_dark);
		shine += lamp * seen_lit * mix(0.25, 1.15, night);
	}
	// Smoke thins upward: streets are lost in it, crowns and domes stand free.
	float up = max(there.y - ground_level, 0.0);
	float thick = floodlit > 0.0 ? smog * 0.45 : clamp(smog * (0.3 + 1.15 * exp(-up / 95.0)), 0.0, 0.94);
	vec3 smoke = mix(air_color, lit_smoke * mix(0.12, 0.42, exp(-up / 130.0)), night * (floodlit > 0.0 ? 0.0 : 0.8));
	ALBEDO = color * (1.0 - thick) * mix(0.55, 1.0, COLOR.a);
	EMISSION = smoke * thick * mix(0.8, 1.0, night) + (shine * lights + color * dot(air_color, vec3(0.3, 0.6, 0.1)) * mix(0.22, 0.05, night)) * (1.0 - thick * 0.75);
	float below = 0.6 - 0.4 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION += color * vec3(1.0, 0.7, 0.45) * floodlit * night * below * (1.0 - thick);
	ROUGHNESS = 0.0; // No pencil lines at this distance.
	SPECULAR = 0.0;
	AO = COLOR.a;
}
