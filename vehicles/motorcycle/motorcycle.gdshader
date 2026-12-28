shader_type spatial;
// The motorcycle: paint, worn metal, rubber and leather from two pictures, with rain and snow on top.
// The second picture holds shade in the corners (red), roughness (green) and metal (blue).

#include "res://shaders/weather.gdshaderinc"

uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : filter_linear_mipmap_anisotropic;
uniform float brightness = 1.25;
uniform vec3 glow : source_color = vec3(0.0);

void fragment() {
	vec3 made_of = texture(surface, UV).rgb;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float settled = snow_cover * smoothstep(0.55, 0.9, up) * 0.8;
	vec3 color = texture(colors, UV).rgb * brightness * mix(0.72, 1.0, made_of.r);
	ALBEDO = mix(color * (1.0 - wetness * 0.25), SNOW_COLOR, settled);
	METALLIC = made_of.b * 0.6 * (1.0 - settled);
	// Never exactly 0.75, which the finishing pass keeps for hand-drawn characters.
	float rough = clamp(made_of.g - wetness * 0.25 * max(up, 0.0), 0.42, 1.0);
	ROUGHNESS = mix(rough, 0.9, settled);
	ROUGHNESS += abs(ROUGHNESS - 0.75) < 0.012 ? 0.03 : 0.0;
	SPECULAR = 0.35;
	AO = made_of.r;
	EMISSION = glow;
}
