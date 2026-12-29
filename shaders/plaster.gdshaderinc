// Old plaster, shared by the building kit (paint_surface.gdshaderinc) and Granvale (grunge.gdshader): how it falls off
// a wall in patches, and how its thin white skin wears down to the sandy undercoat.
// Before including this, define the uniforms `noise`, `crumble` and `plaster_wear`.

const float PLASTER_THICK = 0.013; // Metres of plaster over the wall behind it.

// Above 0 where plaster has come off a wall, by how far into the hole. Big ragged patches with a chipped edge.
float plaster_gone(vec2 at) {
	float broad = textureLod(noise, at * 0.085 + 0.31, 0.0).r * 0.72 + textureLod(noise, at * 0.31 + 0.7, 0.0).r * 0.28;
	float chips = textureLod(noise, at * 1.7, 0.0).r - 0.5;
	return broad + chips * 0.07 - mix(0.80, 0.42, crumble);
}

// Above 0 where the thin white skin has flaked off its sandy undercoat. `strain` is above 0 where walls wear first.
float skin_gone(vec2 at, float strain) {
	float broad = texture(noise, at * 0.21 + 0.11).r * 0.56 + texture(noise, at * 0.83 + 0.4).r * 0.32 + texture(noise, at * 3.7).r * 0.12;
	return broad + strain - mix(0.86, 0.60, plaster_wear);
}

// The way a wall leans where `height` (in metres) changes from pixel to pixel.
vec3 lean_of(float height, vec3 along, vec3 down, vec3 outward) {
	vec3 a = cross(down, outward);
	vec3 b = cross(outward, along);
	float size = dot(along, a);
	vec3 lean = -(a * dFdx(height) + b * dFdy(height)) * sign(size) / max(abs(size), 1e-9);
	return lean / max(length(lean) / 0.7, 1.0);
}

// Paints limewash onto `color`: brushed on by hand, thin and warm here, thick and cool there. Returns 1 where only the
// undercoat is left. `wash` are brush strokes around 0, `cloud` and `grit` broad and fine noise.
float limewash(inout vec3 color, vec2 at, float strain, float wash, float cloud, float grit) {
	float thin = smoothstep(0.35, 0.65, cloud * 0.7 + grit * 0.3);
	color *= mix(vec3(1.05, 1.06, 1.07), vec3(0.93, 0.88, 0.79), thin * (0.35 + 0.65 * plaster_wear));
	color *= 1.0 + wash * 0.38;
	// Its skin flakes off in chips, thin as a coin, down to a sandy undercoat.
	float gone = skin_gone(at, strain);
	float blur = max(fwidth(gone), 0.002);
	float bare = smoothstep(-blur, blur, gone);
	float rim = smoothstep(-0.022 - blur, -0.002, gone) * (1.0 - bare);
	float under_edge = bare * (1.0 - smoothstep(0.0, 0.016 + blur, gone));
	vec3 undercoat = color * vec3(0.76, 0.66, 0.54) * (0.88 + 0.24 * grit);
	color = mix(color * (1.0 + 0.10 * rim), undercoat, bare);
	color *= 1.0 - 0.38 * under_edge;
	return bare;
}
