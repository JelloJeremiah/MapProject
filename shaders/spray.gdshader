shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;
// Mist and flying drops at the foot of a waterfall. INSTANCE_CUSTOM holds random numbers for each piece.

global uniform vec3 water_sheen;
global uniform float wind_strength;

uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform bool drops = false;
uniform float size = 1.0;
uniform float strength = 1.0;

varying float age;
varying float luck;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float life = drops ? 0.7 + seed.y * 0.5 : 4.0 + seed.y * 3.0;
	age = fract(TIME / life + seed.x);
	luck = seed.z;
	float angle = seed.w * TAU;
	vec3 way = vec3(cos(angle), 0.0, sin(angle));
	vec3 place = NODE_POSITION_WORLD + vec3((seed.x - 0.5) * 4.0, 0.0, 0.0) * size;
	float width;
	if (drops) {
		float time = age * life;
		place += way * (0.6 + seed.z * 1.6) * time * size;
		place.y += (3.6 * (0.5 + seed.z * 0.6) * time - 4.9 * time * time) * size;
		width = mix(0.08, 0.2, fract(seed.y * 7.3)) * sqrt(size);
	} else {
		place += way * vec3(1.0, 0.0, 0.7) * (0.4 + age * 2.6) * size;
		place += vec3(0.25, 0.0, -0.55) * age * age * 4.0 * wind_strength * size;
		place.y += (0.3 + age * (1.2 + seed.z * 2.8)) * size;
		width = mix(1.6, 4.6, age) * size;
	}
	vec3 view = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	view.xy += VERTEX.xy * width;
	VERTEX = view;
}

void fragment() {
	vec2 at = UV - 0.5;
	float body;
	if (drops) {
		body = smoothstep(0.5, 0.3, length(at)) * 0.8 * (1.0 - age * 0.5);
	} else {
		float cloud = texture(noise, UV * 0.16 + luck * 3.0 + vec2(TIME * 0.006, 0.0)).r;
		body = smoothstep(0.5, 0.05, length(at)) * smoothstep(0.25, 0.6, cloud);
		body *= smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(0.35, 1.0, age)) * 0.85;
		// Melt into whatever stands behind, and thin out close to the eye.
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_map, SCREEN_UV, 0.0).r, 1.0);
		body *= clamp((VERTEX.z - behind.z / behind.w) / (0.9 * size), 0.0, 1.0);
		body *= smoothstep(1.0, 5.0, -VERTEX.z);
	}
	float light = dot(water_sheen, vec3(0.33));
	ALBEDO = mix(water_sheen, vec3(light), 0.45) * 2.3 + 0.03;
	ALPHA = clamp(body * strength, 0.0, 1.0);
}
