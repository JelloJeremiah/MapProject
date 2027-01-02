// Grass painted on the ground where the real blades end, so a meadow seems to run on to the horizon.
// art/field.png is a meadow seen from above: red how tall the grass stands, green a tone for each tuft, blue the spine of each blade.
// The eye is followed down into it, so near tufts hide the feet of those behind and grass stands up instead of lying flat.

uniform float painted_fields = 0.0; // `painted_fields` in GameMap.
uniform sampler2D field_picture : repeat_enable, filter_linear_mipmap;

const float FIELD_TUFTS = 48.0; // Tufts across one picture. The same as TUFTS in make_field.py.
const float FIELD_PIXELS = 1024.0;
const float FIELD_TALL = 0.55; // Height of a tuft, as a share of its width.
const int FIELD_STEPS = 5;

// How light one size of tufts is, 0 on average. `wide` is how many metres the picture covers, `back` how far one goes toward the eye to rise by a metre.
float field_layer(vec2 at, vec2 back, float wide, float blur, float turn, float gust) {
	vec2 way = vec2(cos(turn), sin(turn));
	mat2 turned = mat2(vec2(way.x, -way.y), way.yx);
	vec2 spot = turned * at / wide + turn;
	vec2 rise = turned * back * (FIELD_TALL / FIELD_TUFTS);
	float lod = max(log2(blur * FIELD_PIXELS / wide), 0.0);
	vec3 found = vec3(0.0);
	float above = 0.0;
	for (int index = 0; index < FIELD_STEPS; index++) {
		float level = 1.0 - float(index) / float(FIELD_STEPS - 1);
		vec3 here = textureLod(field_picture, spot + rise * level, lod).rgb;
		// Soft edges: a hard yes or no would sparkle as one walks.
		float share = smoothstep(-0.14, 0.1, here.r - level) * (1.0 - above);
		found += vec3(max(level, here.r * 0.8), here.gb) * share;
		above += share;
	}
	found /= max(above, 0.001);
	float light = (found.r - 0.55) * 0.95 + (found.g - 0.5) * 0.35 + (found.b - 0.3) * 0.3;
	// Seen flat or sharply, more tips and fewer gaps show. That average, measured over the picture, is taken out again:
	// the angle jumps a little at every square of the ground, and slopes would show those squares as stripes.
	// Measure it anew if the picture or the sums above change.
	float slant = length(back);
	float usual = -0.335 + 0.085 * exp2(-1.1 * lod) + 0.145 * slant / (slant + 2.2) * exp2(-0.3 * lod);
	return light - usual + (found.b - 0.2) * 0.2 * gust;
}

// How light and warm the painted grass is at a spot: multiply the color of the meadow by it.
// `ray` runs from the eye to the spot, `point` is how wide a dot of the screen is one metre away.
vec3 field_tone(vec2 at, vec3 ray, vec3 outward, float away, float point, float gust) {
	// Mostly from how steeply one looks down, for the slopes of the ground jump at every square of its grid, and the tufts would
	// draw those squares. Only the softness below needs the true slope, and it hides its own jumps.
	float facing = clamp(-ray.y * 0.85 + 0.2, 0.12, 1.0);
	float slope = max(dot(-ray, outward), 0.07);
	float foot = away * point / sqrt(facing); // What one dot of the screen covers, between its width and its depth.
	float blur = away * point / pow(min(slope * 0.5 + facing * 0.5, 1.0), 0.8); // Nearer its depth: finer than that, tufts would flicker and form stripes.
	// Tufts grow with distance, but less than the distance does, so they still look farther away.
	float tuft = 1.3 * pow(foot / 0.12, 0.72);
	float size = log2(tuft);
	float step_here = floor(size);
	float next = smoothstep(0.25, 0.75, size - step_here);
	vec2 back = -ray.xz / facing;
	float light = 0.0;
	if (next < 1.0) {
		light += field_layer(at, back, FIELD_TUFTS * exp2(step_here), blur, step_here * 1.9, gust) * (1.0 - next);
	}
	if (next > 0.0) {
		light += field_layer(at, back, FIELD_TUFTS * exp2(step_here + 1.0), blur, (step_here + 1.0) * 1.9, gust) * next;
	}
	return max(vec3(1.0) + light * mix(1.25, 1.8, smoothstep(60.0, 220.0, away)) * vec3(1.0, 0.86, 0.6), vec3(0.3));
}
