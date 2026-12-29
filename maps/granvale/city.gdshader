shader_type spatial;
render_mode cull_disabled, fog_disabled;
// Oreskos from afar: lit windows by the thousand, golden light, and haze of its own so the city stays bright and clean.
// UV2.x is 6 for walls with windows. UV2.y glows. Cars and trains use it too: see `travels`.

uniform vec3 haze : source_color = vec3(0.75, 0.6, 0.48); // The map sets this to the color of the sky near the horizon.
uniform float haze_amount = 0.42;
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
	vec3 color = mix(vec3(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1))), COLOR.rgb, 1.35);
	vec3 shine = COLOR.rgb * COLOR.rgb * UV2.y * mix(2.0, 4.2, night) * (travels ? 2.2 : 1.0);
	if (abs(sort - 6.0) < 0.5 && abs(NORMAL.y) < 0.9) {
		vec2 grid = UV * 2.0 / vec2(4.6, 5.2);
		vec2 cell = floor(grid);
		vec2 within = abs(fract(grid) - 0.5);
		float blur = clamp(max(fwidth(grid.x), fwidth(grid.y)), 0.02, 1.0);
		float pane = smoothstep(0.3 + blur, 0.3 - blur, within.x) * smoothstep(0.34 + blur, 0.34 - blur, within.y);
		float luck = dice(cell);
		float lit = step(1.0 - mix(0.3, 0.5, night), luck);
		// Every quarter has a color of its own; most are warm.
		float quarter = dice(floor(there.xz / 70.0) + 3.0);
		vec3 lamp = quarter < 0.74 ? vec3(1.0, 0.62, 0.24) : (quarter < 0.9 ? vec3(0.35, 0.9, 0.85) : vec3(1.0, 0.82, 0.55));
		lamp = mix(lamp, vec3(1.0, 0.6, 0.25), step(0.35, dice(cell + 21.0)) * 0.7);
		color = mix(color, color * 0.35, pane * (1.0 - lit));
		shine += lamp * pane * lit * mix(0.9, 1.25, night) * (0.6 + 0.6 * dice(cell + 4.0));
	}
	ALBEDO = color * (1.0 - haze_amount) * mix(0.55, 1.0, COLOR.a);
	// Thicker haze low down, where the smoke lies.
	float veil = haze_amount * mix(1.5, 0.85, smoothstep(-20.0, 120.0, there.y));
	EMISSION = haze * veil * mix(0.55, 0.35, night) + color * mix(0.22, 0.03, night) + shine * (1.0 - haze_amount * 0.35);
	float below = 0.6 - 0.4 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION += color * vec3(1.0, 0.8, 0.55) * floodlit * night * below;
	ROUGHNESS = 0.0; // No pencil lines at this distance.
	SPECULAR = 0.0;
	AO = COLOR.a;
}
