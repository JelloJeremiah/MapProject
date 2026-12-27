shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// The sky of this place, hung in front of the mood's own: clouds turning slowly around one point,
// threads of light, and stars that are not all stars. The mood still tints it.

uniform vec3 horizon_color : source_color = vec3(0.13, 0.19, 0.2);
uniform vec3 mood_color : source_color = vec3(0.2, 0.2, 0.3);
uniform vec3 thread_color : source_color = vec3(0.9, 0.25, 0.2);
uniform vec3 star_color : source_color = vec3(0.75, 0.95, 0.88);
uniform vec3 pole = vec3(0.0, 0.62, -0.78); // What the sky turns around.
uniform float wake = 0.0;
uniform float beat = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 dir = normalize(world_position - CAMERA_POSITION_WORLD);
	float up = max(dir.y, 0.0);
	vec3 high = mood_color * 0.16 + vec3(0.004, 0.006, 0.012);
	vec3 low = mix(horizon_color, mood_color * 0.5, 0.25);
	vec3 color = mix(horizon_color, low, smoothstep(0.0, 0.1, up));
	color = mix(color, high, smoothstep(0.05, 0.6, up));

	// Clouds wound around the pole, tighter the closer they are.
	vec3 axis = normalize(pole);
	vec3 right = normalize(cross(axis, vec3(1.0, 0.0, 0.0)));
	vec3 across = cross(axis, right);
	float away = acos(clamp(dot(dir, axis), -1.0, 1.0));
	vec2 flat_place = vec2(dot(dir, right), dot(dir, across));
	flat_place = flat_place / max(length(flat_place), 0.0001) * away;
	float turn = -1.9 * log(away + 0.06) + TIME * 0.006;
	flat_place = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * flat_place;
	float puffs = textureLod(noise, flat_place * 0.34, 0.0).r * 0.6 + textureLod(noise, flat_place * 0.95 + 0.3, 0.0).r * 0.28
			+ textureLod(brush, flat_place * 1.1, 1.0).r * 0.12;
	float cloud = smoothstep(0.42, 0.68, puffs);
	float clear = 1.0 - cloud;

	// Stars, and among them a few that look back.
	vec3 grid = dir * 190.0;
	float seed = hash(floor(grid) + 500.0);
	color += star_color * step(0.993, seed) * smoothstep(0.5, 0.1, length(fract(grid) - 0.5)) * clear * smoothstep(0.1, 0.4, up) * 0.8;
	vec3 cell = floor(dir * 14.0) + 0.5;
	float fate = hash(cell + 77.0);
	if (fate > 0.88 && abs(length(cell) / 14.0 - 1.0) < 0.016) {
		vec3 middle = normalize(cell);
		vec3 side = normalize(cross(middle, vec3(0.0, 1.0, 0.0)));
		vec2 p = vec2(dot(dir - middle, side), dot(dir - middle, cross(side, middle))) / 0.02;
		float open = smoothstep(-0.2, 0.5, sin(TIME * 0.13 + fate * 300.0)) * wake;
		float gap = max(1.0 - p.x * p.x, 0.0) * 0.5 * open - abs(p.y);
		float ball = smoothstep(0.0, 0.1, gap);
		float dark = smoothstep(0.2, 0.12, length(p * vec2(1.6, 1.0)));
		color = mix(color, star_color * 0.7 * (1.0 - dark), ball * smoothstep(0.15, 0.4, up) * 0.85);
	}

	vec3 lit = mix(high * 1.6, mix(horizon_color, mood_color, 0.45) * 0.75, smoothstep(0.45, 0.85, puffs));
	color = mix(color, lit, cloud * 0.85 * smoothstep(0.02, 0.25, up));
	float thread = abs(textureLod(noise, flat_place * 0.52 + 0.17, 0.0).r - 0.5);
	thread = smoothstep(0.012, 0.0, thread) * smoothstep(1.5, 0.2, away) * smoothstep(0.1, 0.3, up);
	color += thread_color * thread * (0.06 + 0.3 * wake * (0.35 + beat));
	color *= 1.0 - 0.8 * smoothstep(0.16, 0.03, away); // The turning ends in nothing.
	ALBEDO = color;
	ROUGHNESS = 0.0;
}
