// Shared painterly lighting: soft color bands, a bright rim and drifting cloud shadows.
// Shaders that include this set band_jitter and cloud_shade in fragment().

global uniform float band_softness;
global uniform float rim_strength;
global uniform float cloud_shadow_strength;

uniform float translucency = 0.0;
uniform float rim_amount = 1.0;
uniform float glint = 0.0; // Sparkles where ripples catch the light.

varying float band_jitter;
varying float cloud_shade;

float cloud_shadow_at(sampler2D noise, vec2 ground, float time) {
	float cover = texture(noise, ground * 0.0021 + vec2(time * 0.0035, time * 0.002)).r;
	return 1.0 - smoothstep(0.5, 0.64, cover) * cloud_shadow_strength;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float tone = facing + band_jitter;
	float soft = band_softness;
	float first_band = smoothstep(-soft, soft, tone - 0.04);
	float second_band = smoothstep(-soft, soft, tone - 0.5);
	float lit = first_band * 0.68 + second_band * 0.32;

	float shade = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		shade = smoothstep(0.1, 0.9, ATTENUATION + band_jitter * 0.5) * cloud_shade;
	}
	// Thin things such as leaves and grass glow when the light is behind them.
	float behind = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0);
	lit += translucency * (0.3 + 1.2 * behind) * (1.0 - lit * 0.6);
	DIFFUSE_LIGHT += lit * shade * LIGHT_COLOR / PI;

	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	rim *= smoothstep(-0.35, 0.35, facing) * (0.35 + behind);
	SPECULAR_LIGHT += rim * rim_amount * rim_strength * shade * LIGHT_COLOR / PI;
	if (glint > 0.0) {
		float sparkle = smoothstep(0.99, 0.999, dot(NORMAL, normalize(LIGHT + VIEW)));
		SPECULAR_LIGHT += sparkle * glint * shade * LIGHT_COLOR / PI;
	}
}
