shader_type spatial;
// Weathered parking-lot asphalt in world space: large light/dark patches,
// mottling and aggregate grain, and dark tar-sealed cracks. The noise comes
// from small tiling textures made once at load (course.gd), so each pixel is
// a few texture reads rather than noise maths; mipmaps fade fine detail with
// distance so it doesn't shimmer.

uniform vec3 base_color : source_color = vec3(0.40, 0.395, 0.385);
uniform float patch_strength = 0.12;
uniform float grain_strength = 0.06;
uniform vec3 seal_color : source_color = vec3(0.16, 0.16, 0.17);
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D patches : repeat_enable, filter_linear_mipmap;
uniform sampler2D cracks : repeat_enable, filter_linear_mipmap;
// Metres covered by one repeat of each texture.
uniform float detail_tile = 4.0;
uniform float patch_tile = 180.0;
uniform float crack_tile = 70.0;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = world_xz;
	float big = texture(patches, p / patch_tile).r;
	float pt = smoothstep(0.3, 0.7, big) - 0.5;
	float grain = texture(detail, p / detail_tile).r - 0.5;
	float mottle = texture(detail, p / (detail_tile * 7.3) + 0.37).r - 0.5;
	vec3 col = base_color * (1.0 + pt * patch_strength * 2.0 + mottle * 0.12 + grain * grain_strength * 2.0);

	// Cracks: thin dark lines along a contour of the crack noise, only in
	// some areas of the lot.
	float n = texture(cracks, p / crack_tile).r - 0.5;
	float w = fwidth(n);
	float crack = 1.0 - smoothstep(w * 0.6, w * 1.6, abs(n));
	crack *= smoothstep(0.55, 0.65, big) * (1.0 - smoothstep(0.03, 0.12, length(fwidth(p))));
	col = mix(col, seal_color, crack * 0.7);

	ALBEDO = col;
	ROUGHNESS = 0.92 - crack * 0.25;
	SPECULAR = 0.35;
}
