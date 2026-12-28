shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// A puff of dust or a flying grain of sand. Light passes through it, so it never turns dark when the sun is behind it.

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D picture : source_color, repeat_disable;
uniform float melt = 0.5; // Metres over which it melts into whatever it touches. 0 for solid grains.
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	float turn = INSTANCE_CUSTOM.x;
	mat4 facing = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	facing = facing * mat4(vec4(cos(turn), -sin(turn), 0.0, 0.0), vec4(sin(turn), cos(turn), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	VERTEX *= length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

void fragment() {
	vec4 puff = texture(picture, UV) * COLOR;
	ALBEDO = tint.rgb * mix(0.68, 1.15, smoothstep(0.35, 1.0, puff.r)); // Lumps and hollows.
	ALPHA = puff.a * tint.a;
	if (melt > 0.0) {
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_texture, SCREEN_UV, 0.0).r, 1.0);
		ALPHA *= clamp((VERTEX.z - behind.z / behind.w) / melt, 0.0, 1.0);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.7 / PI;
}
