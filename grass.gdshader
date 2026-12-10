shader_type spatial;
// Mown field around the lot, procedural in world space: patchy greens with
// drier yellowish areas, faint mowing stripes and close-up blade noise.

uniform vec3 green : source_color = vec3(0.30, 0.42, 0.20);
uniform vec3 dry : source_color = vec3(0.52, 0.50, 0.30);
uniform float stripe_width = 6.0;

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
		p = p * 2.07 + 9.3;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = world_xz;
	float px = length(fwidth(p));
	float near = 1.0 - smoothstep(0.02, 0.1, px);

	float dryness = smoothstep(0.45, 0.75, fbm(p * 0.02));
	vec3 col = mix(green, dry, dryness * 0.6);
	col *= 0.85 + 0.3 * fbm(p * 0.2);
	// Mowing stripes along the lot.
	float stripe = step(0.5, fract(p.x / (stripe_width * 2.0)));
	col *= 1.0 + (stripe - 0.5) * 0.08;
	col *= 1.0 + (noise(p * 9.0) - 0.5) * 0.25 * near;

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
