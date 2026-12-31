// Shared by grass.gdshader and graphic_grass.gdshader.
// Grass and flowers: sways in gusts and bends away from the character's feet.
// Blades start in the exact color and light of the ground they stand on, and brighten toward the tip.
// COLOR is that ground color. INSTANCE_CUSTOM: ground slope x and z, how bright the tips are, how far wind bends it.
// COLOR.a is the tuft's place in line, 0 to 1. The last in line shrink away first in the distance.
// UV.y runs from root to tip. UV.x is 1 on seed heads.
// ROUGHNESS 0 tells the outline pass to leave these alone.

#ifdef CALM_MEADOW
#define SHINES_THROUGH
#endif
#include "res://shaders/paint_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"
#ifdef CALM_MEADOW
#include "res://shaders/graphic_meadow.gdshaderinc"
#endif

global uniform float wind_strength;
global uniform vec4 grass_press; // Where feet last touched the ground, and how hard they press.

uniform float reach = 70.0; // Metres to where the last grass stands.
uniform float grass_sway = 1.0; // How far gusts bend a calm meadow.
uniform bool rolling_wind = false; // Bends to the shared gusts of wind.gdshaderinc.
uniform float share = 1.0; // Less on lower graphics quality.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 world_position;
varying float gust;
varying vec3 ground_normal;
varying float brightness;
#ifdef CALM_MEADOW
varying vec3 patch_tone;
#endif

// The share of tufts still standing this far away. The same sum as `_standing` in map_grass.gd.
float standing(float away) {
	float left = mix(1.0, 0.36, smoothstep(14.0, 26.0, away));
	left = mix(left, 0.13, smoothstep(28.0, 52.0, away));
	return left * (1.0 - smoothstep(reach * 0.7, reach, away));
}

void vertex() {
	// Far off, tufts shrink into the ground one by one along a ragged line, and those left grow wider to fill the gaps.
	vec3 stem = MODEL_MATRIX[3].xyz;
	float ragged = clamp((textureLod(noise, stem.xz * 0.03, 0.0).r - 0.5) * 14.0, -5.0, 5.0);
	float left = standing(max(distance(stem, CAMERA_POSITION_WORLD) + ragged, 0.0));
	float grown = smoothstep(0.0, 0.08, left * share * 1.08 - COLOR.a);
	// Tufts that are not standing, or right in front of the camera where they would block the view, become a point.
	// Asked first, so they skip all the sums about wind and color below. A discard in fragment() would slow down all grass.
	if (grown <= 0.0 || distance(stem, CAMERA_POSITION_WORLD) < 1.5) {
		VERTEX = stem;
	} else {
		float tip = UV.y * UV.y;
		VERTEX = stem + (VERTEX - stem) * grown * vec2(min(inversesqrt(max(left, 0.1)), 2.2), 1.0).xyx;
		vec2 ground = VERTEX.xz;
		gust = textureLod(noise, ground * 0.012 - vec2(TIME * 0.035, TIME * -0.05), 0.0).r;
		float flutter = sin(TIME * 3.0 + ground.x * 1.3 + ground.y * 1.7) * 0.05;
		vec2 lean = vec2(0.45, 0.8) * ((gust - 0.35) * 0.9 + flutter) * wind_strength * INSTANCE_CUSTOM.a;
		if (rolling_wind) {
			vec2 wind = wind_at(noise, ground, TIME);
			gust = wind.x;
			lean = GUST_WAY * (0.03 + wind.x * 0.12 + (wind.y - 0.5) * 0.1 + flutter * 0.4) * wind_strength * INSTANCE_CUSTOM.a;
		}
#ifdef CALM_MEADOW
		vec2 wind = wind_at(noise, ground, TIME);
		gust = wind.x;
		float tall = max(VERTEX.y - stem.y, 0.2 * UV.y + 0.01);
		// Every blade bends as far as its own length allows, and ripples run through the gust.
		lean = GUST_WAY * (0.08 + wind.x * 0.46 + (wind.y - 0.5) * 0.42 + flutter) * grass_sway * wind_strength * INSTANCE_CUSTOM.a * tall;
#endif
		// Measured from the root, so a whole plant leans one way instead of being pulled apart.
		vec2 away = stem.xz - grass_press.xz;
		float near = 1.0 - smoothstep(0.2, 1.1, length(away));
		near *= 1.0 - smoothstep(0.5, 1.2, abs(stem.y - grass_press.y));
		lean += normalize(away + vec2(0.001)) * near * 0.6 * grass_press.w;
#ifdef CALM_MEADOW
		// Bent, not stretched: what goes sideways is taken off the height.
		lean *= tip;
		float shorter = inversesqrt(1.0 + dot(lean, lean) / (tall * tall));
		VERTEX.xz += lean * shorter;
		VERTEX.y -= tall * (1.0 - shorter);
#else
		VERTEX.xz += lean * tip;
		VERTEX.y -= dot(lean, lean) * tip * 0.4;
#endif
		world_position = VERTEX;
		brightness = INSTANCE_CUSTOM.b;
#ifdef CALM_MEADOW
		patch_tone = meadow_tone(noise, stem.xz, (INSTANCE_CUSTOM.b - 1.0) * 0.45, wind);
#endif
		vec2 slope = INSTANCE_CUSTOM.rg;
		// Leaning a little outward rounds each clump, more so toward the tips.
		ground_normal = vec3(slope.x, sqrt(max(1.0 - dot(slope, slope), 0.0)), slope.y);
#ifdef CALM_MEADOW
		ground_normal = fuller(ground_normal);
		// Upright blades face the wind. The more they bend, the more they turn their backs to the sky.
		vec3 back = ground_normal * (0.9 + wind.x * 0.3) + vec3(slope.x, 0.0, slope.y) - vec3(GUST_WAY.x, 0.0, GUST_WAY.y) * (0.35 - 0.12 * wind.x);
		sheen_normal = (VIEW_MATRIX * vec4(normalize(back), 0.0)).xyz;
#else
		ground_normal = normalize(ground_normal + normalize(MODEL_MATRIX[0].xyz) * 0.3 * UV.y);
#endif
	}
}

void fragment() {
	vec3 color = COLOR.rgb;
#ifdef CALM_MEADOW
	// Roots are the ground's own color. Tips are warmer and lighter, and let the sun through.
	float far_off = smoothstep(14.0, 48.0, length(VERTEX));
	float own = 1.0 + (UV.x - 0.4) * 0.45 * (1.0 - far_off * 0.7); // Every blade is a little different.
	color *= patch_tone * mix(vec3(mix(ROOT_SHADE, 0.95, far_off)), vec3(1.24, 1.18, 0.95) * brightness * own, smoothstep(0.0, 0.9, UV.y));
	through = UV.y * 0.75;
	sheen_here = UV.y * (0.45 + 0.25 * gust) * mix(1.0, 1.0 - snow_cover, 0.8);
	AO = mix(mix(0.65, 1.0, UV.y), 1.0, far_off);
	AO_LIGHT_AFFECT = 0.0;
#else
	float up_blade = smoothstep(0.0, 0.95, UV.y);
	color *= mix(vec3(0.78), vec3(1.34, 1.3, 1.02) * brightness, up_blade);
	color *= mix(vec3(1.0), vec3(1.45, 1.12, 0.8), step(0.9, UV.x));
	color += color * vec3(0.5, 0.4, 0.1) * smoothstep(0.5, 0.85, gust) * UV.y;
#endif
	color *= 1.0 - wetness * 0.28;
	color += color * wetness * smoothstep(0.8, 1.0, UV.y) * smoothstep(0.45, 0.75, gust) * 0.8;
	color = mix(color, SNOW_COLOR, snow_cover * mix(0.35, 0.9, UV.y));
	float contact;
	vec3 bounce;
	nearby_at(world_position, vec3(0.0, 1.0, 0.0), contact, bounce);
	ALBEDO = color * mix(contact, 1.0, UV.y * 0.45);
	EMISSION = color * bounce;
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(ground_normal, 0.0)).xyz);
	band_jitter = 0.0;
	cloud_shade = cloud_shadow_at(noise, world_position.xz, TIME);
}
