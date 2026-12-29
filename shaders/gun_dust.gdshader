shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Grains of gold, rust and pale dust that swirl in and become the parts of a gun. Each knows the spot where it lands
// (custom data: the spot, and which part) and follows that part while it hovers. The graphics card moves them all from `built`.

#include "res://shaders/gun_build.gdshaderinc"

varying flat vec3 tone;
varying flat float shines;

float dice(int id, float salt) {
	return speck(vec3(float(id) * 0.731 + salt, float(id % 97) + salt * 3.1, salt * 17.3 + 5.0));
}

vec3 path(vec3 target, int id, float u) {
	float around = dice(id, 1.0) * TAU;
	float reach = mix(0.16, 0.62, sqrt(dice(id, 2.0)));
	vec3 from = vec3(cos(around) * reach, sin(around) * reach - 0.12, mix(0.28, -0.85, dice(id, 3.0)));
	from.z = mix(from.z, target.z, 0.35);
	float come = clamp(u, 0.0, 1.0);
	come = come * come * (3.0 - 2.0 * come);
	float left = 1.0 - come;
	vec3 at = mix(from, target, come);
	// Around the barrel, slower as it closes in.
	float turn = left * mix(1.6, 3.4, dice(id, 4.0));
	at.y -= 0.04;
	at.xy = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * at.xy;
	at.y += 0.04;
	at += vec3(sin(u * 9.0 + around * 3.0), cos(u * 7.0 + around * 5.0), sin(u * 8.0 + around * 2.0)) * 0.03 * left * come * 2.0;
	return at;
}

void vertex() {
	int part = clamp(int(round(INSTANCE_CUSTOM.w)), 0, 95);
	float lands = parts[part].w + forms[part] * mix(0.05, 0.95, dice(INSTANCE_ID, 5.0));
	float trip = min(mix(0.16, 0.34, dice(INSTANCE_ID, 6.0)), lands);
	float u = (built - lands) / trip + 1.0;
	float size = smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(1.0, 1.10, u));
	if (size <= 0.0 || built >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0); // Behind the viewer.
	} else {
		vec3 unused = vec3(0.0, 1.0, 0.0);
		vec3 target = assemble(INSTANCE_CUSTOM.xyz, part, unused);
		vec3 now = (MODELVIEW_MATRIX * vec4(path(target, INSTANCE_ID, u), 1.0)).xyz;
		vec3 before = (MODELVIEW_MATRIX * vec4(path(target, INSTANCE_ID, u - 0.035), 1.0)).xyz;
		vec2 along = now.xy - before.xy;
		float went = length(along);
		along = went > 0.0001 ? along / went : vec2(1.0, 0.0);
		float kind = dice(INSTANCE_ID, 7.0);
		size *= mix(0.0022, 0.0058, pow(dice(INSTANCE_ID, 8.0), 2.0));
		size = max(size, -now.z * 0.0009 * step(0.0005, size)); // Never thinner than a pixel.
		vec2 wide = vec2(-along.y, along.x);
		VERTEX = now + vec3(along * VERTEX.x * clamp(went * 0.8, size, 0.045) + wide * VERTEX.y * size, 0.0);
		tone = kind < 0.45 ? GOLD_DUST : (kind < 0.82 ? RUST_DUST : vec3(0.60, 0.47, 0.32));
		// Flakes of gold catch the light as they tumble.
		float tumble = pow(0.5 + 0.5 * sin(u * 26.0 + kind * 90.0), 4.0);
		shines = kind < 0.45 ? 0.55 + 1.5 * tumble : (kind < 0.82 ? 0.55 : 0.22);
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = tone * 0.5;
	EMISSION = tone * shines;
	ALPHA = 1.0; // Drawn after the ink, which would put a dark line around every grain.
	SPECULAR = 0.0;
}
