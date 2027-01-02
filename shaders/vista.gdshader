shader_type spatial;
render_mode cull_disabled;
// Flat painted scenery far away: woods, towns and peaks. No textures but soft noise, and nothing see-through.
// COLOR is the paint. UV.x is 1 on windows, which light up at night. UV.y runs from foot to top.
// ROUGHNESS 0 tells the outline pass to leave these alone.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

uniform float night = 0.0;
uniform float grain = 0.02; // Dabs of light and dark per metre.
uniform vec3 window_color : source_color = vec3(1.0, 0.68, 0.32);

// On a grown landscape, the shadows of its mountains fall on towns too. The land's own settings are handed over by FarLandView.
uniform bool on_far_land = false;
#include "res://shaders/far_air.gdshaderinc"

varying float mountain_sun;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	mountain_sun = on_far_land ? open_to_sun(world_position.xz, world_position.y - base + 8.0 - height_there(world_position.xz)) : 1.0;
}

void fragment() {
	float dab = texture(noise, vec2(world_position.x + world_position.z, world_position.y * 1.6) * grain).r - 0.5;
	vec3 color = COLOR.rgb * (1.0 + dab * 0.7) * mix(0.72, 1.12, UV.y);
	color *= 1.0 - wetness * 0.2;
	color = mix(color, SNOW_COLOR, snow_cover * smoothstep(0.1, 0.8, world_normal.y + dab * 0.6) * 0.8);
	float window = step(0.9, UV.x);
	ALBEDO = mix(color, vec3(0.05, 0.05, 0.08), window);
	EMISSION = window_color * window * night * 3.0;
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	band_jitter = dab * 0.4;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME) * mountain_sun;
}
