// Depth for flat surfaces, shared by every shader that draws walls or ground: the eye looks down into hollows,
// and hollows lie in shadow when the sun comes from the side. Nothing here adds geometry, so outlines stay straight.
//
// Before including this, define how to read heights (1 is the surface, 0 the deepest hollow):
//   float height_in(float layer, vec2 at, vec2 run, vec2 fall)
// `at` is a place in the picture. `run` and `fall` are how far it moves from one pixel to the next.

global uniform int parallax_steps; // 0 on Low, 6 on Medium, 12 on High.
global uniform vec3 sun_way; // Points at the sun or moon.

const float PARALLAX_REACH = 14.0; // Metres. Beyond half of this, depth fades out.
const int SUN_STEPS = 5;

float depth_share(float away) {
	return 1.0 - smoothstep(PARALLAX_REACH * 0.5, PARALLAX_REACH, away);
}

// How deep the eye sees, from 0 to 1. `slide` is how far the picture shifts between the surface and the deepest hollow.
float sink_into(float layer, vec2 at, vec2 slide, vec2 run, vec2 fall) {
	float before = 0.0;
	float depth = 0.0;
	for (int index = 0; index <= parallax_steps; index++) {
		float share = float(index) / float(parallax_steps);
		float gap = 1.0 - height_in(layer, at + slide * share, run, fall) - share;
		if (gap <= 0.0) {
			return (float(index) - (index > 0 ? -gap / max(before - gap, 0.0001) : 0.0)) / float(parallax_steps);
		}
		before = gap;
		depth = share;
	}
	return depth;
}

// How much sun gets down to a place that lies `depth` deep: 1 is all of it. `slide` leads toward the sun. Only on High.
float sun_into(float layer, vec2 at, float depth, vec2 slide, vec2 run, vec2 fall) {
	float hidden = 0.0;
	for (int index = 1; index <= SUN_STEPS; index++) {
		float risen = depth * float(index) / float(SUN_STEPS + 1);
		float over = height_in(layer, at + slide * risen, run, fall) - (1.0 - depth + risen);
		hidden = max(hidden, over);
	}
	return 1.0 - smoothstep(0.03, 0.22, hidden) * 0.85;
}

// The way across a surface for something that goes `reach` metres into it (or out of it, toward the sun).
// Very slanted lines go less far, or the pattern would smear.
vec3 way_across(vec3 way, vec3 outward, float reach) {
	float straight = dot(way, outward);
	return (way - outward * straight) * reach / max(abs(straight), 0.3);
}

// The same for a flat piece whose picture may lie any way around: `at` moves to the place the eye really sees.
// `right` and `up_way` say how much of the picture goes by per metre in the two directions (see `picture_ways`).
// Returns how much sun gets there, and `depth` from 0 to 1.
float sink_flat(float layer, inout vec2 at, vec3 right, vec3 up_way, float relief, vec3 view, vec3 outward, vec3 toward_sun, vec2 run, vec2 fall, out float depth) {
	vec3 slide = way_across(-view, outward, relief);
	vec2 shift = vec2(dot(slide, right), dot(slide, up_way));
	depth = sink_into(layer, at, shift, run, fall);
	at += shift * depth;
	if (parallax_steps < 12 || depth <= 0.05 || dot(toward_sun, outward) <= 0.0) {
		return 1.0;
	}
	slide = way_across(toward_sun, outward, relief);
	return sun_into(layer, at, depth, vec2(dot(slide, right), dot(slide, up_way)), run, fall);
}

// Which ways across a surface a picture's two directions run, from how the place on it and the place in the
// picture both change between pixels. False where that cannot be told.
bool picture_ways(vec3 along, vec3 down, vec3 outward, vec2 run, vec2 fall, out vec3 right, out vec3 up_way) {
	vec3 one = cross(down, outward);
	vec3 two = cross(outward, along);
	float area = dot(along, one);
	right = vec3(0.0);
	up_way = vec3(0.0);
	if (abs(area) <= 0.0000000001) {
		return false;
	}
	right = (one * run.x + two * fall.x) / area;
	up_way = (one * run.y + two * fall.y) / area;
	return true;
}
