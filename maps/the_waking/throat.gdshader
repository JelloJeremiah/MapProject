shader_type spatial;
render_mode unshaded;
// A flat disc that looks like a deep, swallowing throat, ringed with teeth all the way down.

uniform float radius = 4.4;
uniform float beat = 0.0;
uniform vec3 flesh_color : source_color = vec3(0.42, 0.1, 0.12);
uniform vec3 tooth_color : source_color = vec3(0.75, 0.68, 0.55);
uniform vec3 glow_color : source_color = vec3(1.0, 0.25, 0.1);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 place;
varying vec3 eye;

void vertex() {
	place = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 look = normalize(place - eye);
	vec2 from = place.xz / radius;
	// Where this line of sight meets the wall of a round shaft.
	float a = max(dot(look.xz, look.xz), 0.0001);
	float b = dot(from, look.xz);
	float reach = (-b + sqrt(max(b * b + a * (1.0 - dot(from, from)), 0.0))) / a;
	float deep = reach * max(-look.y, 0.02);
	vec2 wall = from + look.xz * reach;
	float around = atan(wall.y, wall.x) / 6.28318;
	// It narrows and squeezes: the walls move down in slow swallows.
	float swallow = sin(deep * 3.2 - TIME * 0.7) * 0.5 + 0.5;
	float rough = texture(noise, vec2(around * 4.0, deep * 0.35 - TIME * 0.012)).r;
	vec3 color = flesh_color * (0.35 + rough * 0.8) * (0.5 + swallow * 0.7);
	float rows = deep * 2.4 + 0.15;
	float row = floor(rows);
	float count = 17.0 + row * 2.0;
	float tooth = abs(fract(around * count + row * 0.5 + TIME * 0.012 * (mod(row, 2.0) * 2.0 - 1.0)) - 0.5) * 2.0;
	float height = fract(rows);
	float bite = smoothstep(0.06, -0.06, tooth - (1.0 - height / 0.72));
	color = mix(color, tooth_color * (0.55 + 0.6 * (1.0 - height)), bite * step(height, 0.72));
	color *= exp(-deep * 0.75);
	color += glow_color * (0.08 + beat * 0.3) * smoothstep(1.2, 4.5, deep) * exp(-deep * 0.16) * (0.4 + rough);
	ALBEDO = color * 0.75;
	ROUGHNESS = 0.0;
}
