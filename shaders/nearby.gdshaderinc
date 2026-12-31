#ifndef NEARBY_INCLUDED
#define NEARBY_INCLUDED
// What stands and lies close by: soft shade where things touch the ground, and sunlight thrown back by the ground
// and by sunlit cliffs. MapNearby bakes it for maps that ask for it. Everything painted asks the same questions here.

global uniform sampler2D land_map : repeat_disable, filter_linear; // The ground's color, and its height in alpha.
global uniform sampler2D nearby_map : repeat_disable, filter_linear; // Red: shade from things. Green and blue: the way a cliff faces. Alpha: how near it is.
global uniform vec4 nearby_area; // West and north edge, and 1 / size. All 0 on maps without it.
global uniform vec3 nearby_wall; // The color of the cliffs.
global uniform vec4 nearby_light; // The sunlight, and in alpha how strong contact shade is.
global uniform vec4 nearby_sun; // The way to the sun, and in alpha how strong bounced light is.
global uniform vec4 nearby_feet; // Where the player stands, and how firmly.

global uniform sampler2D glow_map : repeat_disable, filter_linear; // The light of windows, signs and furnaces, and how high it hangs. Made by MapGlow.
global uniform float glow_share; // How much the map wants of it. 0 on maps without it.
global uniform vec2 glow_air; // How dark it is out, and how hard it rains.

// The light of lamps, signs, furnaces and windows nearby, to add times the surface's color.
vec3 glow_at(vec3 place, vec3 normal) {
	vec2 uv = (place.xz - nearby_area.xy) * nearby_area.zw;
	if (glow_share * glow_air.x <= 0.0 || nearby_area.z <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return vec3(0.0);
	}
	vec4 here = textureLod(glow_map, uv, 0.0);
	float much = max(here.r, max(here.g, here.b));
	if (much < 0.003) {
		return vec3(0.0);
	}
	// It comes from where the picture gets brighter.
	const float STEP = 0.8;
	vec3 east = textureLod(glow_map, uv + vec2(STEP * nearby_area.z, 0.0), 0.0).rgb;
	vec3 south = textureLod(glow_map, uv + vec2(0.0, STEP * nearby_area.w), 0.0).rgb;
	vec2 rise = vec2(max(east.r, max(east.g, east.b)), max(south.r, max(south.g, south.b))) - much;
	vec2 way = rise / (length(rise) + much * 0.12 + 0.002);
	float faces = clamp(0.28 + 0.62 * max(normal.y, 0.0) + 0.75 * dot(normal.xz, way), 0.0, 1.1);
	// It falls down from its lamp, and only a little of it goes up.
	faces *= 1.0 - smoothstep(0.2, 2.8, place.y - here.a);
	return here.rgb * faces * glow_share * glow_air.x * (1.0 + glow_air.y * 0.8 * smoothstep(0.6, 0.95, normal.y));
}

// `shade` is what is left of the light where things meet, 1 being all of it. `bounce` is light to add, times the surface's color.
void nearby_at(vec3 place, vec3 normal, out float shade, out vec3 bounce) {
	shade = 1.0;
	bounce = glow_at(place, normal);
	vec2 uv = (place.xz - nearby_area.xy) * nearby_area.zw;
	if (nearby_area.z <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return;
	}
	vec4 land = textureLod(land_map, uv, 0.0);
	vec4 near = textureLod(nearby_map, uv, 0.0);
	float above = max(place.y - land.a, 0.0);
	if (above > 12.0) {
		return;
	}
	// The ground near a thing is darker, and so is the foot of anything that stands on it.
	float upright = 1.0 - smoothstep(0.2, 0.8, normal.y);
	float dark = near.r * exp(-above * 2.2) * mix(1.0, 0.6, upright);
	dark = max(dark, upright * 0.6 * exp(-above * 3.2));
	vec3 from_feet = place - nearby_feet.xyz;
	dark = max(dark, 0.75 * nearby_feet.w * (1.0 - smoothstep(0.12, 0.62, length(from_feet.xz))) * (1.0 - smoothstep(0.1, 0.5, abs(from_feet.y))) * (1.0 - upright));
	shade = 1.0 - dark * nearby_light.a;
	// Sunlit ground lights whatever leans over it or stands on it.
	float under = 0.5 - 0.5 * normal.y;
	vec3 thrown = land.rgb * under * exp(-above * 0.55) * max(nearby_sun.y, 0.0) * 1.5;
	// A sunlit cliff warms the ground and trees in front of it.
	vec2 way = near.gb * 2.0 - 1.0;
	float sunny = max(dot(way, nearby_sun.xz), 0.0) * near.a;
	thrown += nearby_wall * sunny * (0.55 - 0.45 * dot(normal.xz, way)) * exp(-above * 0.12) * 0.5;
	bounce += thrown * nearby_light.rgb * nearby_sun.a;
}
#endif
