shader_type spatial;
render_mode cull_front, shadows_disabled;
// The line around each part of a character: a slightly larger copy turned inside out, in a deep tone of the part's own color.

#define SUIT_PARTS
#include "res://shaders/suit.gdshaderinc"

varying vec3 suit_place;
uniform vec3 base_color : source_color = vec3(1.0);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap;
uniform float line_width = 1.0; // In pixels on a 1080p screen.
uniform float cel_normals = 0.0; // 1 when the model carries light's own normals, which have no gaps at sharp edges.
uniform vec3 face_left = vec3(0.0); // Only for faces: seen from the side, the line of nose, lips and chin is a little stronger.
uniform vec3 line_tint : source_color = vec3(0.75, 0.55, 0.62);

void vertex() {
	vec2 flown = fly(VERTEX, NORMAL, UV2.x);
	suit_glow = flown.x;
	suit_loose = flown.y;
	suit_place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 out_from = mix(NORMAL, TANGENT, cel_normals);
	float away = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	// Godot turns the picture upside down while drawing, so this number can be negative: without abs the line grows inward and covers thin cloth.
	// The same width on screen up close, thinner far away so small figures do not turn black.
	float pixel = 2.0 * away / (abs(PROJECTION_MATRIX[1][1]) * 1080.0);
	float sideways = smoothstep(0.55, 0.95, abs(dot(normalize(CAMERA_POSITION_WORLD - suit_place), face_left)));
	VERTEX += normalize(out_from) * line_width * (1.0 + 0.6 * sideways) * min(pixel, 0.0035) * smoothstep(40.0, 6.0, away);
	// A little deeper than the part itself, so thin open cloth is never covered by its own line.
	VERTEX += normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz - VERTEX) * -0.006;
}

void fragment() {
	if (suit_gone(suit_place)) {
		discard;
	}
	vec3 color = base_color * texture(picture, UV).rgb;
	float strongest = max(max(color.r, color.g), max(color.b, 0.02));
	ALBEDO = pow(color / strongest, vec3(1.8)) * line_tint * mix(0.05, 0.20, strongest);
	ROUGHNESS = 0.75; // Tells finish.gdshader this is a character.
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * 0.6 / PI;
}
