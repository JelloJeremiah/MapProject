shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Still, oily water on the street. It mirrors the map's reflection probes.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ragged = texture(noise, place.xz * 0.11).r * 0.7 + texture(noise, place.xz * 0.4).r * 0.3 - 0.5;
	float body = smoothstep(0.42, 0.33, length(UV - 0.5) + ragged * 0.55);
	vec2 stir = vec2(texture(noise, place.xz * 0.5 + TIME * 0.02).r, texture(noise, place.xz * 0.5 - TIME * 0.017 + 0.4).r) - 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(stir.x * 0.05, 1.0, stir.y * 0.05, 0.0)).xyz);
	ALBEDO = vec3(0.05, 0.045, 0.042);
	METALLIC = 0.0;
	SPECULAR = 0.9;
	ROUGHNESS = 0.06;
	// Looking straight down shows the mud below; a low glance shows only reflections.
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALPHA = body * mix(0.35, 0.92, grazing);
}

// Fires and lamps glint on the water, but never brightly enough to flare.
void light() {
	float shine = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 260.0);
	SPECULAR_LIGHT += min(LIGHT_COLOR * ATTENUATION * shine * 0.5, vec3(0.5));
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
