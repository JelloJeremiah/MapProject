shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Grass and flowers: sways in gusts and bends away from the character's feet.
// Blades start in the exact color and light of the ground they stand on, and brighten toward the tip.
// COLOR is that ground color. INSTANCE_CUSTOM: ground slope x and z, how bright the tips are, how far wind bends it.
// UV.y runs from root to tip. UV.x is 1 on seed heads.
// ROUGHNESS 0 tells the outline pass to leave these alone.

#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"

global uniform float wind_strength;
global uniform vec4 grass_press; // Where feet last touched the ground, and how hard they press.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;
varying float gust;
varying vec3 ground_normal;
varying float brightness;

void vertex() {
	float tip = UV.y * UV.y;
	vec2 ground = VERTEX.xz;
	gust = textureLod(noise, ground * 0.012 - vec2(TIME * 0.035, TIME * -0.05), 0.0).r;
	float flutter = sin(TIME * 3.0 + ground.x * 1.3 + ground.y * 1.7) * 0.05;
	vec2 lean = vec2(0.45, 0.8) * ((gust - 0.35) * 0.9 + flutter) * wind_strength * INSTANCE_CUSTOM.a;
	// Measured from the root, so a whole plant leans one way instead of being pulled apart.
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 away = root.xz - grass_press.xz;
	float near = 1.0 - smoothstep(0.2, 1.1, length(away));
	near *= 1.0 - smoothstep(0.5, 1.2, abs(root.y - grass_press.y));
	lean += normalize(away + vec2(0.001)) * near * 0.6 * grass_press.w;
	VERTEX.xz += lean * tip;
	VERTEX.y -= dot(lean, lean) * tip * 0.4;
	// Tufts right in front of the camera are folded away so they never block the view.
	// Done here because a discard in fragment() slows down all grass, near and far.
	if (distance(root, CAMERA_POSITION_WORLD) < 1.5) {
		VERTEX = root;
	}
	world_position = VERTEX;
	brightness = INSTANCE_CUSTOM.b;
	vec2 slope = INSTANCE_CUSTOM.rg;
	// Leaning a little outward rounds each clump, more so toward the tips.
	ground_normal = vec3(slope.x, sqrt(max(1.0 - dot(slope, slope), 0.0)), slope.y);
	ground_normal = normalize(ground_normal + normalize(MODEL_MATRIX[0].xyz) * 0.3 * UV.y);
}

void fragment() {
	vec3 color = COLOR.rgb;
	float up_blade = smoothstep(0.0, 0.95, UV.y);
	color *= mix(vec3(0.78), vec3(1.34, 1.3, 1.02) * brightness, up_blade);
	color *= mix(vec3(1.0), vec3(1.45, 1.12, 0.8), step(0.9, UV.x));
	color += color * vec3(0.5, 0.4, 0.1) * smoothstep(0.5, 0.85, gust) * UV.y;
	color *= 1.0 - wetness * 0.28;
	color += color * wetness * smoothstep(0.8, 1.0, UV.y) * smoothstep(0.45, 0.75, gust) * 0.8;
	color = mix(color, SNOW_COLOR, snow_cover * mix(0.35, 0.9, UV.y));
	ALBEDO = color;
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(ground_normal, 0.0)).xyz);
	band_jitter = 0.0;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
