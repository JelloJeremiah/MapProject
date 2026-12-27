shader_type fog;
// Banks of ground fog that drift with the wind.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 drift = vec2(0.0);
uniform float amount = 0.0;
uniform float ground = 0.0;
uniform vec3 color : source_color = vec3(1.0);

void fog() {
	vec2 at = WORLD_POSITION.xz;
	float broad = textureLod(noise, at * 0.0052 + drift, 0.0).r;
	float torn = textureLod(noise, at * 0.017 + drift * 2.2 + WORLD_POSITION.y * 0.012, 0.0).r;
	float bank = smoothstep(0.5, 0.64, broad * 0.68 + torn * 0.32);
	float above = WORLD_POSITION.y - ground;
	float top = 2.5 + 7.0 * broad;
	float layer = 1.0 - smoothstep(top * 0.25, top, above);
	vec3 edge = smoothstep(vec3(0.0), vec3(0.12), UVW) * smoothstep(vec3(0.0), vec3(0.12), 1.0 - UVW);
	DENSITY = bank * layer * amount * edge.x * edge.z;
	ALBEDO = color;
}
