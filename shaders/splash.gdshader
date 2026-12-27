shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;
// A tiny crown of drops where rain lands. INSTANCE_CUSTOM.x is the moment it landed, z is extra size.

uniform float now = 0.0;
uniform float life = 0.35;
uniform vec3 tint = vec3(1.0);
uniform float strength = 1.0;
uniform float sheen_tint = 0.0; // Above 0, takes its color from the sky on the water.

global uniform vec3 water_sheen;

varying float age;
varying float luck;

void vertex() {
	age = (now - INSTANCE_CUSTOM.x) / life;
	luck = INSTANCE_CUSTOM.y;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec2 corner = (UV - vec2(0.5, 0.85)) * vec2(1.0, -1.0) * (0.14 + 0.1 * luck) * (1.0 + INSTANCE_CUSTOM.z);
	vec3 place = root + right * corner.x + vec3(0.0, corner.y, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	if (age < 0.0 || age > 1.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec2 at = (UV - vec2(0.5, 0.85)) * vec2(1.0, -1.0);
	float ring = abs(length(at * vec2(1.0, 3.2)) - age * 0.42);
	float body = smoothstep(0.07, 0.0, ring) * 0.6;
	for (int i = 0; i < 4; i++) {
		float way = float(i) / 1.5 - 1.0 + (luck - 0.5) * 0.4;
		vec2 drop = vec2(way * 0.4 * age, 4.0 * age * (1.0 - age) * (0.35 + 0.3 * fract(luck * 7.0 + float(i) * 0.37)));
		body = max(body, smoothstep(0.075, 0.03, length(at - drop)));
	}
	ALBEDO = tint + water_sheen * sheen_tint;
	ALPHA = body * (1.0 - age) * strength;
}
