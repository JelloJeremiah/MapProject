shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The searchlights of Oreskos: long cones of light that lean and sweep by themselves.
// INSTANCE_CUSTOM: where in its swing each one starts, how fast it sweeps, how far it leans, how bright it is.

uniform float strength = 0.0; // The map lights them only at night.
uniform float long_way = 420.0; // How far a beam reaches, in the city's metres.

varying float along;
varying float bright;

void vertex() {
	along = clamp(VERTEX.y / long_way, 0.0, 1.0);
	bright = INSTANCE_CUSTOM.w;
	float when = TIME * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x * TAU;
	float side = sin(when) * INSTANCE_CUSTOM.z;
	float front = 0.12 + sin(when * 0.63 + 1.7) * INSTANCE_CUSTOM.z * 0.4;
	mat3 lean = mat3(vec3(cos(side), sin(side), 0.0), vec3(-sin(side), cos(side), 0.0), vec3(0.0, 0.0, 1.0));
	mat3 nod = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(front), sin(front)), vec3(0.0, -sin(front), cos(front)));
	VERTEX = lean * nod * VERTEX;
	NORMAL = lean * nod * NORMAL;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float soft = facing * facing; // Brightest down the middle, nothing at the edges.
	float fade = pow(clamp(1.0 - along, 0.0, 1.0), 1.5) * smoothstep(0.0, 0.015, along) + 0.5 * smoothstep(0.05, 0.0, along);
	ALBEDO = COLOR.rgb * strength * bright * soft * fade;
}
