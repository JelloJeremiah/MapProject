shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Lightning and light from a gun (scripts/shots/shot_beam.gd). The mesh is only a line: every point is moved sideways here, toward the eye.
// UV.x is the side, UV.y how far along, UV2.x how thick, UV2.y which flicker it belongs to. NORMAL is the way the line runs.

uniform vec3 edge : source_color = vec3(0.6, 0.64, 1.0);
uniform float width = 0.4;
uniform float flickers = 1.0;
instance uniform float age = 0.0;

varying vec3 at; // Side, along, strength.

void vertex() {
	vec3 to_eye = CAMERA_POSITION_WORLD - VERTEX;
	float far = length(to_eye);
	vec3 aside = normalize(cross(NORMAL, to_eye / max(far, 0.001)));
	float strong = 1.0;
	float wide = width * UV2.x;
	if (flickers > 1.5) {
		float turn = age * flickers;
		strong = floor(turn) == UV2.y ? 1.0 - 0.55 * fract(turn) : 0.0;
		strong *= 1.0 - 0.6 * age;
	} else {
		wide *= mix(1.0, 0.12, sqrt(age)); // The ray closes to a thread.
		strong = 1.0 - age * age;
	}
	wide = max(wide, far * 0.0035 * UV2.x); // Never thinner than can be seen.
	VERTEX += aside * UV.x * wide * step(0.001, strong);
	at = vec3(UV.x, UV.y, strong);
}

void fragment() {
	float across = abs(at.x);
	float core = smoothstep(0.24, 0.10, across);
	float halo = pow(max(1.0 - across, 0.0), 2.6);
	ALBEDO = (vec3(1.0) * core * 3.6 + edge * halo * 1.1) * at.z * smoothstep(0.0, 0.004, at.y);
}
