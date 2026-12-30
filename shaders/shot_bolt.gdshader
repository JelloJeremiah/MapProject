shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// A shot on its way (scripts/shots/shot_bolt.gd): a hot tip like a tracer bullet, and behind it a line that thins out or turns to smoke.
// The mesh is only a row of points. UV.x is the side, UV.y how far along the way from the gun to the tip.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 edge : source_color = vec3(1.0, 0.5, 0.1);
uniform vec3 smoke_color : source_color = vec3(0.4);
uniform float smoke = 0.3; // How much of the trail is smoke, dust or fumes rather than light.
uniform float hole = 0.0; // 1 makes the middle swallow light instead of giving it.
uniform float width = 0.16;
uniform float bolt = 5.0; // Length of the hot tip, in metres.
uniform float speed = 240.0;
uniform float life = 0.5; // Seconds the trail stays in the air.
instance uniform vec3 start = vec3(0.0);
instance uniform vec3 tip = vec3(0.0);
instance uniform float ended = 0.0; // Seconds since it hit.

varying vec4 at; // Side in metres, metres along, seconds since the tip passed here, strength of the tip.
varying float half_width;
varying float thick; // Of the line of light.

void vertex() {
	vec3 way = tip - start;
	float far_along = length(way);
	way /= max(far_along, 0.001);
	float along = far_along * UV.y;
	float behind = far_along - along;
	float passed = behind / speed + ended;
	float hot = exp(-behind / bolt) * (1.0 - smoothstep(0.0, 0.07, ended));
	vec3 place = start + way * along;
	vec3 to_eye = CAMERA_POSITION_WORLD - place;
	float far = length(to_eye);
	vec3 aside = normalize(cross(way, to_eye / max(far, 0.001)));
	thick = max(width * mix(0.35, 1.0, hot), far * 0.0035); // Never thinner than can be seen.
	half_width = (thick + smoke * 0.34 * sqrt(passed)) * smoothstep(0.0, 0.5, behind + ended * 20.0);
	place.y += smoke * passed * 0.25;
	VERTEX = place + aside * UV.x * half_width;
	at = vec4(UV.x * half_width, along, passed, hot);
}

void fragment() {
	float off = abs(at.x) / max(thick, 0.001);
	float core = smoothstep(0.34, 0.12, off);
	float halo = pow(max(1.0 - off, 0.0), 2.4);
	float old = clamp(at.z / life, 0.0, 1.0);
	float left = (1.0 - old) * (1.0 - old);
	float strength = at.w + left * mix(0.55, 0.25, smoke);
	float across = abs(at.x) / max(half_width, 0.001);
	float grain = texture(noise, vec2(at.y * 0.23, at.x * 0.7 + at.z * 0.3)).r;
	float cloud = smoothstep(old * 0.75, old * 0.75 + 0.22, grain * (1.0 - across * across) + 0.12) * (1.0 - across) * smoke * (1.0 - old);
	float swallowed = hole * core * clamp(strength * 1.6, 0.0, 1.0);
	float from_gun = smoothstep(0.0, 0.5, at.y);
	ALPHA = clamp(max(cloud, swallowed), 0.0, 1.0) * from_gun;
	ALBEDO = (mix(vec3(1.0), edge, 0.15) * core * 3.8 * (1.0 - hole) + edge * halo * 1.6) * strength * from_gun + smoke_color * cloud * (1.0 - swallowed) * from_gun;
}
