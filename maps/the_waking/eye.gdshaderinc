// An eye that looks at whoever comes near. The ball is a sphere facing +Z, and its lids are painted
// on and pushed outward here, so hundreds can share one drawing.

#include "res://shaders/paint_light.gdshaderinc"

uniform vec3 prey = vec3(0.0); // What it looks at.
uniform float wake = 1.0; // 0 is asleep.
uniform float opens_within = 100000.0; // Metres.
uniform float roll = 0.6; // How far it can turn, in radians.
uniform float blink_pace = 0.12; // Blinks a second.
uniform float blink_share = 0.03;
uniform bool many_pupils = false;
uniform float dilate = 0.0;
uniform vec3 iris_color : source_color = vec3(0.85, 0.65, 0.2);
uniform vec3 iris_edge : source_color = vec3(0.35, 0.1, 0.05);
uniform vec3 white_color : source_color = vec3(0.75, 0.7, 0.62);
uniform vec3 lid_color : source_color = vec3(0.3, 0.17, 0.2);
uniform float glow = 0.6;
uniform float fill = 0.1; // Light of its own, so it shows against a bright sky.
#ifdef FAR_AWAY
// Haze of its own, for things so big and far that the usual fog would drown them.
uniform vec3 haze_color : source_color = vec3(0.13, 0.19, 0.2);
uniform float own_haze = 0.3;
#endif
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 at;
varying vec3 world_position;
varying flat vec3 gaze;
varying flat float open;

// How far inside the opening between the lids a place is. Negative is under a lid.
float inside_lids(vec3 place, float opened) {
	float corner = max(1.0 - place.x * place.x / 0.77, 0.0);
	float gap = opened * pow(corner, 0.75) * (place.y > 0.0 ? 0.7 : 0.55);
	return place.z < 0.0 ? -1.0 : gap - abs(place.y) - 0.012;
}

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	float luck = fract(middle.x * 0.371 + middle.z * 0.737 + middle.y * 0.193);
	vec3 to = normalize((inverse(MODEL_MATRIX) * vec4(prey, 1.0)).xyz);
	// Eyes never hold quite still.
	float beat = floor(TIME * 0.9 + luck * 9.0);
	to.xy += (fract(sin(vec2(beat * 12.99 + luck, beat * 78.23 + luck)) * 43758.5) - 0.5) * 0.05;
	float turn = min(acos(clamp(normalize(to).z, -1.0, 1.0)), roll);
	vec2 side = length(to.xy) > 0.001 ? normalize(to.xy) : vec2(0.0);
	gaze = vec3(side * sin(turn), cos(turn));
	float shut = 1.0 - smoothstep(0.0, blink_share, abs(fract(TIME * blink_pace + luck) - 0.5));
	open = wake * (1.0 - shut) * smoothstep(opens_within, opens_within * 0.65, distance(prey, middle));
	at = normalize(VERTEX);
	VERTEX *= 1.0 + 0.09 * smoothstep(0.03, -0.05, inside_lids(at, open));
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 place = normalize(at);
	float edge = inside_lids(place, open);
	float dabs = texture(brush, place.xy * 1.3 + place.z * 0.4).r - 0.5;
	float soft = max(fwidth(edge), 0.004);
	float seen = smoothstep(-soft, soft, edge);

	// The lids: folds that follow the opening.
	float folds = 0.5 + 0.5 * sin(edge * 46.0 + texture(noise, place.xy * 0.8).r * 9.0);
	float away = smoothstep(0.0, -0.5, edge);
	vec3 lid = lid_color * (0.7 + dabs * 0.7 + folds * 0.45 * (1.0 - away));
	lid = mix(lid, lid_color * vec3(1.7, 0.7, 0.7), smoothstep(-0.07, 0.0, edge) * 0.8); // A raw rim.

	// The ball.
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), gaze));
	vec3 up = cross(gaze, right);
	vec2 p = vec2(dot(place, right), dot(place, up));
	float r = length(p) + step(dot(place, gaze), 0.0) * 2.0;
	float around = atan(p.y, p.x) / 6.28318;
	float threads = abs(texture(noise, vec2(around * 3.0, r * 0.35)).r - 0.5) + abs(texture(noise, place.xy * 0.9).r - 0.5) * 0.6;
	vec3 ball = white_color * (0.85 + dabs * 0.5);
	ball = mix(ball, vec3(0.42, 0.05, 0.05), smoothstep(0.1, 0.02, threads) * smoothstep(0.35, 0.8, r) * 0.8);

	float fibers = texture(noise, vec2(around * 8.0, r * 0.5)).r * 0.6 + texture(brush, vec2(around * 5.0, r * 0.25)).r * 0.4;
	float rings = 0.5 + 0.5 * sin(r * 70.0 + fibers * 8.0);
	vec3 iris = mix(iris_edge, iris_color, smoothstep(0.3, 0.7, fibers + rings * 0.12 + (0.24 - r) * 1.2));
	iris *= 1.0 - smoothstep(0.34, 0.41, r) * 0.75;

	float hole;
	if (many_pupils) {
		// Three pupils circle one another, melting together and apart.
		float field = 0.0;
		for (int i = 0; i < 3; i++) {
			float angle = TIME * 0.11 + float(i) * 2.0944;
			vec2 spot = vec2(cos(angle), sin(angle)) * (0.125 + 0.035 * sin(TIME * 0.23));
			field += (0.0052 + dilate * 0.0012) / max(dot(p - spot, p - spot), 0.0001);
		}
		hole = field - 1.0;
	} else {
		float tall = max(1.0 - p.y * p.y / 0.1, 0.0);
		hole = ((0.055 + dilate * 0.03) * tall - abs(p.x)) * 12.0;
	}
	float pupil = smoothstep(-0.12, 0.12, hole);
	float in_iris = smoothstep(0.42, 0.4, r);
	vec3 color = mix(ball, iris, in_iris);
	color = mix(color, iris_color * 1.3, in_iris * smoothstep(-0.55, -0.1, hole) * 0.6);
	color = mix(color, vec3(0.004, 0.004, 0.008), pupil * in_iris);
	float shade = smoothstep(0.0, 0.16, edge) * 0.75 + 0.25; // The lids shade the ball.
	color *= shade;
	vec3 light = color * (fill + glow * in_iris * (1.0 - pupil));
	if (many_pupils && pupil * in_iris > 0.0) {
		// There are stars in there.
		vec3 look = normalize(world_position - CAMERA_POSITION_WORLD) * 260.0;
		vec3 cell = fract(floor(look) * vec3(0.1031, 0.1030, 0.0973));
		cell += dot(cell, cell.yzx + 33.33);
		float seed = fract((cell.x + cell.y) * cell.z);
		float star = step(0.96, seed) * smoothstep(0.5, 0.1, length(fract(look) - 0.5));
		light += vec3(0.7, 0.95, 0.9) * star * pupil * in_iris * (0.7 + 0.5 * sin(TIME + seed * 400.0));
	}
	// A wet highlight.
	float wet = smoothstep(0.975, 0.99, dot(NORMAL, normalize(VIEW + vec3(-0.35, 0.65, 0.0))));
	light += vec3(0.5, 0.55, 0.55) * wet * shade * (0.25 + fill);

	ALBEDO = mix(max(lid, vec3(0.0)), color, seen);
	EMISSION = mix(max(lid, vec3(0.0)) * fill * 0.6, light, seen);
#ifdef FAR_AWAY
	FOG = vec4(haze_color, own_haze * (1.0 - 0.6 * pupil * in_iris * seen));
#endif
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	band_jitter = dabs * 0.4;
	cloud_shade = 1.0;
}
