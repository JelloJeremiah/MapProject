shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled, depth_draw_never;
// Rain, snow and blowing leaves: a box of pieces that always surrounds the camera.
// Each piece keeps its place in the world, so walking through them feels right.

uniform int kind = 0; // 0 rain, 1 snow, 2 leaves.
uniform vec3 travelled = vec3(0.0);
uniform vec3 direction = vec3(0.0, -1.0, 0.0);
uniform vec3 box = vec3(30.0, 18.0, 30.0);
uniform vec2 piece = vec2(0.01, 0.5);
uniform vec3 tint = vec3(1.0);
uniform float strength = 1.0;
uniform float flash = 0.0;
uniform int roof_count = 0;
uniform mat4 roofs[4]; // Turns a place into where it lies in a building, from -0.5 to 0.5 inside.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;

varying vec3 shade;
varying float fade;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec4 luck = INSTANCE_CUSTOM;
	float pace = kind == 0 ? 1.0 : 0.65 + 0.7 * luck.w;
	vec3 place = luck.xyz * box + travelled * pace;
	if (kind > 0) {
		float calm = kind == 1 ? 0.35 : 0.9;
		place += vec3(sin(TIME * 0.9 + luck.w * 40.0), sin(TIME * 0.7 + luck.x * 30.0) * 0.4, cos(TIME * 0.8 + luck.z * 50.0)) * calm;
	}
	place = eye + mod(place - eye, box) - box * 0.5;
	float away = distance(place, eye);
	bool indoors = false;
	for (int index = 0; index < roof_count; index++) {
		vec3 within = abs((roofs[index] * vec4(place, 1.0)).xyz);
		indoors = indoors || max(within.x, max(within.y, within.z)) < 0.5;
	}
	vec2 corner = UV - 0.5;
	shade = tint;
	fade = strength * smoothstep(0.8, kind == 0 ? 5.0 : 2.5, away) * (1.0 - smoothstep(box.x * 0.38, box.x * 0.5, away));
	if (kind == 0) {
		vec3 side = normalize(cross(direction, eye - place));
		// Never thinner than about a pixel, or far rain would flicker.
		float wide = max(piece.x, away * 0.0011);
		fade *= piece.x / wide * 0.5 + 0.5;
		// Rain comes in passing curtains.
		fade *= 0.45 + 0.9 * smoothstep(0.35, 0.65, textureLod(noise, place.xz * 0.02 - travelled.xz * 0.0004 - TIME * 0.03, 0.0).r);
		VERTEX = place + direction * corner.y * piece.y * (0.7 + luck.w * 0.6) + side * corner.x * wide;
	} else if (kind == 1) {
		float size = max(piece.x * (0.5 + luck.w), away * 0.002);
		VERTEX = place + (INV_VIEW_MATRIX[0].xyz * corner.x + INV_VIEW_MATRIX[1].xyz * corner.y) * size;
	} else {
		float spin = TIME * (1.6 + luck.w * 2.4) + luck.x * 60.0;
		float roll = TIME * (0.9 + luck.y) + luck.z * 60.0;
		vec3 along = vec3(cos(roll), sin(spin) * 0.7, sin(roll));
		vec3 across = normalize(cross(along, vec3(sin(spin), 1.0, cos(spin * 0.7))));
		VERTEX = place + (normalize(along) * corner.y * piece.y + across * corner.x * piece.x) * (0.6 + luck.w * 0.8);
		shade = COLOR.rgb * tint * (0.7 + 0.5 * abs(across.y));
	}
	if (indoors) {
		VERTEX = eye; // Shrinks it to nothing.
	}
}

void fragment() {
	vec2 at = UV - 0.5;
	float body;
	if (kind == 0) {
		body = (1.0 - smoothstep(0.1, 0.5, abs(at.x))) * smoothstep(0.5, 0.1, abs(at.y));
	} else if (kind == 1) {
		body = smoothstep(0.5, 0.22, length(at));
	} else {
		float edge = abs(at.x) - 0.42 * cos(at.y * 3.1) * (0.75 - at.y * 0.4);
		body = 1.0 - smoothstep(-0.03, 0.03, edge);
	}
	ALBEDO = shade + vec3(0.35, 0.4, 0.55) * flash;
	ALPHA = clamp(body * fade, 0.0, 1.0);
}
