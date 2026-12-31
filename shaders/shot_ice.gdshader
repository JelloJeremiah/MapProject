shader_type spatial;
// Crystals of ice from a gun: clear facets in a few tones, brighter toward the tips, with a cold glow at the edges. Solid, so nothing has to be sorted.

uniform vec3 deep : source_color = vec3(0.10, 0.30, 0.56);
uniform vec3 middle : source_color = vec3(0.36, 0.66, 0.90);
uniform vec3 pale : source_color = vec3(0.88, 0.97, 1.0);
uniform float glow = 0.42;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec3 facet = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 bent = refract(-look, facet, 0.76);
	// Each facet passes on another piece of what lies behind it.
	float inside = 0.5 + 0.5 * sin(bent.x * 9.0 + bent.y * 13.0 + bent.z * 7.0 + place.y * 4.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 tone = mix(deep, middle, smoothstep(0.25, 0.45, inside));
	tone = mix(tone, pale, smoothstep(0.72, 0.80, inside) * 0.8);
	tone = mix(tone, pale, clamp(edge * 0.8 + smoothstep(0.35, 1.0, place.y) * 0.35, 0.0, 1.0));
	ALBEDO = tone * 0.8;
	EMISSION = tone * glow * (0.35 + edge);
	ROUGHNESS = 0.18;
	SPECULAR = 0.7;
}
