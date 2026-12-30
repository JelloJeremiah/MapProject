// The broken face of rock, from pictures made by tools/material_kit/make_crags.py. rock_form.gd shapes the rock from the same ones.
// Three sizes work together: the shape itself, the breaks in here (from a room down to a fist), and the grain of the rock material.

uniform sampler2DArray crag_form : repeat_enable, filter_linear_mipmap_anisotropic; // Height, tint, openness, cracks.
uniform sampler2DArray crag_lean : repeat_enable, filter_linear_mipmap_anisotropic; // Which way each spot leans, along and up.
uniform int crag_kind = 0; // 0 jointed mountain rock, 1 level layers.
uniform float crag_dip = 0.17; // How much the layers climb.
uniform float crag_size = 1.0; // Tall walls break into larger pieces. The same number shapes them (see rock_form.gd).
uniform bool crag_loose = false; // Pieces that lie about: the breaks wrap around them.
uniform float damp_rock = 0.5; // Dark streaks where water runs down.

const float CRAG_WIDE = 32.0; // The same as in rock_form.gd.
const float CRAG_TALL = 16.0;
const float CRAG_STEEPEST = 2.5; // The same as in make_crags.py.

struct Crag {
	vec4 form;
	vec3 tilt; // In world directions, like Skin.tilt.
};

Crag crag_at(vec3 place, vec3 facing, vec2 on_face, vec3 face_right, vec3 face_up, float away) {
	vec2 at = on_face;
	vec3 right = face_right;
	vec3 up = face_up;
	if (crag_loose) {
		vec3 sides = abs(facing);
		if (sides.y > max(sides.x, sides.z)) {
			at = place.xz;
			right = vec3(1.0, 0.0, 0.0);
			up = vec3(0.0, 0.0, 1.0);
		} else if (sides.x > sides.z) {
			at = place.zy + 9.0;
			right = vec3(0.0, 0.0, 1.0);
			up = vec3(0.0, 1.0, 0.0);
		} else {
			at = place.xy + 21.0;
			right = vec3(1.0, 0.0, 0.0);
			up = vec3(0.0, 1.0, 0.0);
		}
	}
	at.y += at.x * crag_dip;
	vec3 spot = vec3(at / vec2(CRAG_WIDE, CRAG_TALL) / crag_size, float(crag_kind));
	Crag found;
	found.form = texture(crag_form, spot);
	vec2 lean = (texture(crag_lean, spot).rg * 2.0 - 1.0) * CRAG_STEEPEST;
	if (crag_size > 1.3) {
		// The faces of large breaks are broken again, by smaller ones that fade before they could shimmer.
		float fine = 1.0 - smoothstep(35.0, 120.0, away);
		if (fine <= 0.0) {
			found.tilt = -(right * lean.x + up * lean.y);
			return found;
		}
		vec3 closer = vec3(at / vec2(CRAG_WIDE, CRAG_TALL) * vec2(-0.85, 0.85) + 0.37, float(crag_kind));
		vec4 small = texture(crag_form, closer);
		lean += (texture(crag_lean, closer).rg * vec2(-2.0, 2.0) + vec2(1.0, -1.0)) * CRAG_STEEPEST * 0.5 * fine;
		found.form.g = mix(found.form.g, small.g, 0.3 * fine);
		found.form.b = clamp(found.form.b + (small.b - 0.5) * 0.55 * fine, 0.0, 1.0);
		found.form.a *= mix(1.0, small.a, 0.6 * fine);
	}
	found.tilt = -(right * lean.x + up * lean.y);
	return found;
}
