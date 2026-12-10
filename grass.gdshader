shader_type spatial;
// Mown field around the lot, in world space: patchy greens with drier
// yellowish areas, faint mowing stripes and close-up blade noise. Noise comes
// from the same tiling textures as the asphalt (made once in course.gd).

uniform vec3 green : source_color = vec3(0.30, 0.42, 0.20);
uniform vec3 dry : source_color = vec3(0.52, 0.50, 0.30);
uniform float stripe_width = 6.0;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D patches : repeat_enable, filter_linear_mipmap;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = world_xz;
	float dryness = smoothstep(0.45, 0.75, texture(patches, p / 140.0 + 0.5).r);
	vec3 col = mix(green, dry, dryness * 0.6);
	col *= 0.85 + 0.3 * texture(patches, p / 25.0).r;
	float stripe = step(0.5, fract(p.x / (stripe_width * 2.0)));
	col *= 1.0 + (stripe - 0.5) * 0.08;
	col *= 1.0 + (texture(detail, p / 2.0).r - 0.5) * 0.3;

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
