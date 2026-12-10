shader_type spatial;
// Weathered parking-lot asphalt, all procedural (no textures), in world space
// so it lines up across the lot: large light/dark patches, fine aggregate
// grain, and dark tar-sealed cracks. Fine detail fades out with distance so
// it doesn't shimmer.

uniform vec3 base_color : source_color = vec3(0.40, 0.395, 0.385);
uniform float patch_strength = 0.12;
uniform float grain_strength = 0.045;
uniform vec3 seal_color : source_color = vec3(0.16, 0.16, 0.17);

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = world_xz;
	float px = length(fwidth(p)); // metres per pixel
	float near = 1.0 - smoothstep(0.01, 0.04, px);

	// Big patches (resurfacing, wear) and mid-scale mottling.
	float patches = smoothstep(0.3, 0.7, fbm(p * 0.03)) - 0.5;
	float mottle = fbm(p * 0.3) - 0.5;
	vec3 col = base_color * (1.0 + patches * patch_strength * 2.0 + mottle * 0.12);

	// Aggregate grain: speckles of light and dark stone, close up only.
	float g = noise(p * 14.0) - 0.5;
	float speck = step(0.93, hash(floor(p * 22.0)));
	col *= 1.0 + (g * grain_strength * 2.0 + speck * 0.08) * near;

	// Tar-sealed cracks: thin dark lines along noise contours.
	float n = fbm(p * 0.06 + 31.0) - 0.5;
	float w = fwidth(n);
	float crack = 1.0 - smoothstep(w * 0.6, w * 1.6, abs(n));
	float crack_mask = smoothstep(0.45, 0.6, noise(p * 0.04 + 5.0));
	crack *= crack_mask * (1.0 - smoothstep(0.03, 0.12, px));
	col = mix(col, seal_color, crack * 0.7);

	ALBEDO = col;
	ROUGHNESS = 0.92 - crack * 0.25;
	SPECULAR = 0.35;
}
