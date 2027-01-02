// Characters in clean cel shading: one crisp shadow in a richer tone of each color, a hard edge light and simplified normals.
// With cel at 0 they are drawn in watercolor and pencil instead, with pencil lines in a soft-edged shadow.
// Shared by ink.gdshader and ink_cut.gdshader.

#include "res://shaders/weather.gdshaderinc"
#ifdef METAL
#define SUIT_PARTS
#endif
#include "res://shaders/suit.gdshaderinc"

global uniform float band_softness;
global uniform float rim_strength;
#include "res://shaders/clouds.gdshaderinc"
#include "res://shaders/nearby.gdshaderinc"
global uniform float brush_strength;
global uniform vec3 water_sheen;

uniform vec3 base_color : source_color = vec3(1.0);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform float picture_brightness = 1.0;
uniform float picture_lift = 1.0; // Below 1 brightens dark parts more than light parts.
uniform float hatch_amount = 0.25; // How dark the pencil lines in the shade are.
uniform float hatch_spacing = 4.5; // Pixels between lines on a 1080p screen.
uniform float rim_amount = 1.0;
uniform float cel : hint_range(0.0, 1.0) = 0.0;
uniform float cel_normals = 0.0; // How much light follows its own clean normals, which finish_head.py keeps in TANGENT.
uniform vec3 shadow_hue : source_color = vec3(0.80, 0.74, 0.94); // What the shaded side leans toward.
uniform float shadow_light = 0.42; // How bright the shaded side is.
uniform float shadow_richness = 0.6; // How much purer colors get in the shade.
uniform float shadow_step = 0.0; // Metres the shadow is cast from behind the part, so it falls on other things and not on itself.
uniform float vividness = 1.15; // Color strength everywhere. 1 is as painted.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

#ifdef WOVEN
#include "res://shaders/fabric.gdshaderinc"
uniform sampler2D fabric_map : hint_default_black, filter_linear_mipmap; // Where each of three weaves lies: red, green, blue. Black has none.
uniform ivec3 weaves = ivec3(-1); // Which weave each color stands for (PaintKit.Fabric).
uniform vec3 weave_size = vec3(1.0);
uniform float weave_amount = 0.0;
varying vec2 weave_lean;
#endif

varying vec3 world_position;
varying flat vec2 anchor; // Where the character stands on screen, so the lines move along with them.
varying float edge_wobble;
varying float cloud_shade;
varying vec3 light_normal;
varying vec3 shape_seen; // The same, turned toward the viewer on the inside of thin cloth.
varying vec3 shade_tint;
#ifdef VERTEX_PAINT
varying vec4 painted; // Things without pictures keep their color, and how shiny they are, in their corners.
varying vec3 build_place; // They can also come together from dust (gun_build.gdshaderinc).
varying vec4 build_state;
#endif
#ifdef METAL
uniform float metal_shine = 1.0;
uniform vec3 glow_light = vec3(0.0); // Parts that shine by themselves: how strongly, in their painted color.
varying float polish; // How shiny this spot is, from the picture.
uniform sampler2D bumps : hint_default_white, filter_linear_mipmap_anisotropic; // Cut lines, screws and woven parts, if the character has them.
uniform float bump_amount = 0.0;
varying vec3 bump_seen; // Which way the metal faces, bumps and all. NORMAL stays plain, or every small line would get an outline.
#include "res://shaders/picture_ways.gdshaderinc"
#endif
#ifdef HAIR
uniform vec3 depth_color : source_color = vec3(0.48, 0.32, 0.29); // What the hair tends toward where locks overlap.
varying flat vec3 up_seen;
#endif
#ifdef EYE
uniform float iris_depth = 0.0; // How deep the iris seems to lie. Only irises have any; 0 also leaves the painted lights alone.
uniform float eye_shine = 1.0; // How lively the lights in the eyes are.
uniform vec3 face_ahead = vec3(0.0, 0.0, 1.0);
uniform vec3 face_left = vec3(1.0, 0.0, 0.0);
varying vec2 slant; // Where the viewer is from this eye: to the character's left, and up.

// Every built face has its irises in the same two ovals of the picture. 1 is the rim.
const vec2 IRIS_MIDDLE = vec2(0.25, 0.508);
const vec2 IRIS_SIZE = vec2(0.111, 0.250);

float round_light(vec2 at, vec2 middle, vec2 size) {
	float reach = length((at - middle) / size);
	return smoothstep(1.0 + fwidth(reach), 1.0 - fwidth(reach), reach);
}

vec4 living_iris(vec2 uv) {
	vec2 middle = vec2(IRIS_MIDDLE.x + step(0.5, uv.x) * 0.5, IRIS_MIDDLE.y);
	vec2 at = (uv - middle) / IRIS_SIZE;
	float inside = clamp(1.0 - dot(at, at), 0.0, 1.0);
	// The deeper parts in the middle drift toward the viewer, while the rim stays where it is.
	vec2 look = at - vec2(slant.x, -slant.y) * iris_depth * inside;
	// The painted lights are taken out: the other half of the iris is the same without them.
	if (length((look - vec2(-0.36, -0.24)) / vec2(0.36, 0.30)) < 1.0 || length((look - vec2(0.38, 0.43)) / vec2(0.22, 0.20)) < 1.0) {
		look.x = -look.x;
	}
	vec4 seen = textureGrad(picture, middle + look * IRIS_SIZE, dFdx(uv), dFdy(uv));
	vec2 glide = -vec2(slant.x, -slant.y) * 0.34 * eye_shine;
	float flare = 0.5 + 0.5 * sin(slant.x * 7.0 + slant.y * 5.0 + 0.6);
	float light = round_light(at, vec2(-0.36, -0.24) + glide, vec2(0.23, 0.20));
	light = max(light, 0.85 * round_light(at, vec2(0.38, 0.43) + glide * 0.6, vec2(0.12, 0.11) * mix(1.0, 0.55 + 0.95 * flare, eye_shine)));
	light = max(light, 0.6 * flare * eye_shine * round_light(at, vec2(-0.20, 0.60) + glide * 0.4, vec2(0.075, 0.065)));
	seen.rgb = mix(seen.rgb, vec3(1.0), light);
	return seen;
}
#endif
#ifdef FACE
uniform sampler2D face_form : hint_default_black, filter_linear_mipmap_anisotropic;
uniform sampler2D hair_shade : hint_default_black, filter_linear_mipmap; // The fringe's shadow for a light from the left, ahead and the right.
uniform sampler2D face_light : hint_default_white, filter_linear_mipmap;
uniform float face_depth = 1.0; // How strongly the features are painted in.
uniform vec3 face_ahead = vec3(0.0, 0.0, 1.0); // Where the face looks, in the world.
uniform vec3 face_left = vec3(1.0, 0.0, 0.0); // The character's own left.
varying flat vec3 ahead;
varying flat vec3 left;
varying vec3 fringe;
varying vec2 stays_lit; // How far a light can go around before this spot is in shade: from the left, from the right.
#endif

void vertex() {
#ifdef VERTEX_PAINT
	painted = COLOR;
	int part = int(round(UV.x));
	build_place = VERTEX;
	build_state = state_of(part);
	UV = vec2(VERTEX.z, VERTEX.x + VERTEX.y) * 2.5;
	mat3 swing = hang(VERTEX, mat3(MODEL_MATRIX), TIME);
	VERTEX = KNOT + swing * (VERTEX - KNOT);
	NORMAL = swing * NORMAL;
	VERTEX = assemble(VERTEX, part, NORMAL);
#endif
#ifdef SUIT_PARTS
	vec2 flown = fly(VERTEX, NORMAL, UV2.x);
	suit_glow = flown.x;
	suit_loose = flown.y;
#endif
#ifdef HAIR
	up_seen = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
#endif
#ifdef EYE
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	slant = vec2(dot(to_eye, face_left), dot(to_eye, cross(face_ahead, face_left)));
	// On the far side of the nose, from about 47 degrees on, it sinks into the head.
	float far_side = -atan(slant.x, dot(to_eye, face_ahead)) * (UV.x > 0.5 ? 1.0 : -1.0);
	VERTEX -= inverse(mat3(MODEL_MATRIX)) * face_ahead * 0.035 * smoothstep(0.82, 0.98, far_side);
#endif
	if (IN_SHADOW_PASS) {
		VERTEX -= normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 1.0, 0.0)).xyz) * shadow_step;
	}
	light_normal = normalize(MODELVIEW_NORMAL_MATRIX * mix(NORMAL, TANGENT, cel_normals));
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 middle = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + vec3(0.0, 1.0, 0.0), 1.0);
	anchor = middle.xy / max(middle.w, 0.01) * 0.5 + 0.5;
#ifdef FACE
	ahead = normalize(mat3(VIEW_MATRIX) * face_ahead);
	left = normalize(mat3(VIEW_MATRIX) * face_left);
#endif
}

// One set of slightly uneven, broken pencil lines.
float pencil(vec2 at, float angle, float width) {
	vec2 along = vec2(cos(angle), sin(angle));
	float across = dot(at, vec2(-along.y, along.x)) + (texture(noise, at * 0.004).r - 0.5) * 3.0;
	float line = floor(across);
	float chance = fract(sin(line * 12.9898) * 43758.5453);
	float gaps = smoothstep(0.15, 0.45, fract(dot(at, along) * 0.06 + chance * 7.0) + chance * 0.35);
	return smoothstep(1.0 - width, 1.0, abs(fract(across) - 0.5) * 2.0) * gaps * (0.55 + 0.45 * chance);
}

void fragment() {
	if (suit_gone(world_position)) {
		discard;
	}
#ifdef VERTEX_PAINT
	vec4 paint = vec4(painted.rgb * painted.rgb, painted.a);
	if (empty_at(build_place, build_state)) {
		discard;
	}
	float turned = turned_at(build_place, build_state);
#else
	vec4 paint = texture(picture, UV);
#ifdef EYE
	if (iris_depth > 0.0) {
		paint = living_iris(UV);
	}
#endif
#endif
#ifdef CUT_OUT
	if (paint.a < 0.35) {
		discard;
	}
#endif
	vec3 color = base_color * pow(paint.rgb, vec3(picture_lift)) * picture_brightness;
#ifdef HAIR
	color *= mix(vec3(1.0), depth_color, smoothstep(0.1, 0.9, UV2.x)) * mix(0.94, 1.05, UV2.y);
#endif
	float wash = texture(brush, UV * 1.3).r - 0.5;
	color *= 1.0 + wash * mix(0.22, 0.05, cel) * brush_strength;
#ifdef WOVEN
	// UV2 is the place on the cloth in metres, threads up and down each garment (tools/character_kit/fabric.py).
	cloth = vec4(0.0);
	warp_way = vec3(0.0, 1.0, 0.0);
	weft_way = vec3(1.0, 0.0, 0.0);
	weave_lean = vec2(0.0);
	if (weave_amount > 0.0) {
		vec3 share = texture(fabric_map, UV).rgb;
		int which = share.r >= max(share.g, share.b) ? 0 : (share.g >= share.b ? 1 : 2);
		float here = smoothstep(0.35, 0.65, share[which]) * weave_amount;
		int kind = weaves[which];
		vec2 run = dFdx(UV2);
		vec2 fall = dFdy(UV2);
		vec3 right;
		vec3 up_way;
		if (here > 0.0 && kind >= 0 && picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, run, fall, right, up_way)) {
			float size = 1.0 / (FABRIC_WIDTH[kind] * weave_size[which]);
			vec4 seen = textureGrad(fabrics, vec3(UV2 * size, float(kind)), run * size, fall * size);
			weave_lean = (seen.rg * 2.0 - 1.0) * here;
			color *= max(1.0 + (seen.b - 0.5) * 1.15 * here, 0.0);
			warp_way = normalize(up_way);
			weft_way = normalize(right);
			cloth = cloth_of(kind, seen.a);
			cloth.xz *= here;
		}
	}
#endif
	color = max(mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, mix(0.94, vividness, cel)), vec3(0.0));

#ifdef FACE
	vec4 form = texture(face_form, UV); // Shade, flush, lines and highlights.
	color *= mix(vec3(1.0), vec3(0.70, 0.45, 0.38), form.r * face_depth);
	color *= mix(vec3(1.0), vec3(0.98, 0.60, 0.54), form.g * face_depth);
	// Thin lines nearly vanish when the face is seen from the side, so there they are drawn more firmly.
	float sideways = smoothstep(0.55, 0.95, abs(dot(normalize(VIEW), left)));
	color = mix(color, color * vec3(0.20, 0.09, 0.09), pow(form.b, mix(1.0, 0.5, sideways)));
	color = mix(color, vec3(1.0, 0.95, 0.88), form.a * 0.65 * face_depth);
	fringe = texture(hair_shade, UV).rgb;
	stays_lit = vec2(texture(face_light, UV).r, texture(face_light, vec2(1.0 - UV.x, UV.y)).r);
#endif

	shape_seen = light_normal;
#ifndef HAIR
	if (!FRONT_FACING) {
		shape_seen = -light_normal;
	}
#endif
	float upward = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
#ifdef METAL
	bump_seen = normalize(NORMAL); // Smoothed edges stretch it a little, and a highlight would turn that into white dots.
	if (bump_amount > 0.0) {
		vec3 across;
		vec3 up_picture;
		if (picture_ways(dFdx(VERTEX), dFdy(VERTEX), NORMAL, dFdx(UV), dFdy(UV), across, up_picture)) {
			vec3 lean = texture(bumps, UV).rgb * 2.0 - 1.0;
			float calm = bump_amount * (1.0 - smoothstep(6.0, 16.0, length(VERTEX))); // Far away, small bumps would only sparkle.
			bump_seen = normalize(NORMAL + (normalize(across) * lean.x + normalize(up_picture) * -lean.y) * calm);
			shape_seen = bump_seen;
		}
	}
	// Metal mirrors a simple painted world: pale sky, a bright horizon, a dark band of land below it.
	// It is mixed into the paint, so it dims at night and in the shade like everything else.
	polish = paint.a * metal_shine;
	vec3 mirrored = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, bump_seen), 0.0)).xyz;
	float height = mirrored.y + (texture(brush, UV * 2.3).r - 0.5) * 0.10 + mirrored.x * 0.12;
	float sky = smoothstep(-0.04, 0.07, height);
	float horizon = sky * (1.0 - smoothstep(0.10, 0.34, height));
	float land = (1.0 - sky) * smoothstep(-0.62, -0.10, height);
	float glint = smoothstep(0.52, 0.58, height) * (1.0 - smoothstep(0.70, 0.78, height));
	vec3 world = vec3(0.74, 0.83, 0.95) * mix(0.72, 0.96, sky) + vec3(0.72, 0.69, 0.62) * horizon + vec3(0.34, 0.35, 0.36) * glint - vec3(0.36, 0.34, 0.30) * land;
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
#ifdef GLASS
	// Dark tinted glass: its own color deep inside, and the world lying on top, strongest at the edges.
	float panes = smoothstep(0.30, 0.33, mirrored.y) * (1.0 - smoothstep(0.62, 0.65, mirrored.y)) * smoothstep(0.16, 0.19, abs(fract(atan(mirrored.x, mirrored.z) * 0.9549 + 0.2) - 0.5));
	color = color * (0.6 + 0.5 * clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0)) + max(world, vec3(0.0)) * (0.015 + 0.26 * grazing) + vec3(0.62, 0.70, 0.78) * panes * 0.10;
#else
	color = mix(color, color * world, clamp(polish, 0.0, 1.0)) + color * polish * grazing * 0.45 * sky;
#endif
#endif
	vec3 shine = vec3(0.0);
	if (wetness > 0.0) {
		color = mix(color, color * color * 0.55 + color * 0.38, wetness * 0.5);
		shine = water_sheen * wetness * 0.5 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.35;
	}
	if (snow_cover > 0.0) {
		float settled = smoothstep(0.0, 0.22, upward + (texture(noise, UV * 3.0).r - 0.5) * 0.5 - mix(1.25, 0.6, snow_cover)) * 0.45;
		color = mix(color, SNOW_COLOR, settled);
	}

	float screen = VIEWPORT_SIZE.y / 1080.0;
	vec2 at = (SCREEN_UV - anchor) * VIEWPORT_SIZE / (hatch_spacing * max(screen, 0.7));
	// The hand presses harder in some places than others, so the lines come and go.
	float lines = pencil(at, -0.95, 0.8) * mix(0.25, 1.0, smoothstep(0.35, 0.65, texture(noise, at * 0.011 + 0.4).r));
	// Lines sit in the light that shade is made of, so they fade away where the sun falls.
	float near = 1.0 - smoothstep(3.0, 10.0, length(VERTEX));
	AO = (1.0 - clamp(lines, 0.0, 1.0) * hatch_amount * near) * mix(1.0, 0.72, cel); // Less sky light, so shade keeps its own color.
	float strongest = max(max(color.r, color.g), max(color.b, 0.02));
	shade_tint = mix(vec3(1.0), color / strongest, shadow_richness) * shadow_hue * shadow_light;
	AO_LIGHT_AFFECT = 0.0;
	ALBEDO = max(color, vec3(0.0));
	EMISSION = max(shine, vec3(0.0)) + suit_shine(world_position);
	EMISSION += ALBEDO * glow_at(world_position, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)) * 0.7;
#ifdef VERTEX_PAINT
	float real = smoothstep(0.0, 0.05, turned);
	ALBEDO = mix(dust_color(build_place) * (0.45 + 0.4 * grain_at(build_place)), ALBEDO, real);
	polish *= real;
	EMISSION += dust_glow(build_place, build_state, turned);
#endif
#ifdef METAL
	EMISSION += max(color, vec3(0.0)) * glow_light;
#endif
	ROUGHNESS = 0.75; // Tells finish.gdshader to keep the fine lines.
	SPECULAR = 0.0;
	edge_wobble = (texture(noise, UV * 4.0).r - 0.5) * 0.16 * (1.0 - cel);
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}

void light() {
#ifdef METAL
	vec3 shape = normalize(mix(bump_seen, shape_seen, cel_normals));
#else
	vec3 shape = normalize(mix(NORMAL, shape_seen, cel_normals));
#endif
	float facing = dot(shape, LIGHT);
#ifdef WOVEN
	// Threads that lean toward the light stay lit a little longer, so the edge of a shadow frays along the weave.
	facing += dot(warp_way * weave_lean.y + weft_way * weave_lean.x, LIGHT) * 0.35;
#endif
	float soft = mix(clamp(band_softness * 0.4, 0.02, 0.2), 0.035, cel);
	float lit = smoothstep(-soft, soft, facing + edge_wobble - 0.08);
	float shade = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		shade = smoothstep(mix(0.25, 0.38, cel), mix(0.75, 0.62, cel), ATTENUATION + edge_wobble) * cloud_shade;
	}
#ifdef FACE
	// Which way around the head the light stands, and whether it has passed the place where this spot goes dark.
	vec2 around = vec2(dot(LIGHT, left), dot(LIGHT, ahead));
	float turned = atan(abs(around.x), around.y) / PI;
	float from_left = smoothstep(-0.12, 0.12, around.x); // Both sides blend when the light is straight ahead.
	float room = mix(stays_lit.y, stays_lit.x, from_left) - turned + edge_wobble * 0.08;
	// Light passes a little way into skin, so the edge of the shade glows warm: red reaches furthest.
	vec3 skin_lit = mix(smoothstep(vec3(-0.036, -0.026, -0.024), vec3(0.028, 0.031, 0.032), vec3(room)),
			smoothstep(vec3(-0.018, -0.010, -0.009), vec3(0.008, 0.011, 0.012), vec3(room)), cel);
	skin_lit = mix(vec3(lit), skin_lit, smoothstep(0.12, 0.35, length(around))); // A light right overhead has no side.
	skin_lit *= mix(0.80 + 0.14 * cel, 1.0, smoothstep(-0.1, 0.85, facing)); // Cheeks and brow still turn away softly.
	skin_lit += vec3(0.036, 0.026, 0.026) * (1.0 - skin_lit) * (1.0 - cel);
	float aside = clamp(around.x / max(length(around), 0.001) * 1.6, -1.0, 1.0);
	float hair_over = mix(fringe.g, aside > 0.0 ? fringe.r : fringe.b, abs(aside));
	vec3 lit_color = mix(vec3(lit), skin_lit, face_depth) * (1.0 - hair_over * cel);
#else
	vec3 lit_color = vec3(lit);
#endif
	if (LIGHT_IS_DIRECTIONAL) {
		// The shaded side is not only darker: it gets a deeper, purer tone of its own. Less so out of the sun altogether.
		vec3 deep = shade_tint * mix(0.45, 1.0, shade) * cel;
		vec3 full = lit_color * shade;
		vec3 calm = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.3, 0.59, 0.11))), 0.7); // A red sun does not make red shadows.
		DIFFUSE_LIGHT += (full * LIGHT_COLOR + deep * (vec3(1.0) - full) * calm) / PI;
	} else {
		DIFFUSE_LIGHT += lit_color * shade * LIGHT_COLOR / PI;
	}
	float behind = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * smoothstep(-0.35, 0.35, facing) * (0.35 + behind);
#ifdef METAL
	// A crisp highlight with a soft halo around it.
	float catches = clamp(dot(normalize(bump_seen), normalize(LIGHT + VIEW)), 0.0, 1.0);
	SPECULAR_LIGHT += (smoothstep(0.970, 0.982, catches) * 0.55 + pow(catches, 26.0) * 0.30) * polish * smoothstep(0.0, 0.15, facing) * shade * LIGHT_COLOR / PI;
#endif
	// In cel shading the edge light is a clean band in a pale tone of the thing's own color.
	float edge = 1.0 - clamp(dot(shape, VIEW), 0.0, 1.0);
	float band = smoothstep(0.66, 0.70, edge) * smoothstep(0.05, 0.12, facing) * (0.30 + behind);
	SPECULAR_LIGHT += mix(vec3(rim), band * mix(ALBEDO, vec3(1.0), 0.35), cel) * rim_amount * rim_strength * shade * LIGHT_COLOR / PI;
#ifdef WOVEN
	if (cloth.y > 0.0) {
		vec2 threads = cloth_shine(shape, LIGHT, VIEW);
		SPECULAR_LIGHT += (threads.x * mix(ALBEDO, vec3(1.0), 0.3) + threads.y * mix(ALBEDO, vec3(1.0), 0.12)) * lit * shade * LIGHT_COLOR / PI;
	}
#endif
#ifdef HAIR
	// A zigzag band of shine lies around the head, a little above where light and eye meet halfway.
	vec3 halfway = normalize(LIGHT + VIEW);
	float around_head = atan(dot(shape, cross(up_seen, halfway)), dot(shape, halfway));
	float zigzag = (abs(fract(around_head * 3.1) - 0.5) - 0.25) * 0.11 + (abs(fract(around_head * 7.3 + 0.4) - 0.5) - 0.25) * 0.07;
	float height = dot(shape, up_seen) - dot(halfway, up_seen) + zigzag;
	float reach = 1.0 - smoothstep(0.35, 0.75, abs(around_head)); // Thinner toward its ends.
	float shine_band = smoothstep(0.0, 0.012, 0.055 * reach - abs(height - 0.10)) * step(0.01, reach) * (1.0 - smoothstep(0.84, 0.89, UV2.x)); // Never on roots that lie deep in the shade of other hair.
	SPECULAR_LIGHT += shine_band * cel * 0.26 * mix(ALBEDO, vec3(1.0), 0.25) * lit * shade * LIGHT_COLOR / PI;
#endif
}
