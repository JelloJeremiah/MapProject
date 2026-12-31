// What the grown landscape and its forests share: where a place lies in the pictures, the shadows mountains throw, and the air between.
// Include it after graphic_light.gdshaderinc.

uniform sampler2D heights : repeat_disable, filter_linear;
uniform sampler2D ground : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D growth : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float reach = 5000.0;
uniform vec2 turn = vec2(1.0, 0.0);
uniform float base = 0.0;
uniform float snowline = 640.0;
uniform vec3 air_color : source_color = vec3(0.6, 0.7, 0.85);
uniform float air = 0.5;
global uniform vec3 sun_way;

vec2 picture_at(vec2 place) {
	vec2 turned = vec2(place.x * turn.x + place.y * turn.y, place.y * turn.x - place.x * turn.y);
	return turned / reach * 0.5 + 0.5;
}

// From the pictures' directions back to the world's.
vec2 turned_back(vec2 way) {
	return vec2(way.x * turn.x - way.y * turn.y, way.y * turn.x + way.x * turn.y);
}

float height_there(vec2 place) {
	return textureLod(heights, picture_at(place), 0.0).r;
}

// Follows the light back over the land. A mountain in the way throws its shadow here, longer the lower the sun.
float open_to_sun(vec3 place) {
	vec3 way = normalize(sun_way);
	float sun = 1.0;
	float away = 40.0;
	for (int step = 0; step < 12; step++) {
		vec3 at = place + way * away;
		sun = min(sun, 1.0 - smoothstep(-0.03, 0.03, (height_there(at.xz) - at.y) / away));
		away *= 1.42;
	}
	return sun;
}

// Everything farther lies deeper in the air, and valleys hold more of it than peaks. So ridges stand before each other in layers.
vec4 veil(vec2 place, float height, vec3 eye) {
	float away = distance(place, eye.xz);
	float thick = min(air, 1.0);
	// Atmosphere sets the engine's fog to the same, for everything that stands on this land.
	float far = 1.0 - exp(-away / mix(8000.0, 2600.0, thick) - max(air - 1.0, 0.0) * 0.0016 * away);
	float low = (1.0 - smoothstep(0.0, 520.0, height)) * smoothstep(900.0, 3200.0, away) * thick * 0.55;
	return vec4(air_color, clamp(1.0 - (1.0 - far) * (1.0 - low), 0.0, 0.97));
}
