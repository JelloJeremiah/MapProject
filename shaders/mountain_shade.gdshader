shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Where mountains keep the sun away, as a picture of the whole land. FarLandView has it drawn again only when the sun moves:
// worked out anew for every corner of every tree, in every frame, this was the dearest part of the land on weak graphics cards.
// Red is the sun on the ground, green the sun 20 m above it, for treetops.

uniform sampler2D heights : repeat_disable, filter_linear;
uniform float reach = 5000.0;
uniform vec2 turn = vec2(1.0, 0.0);
global uniform vec3 sun_way;

float height_at(vec2 uv) {
	return textureLod(heights, uv, 0.0).r;
}

// Follows the light back over the land. A mountain in the way throws its shadow here, longer the lower the sun.
float open_to_sun(vec2 uv, float height, vec3 way) {
	vec2 stride = vec2(way.x * turn.x + way.z * turn.y, way.z * turn.x - way.x * turn.y) / reach * 0.5;
	float sun = 1.0;
	float away = 40.0;
	for (int step = 0; step < 12; step++) {
		sun = min(sun, 1.0 - smoothstep(-0.03, 0.03, (height_at(uv + stride * away) - height - way.y * away) / away));
		away *= 1.42;
	}
	return sun;
}

void fragment() {
	vec3 way = normalize(sun_way);
	float height = height_at(UV);
	COLOR = vec4(open_to_sun(UV, height + 4.0, way), open_to_sun(UV, height + 20.0, way), 0.0, 1.0);
}
