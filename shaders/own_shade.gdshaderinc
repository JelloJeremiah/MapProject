// Shade with a color of its own on things people made (`colored_shade` in Surroundings): warm in brick, teal in green copper,
// instead of the gray or blue of the sky. It changes the color of shade, not how dark it is. Numbers are PaintKit.Surface.

global uniform vec4 own_shade_light; // The light in the shade, and in alpha how much of this to use. All 0 where it is off.

// Which way the shade of each material leans, on top of its own color. 0 leaves it alone: nature has its own rules.
const vec3 SHADE_LEAN[17] = {vec3(0.0), vec3(1.05, 0.97, 1.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(1.2, 0.93, 0.86), vec3(1.2, 0.93, 0.86),
	vec3(1.06, 0.94, 1.06), vec3(1.1, 0.95, 1.0), vec3(1.1, 0.96, 0.95), vec3(1.2, 0.95, 0.88), vec3(1.25, 0.93, 0.82), vec3(1.1, 0.97, 0.96),
	vec3(1.05, 0.97, 1.0), vec3(1.32, 0.86, 0.80), vec3(1.05, 0.97, 1.02)};
const vec3 COPPER_LEAN = vec3(0.70, 1.08, 1.12);
const vec3 BRASS_LEAN = vec3(1.28, 0.95, 0.68);

// What to add to the light where the sun does not reach. `open` is how much of the sky gets in.
vec3 shade_shift(vec3 color, vec3 lean, float open) {
	if (own_shade_light.a <= 0.0 || lean.g <= 0.0) {
		return vec3(0.0);
	}
	const vec3 SEEN = vec3(0.2126, 0.7152, 0.0722);
	vec3 pure = color / max(max(color.r, max(color.g, color.b)), 0.001);
	vec3 richer = lean * mix(vec3(1.0), sqrt(pure), 0.6);
	richer *= dot(color, SEEN) / max(dot(color * richer, SEEN), 0.0001); // As bright as before.
	return (clamp(richer, 0.45, 1.7) - 1.0) * own_shade_light.rgb * own_shade_light.a * open;
}
