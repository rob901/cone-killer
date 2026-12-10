shader_type sky;
// Daytime sky: blue gradient fading to a pale horizon, soft sun, and a layer
// of fair-weather clouds. Clouds are one baked noise texture (made by the
// engine at load) projected onto a flat cloud layer, so each sky pixel is two
// texture reads. Nothing here changes over time, so the engine computes the
// sky's lighting once instead of every frame.

uniform vec3 top_color : source_color = vec3(0.3, 0.5, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.78, 0.84);
uniform vec3 ground_color : source_color = vec3(0.25, 0.27, 0.22);
uniform float sky_curve = 0.35;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
// 0 = clear, 1 = overcast.
uniform float cloud_cover = 0.38;
// Larger = bigger clouds.
uniform float cloud_scale = 0.8;
uniform vec3 cloud_light : source_color = vec3(1.0, 0.99, 0.97);
uniform vec3 cloud_shade : source_color = vec3(0.68, 0.72, 0.78);

void sky() {
	float y = EYEDIR.y;
	vec3 col;
	if (y >= 0.0) {
		col = mix(horizon_color, top_color, pow(y, sky_curve));
		// Flat cloud layer overhead: perspective squashes it toward the horizon.
		vec2 uv = EYEDIR.xz / (y + 0.12) * (0.25 / cloud_scale);
		float n = texture(cloud_noise, uv).r * 0.7 + texture(cloud_noise, uv * 2.9 + 0.31).r * 0.3;
		float edge = 1.0 - cloud_cover;
		float c = smoothstep(edge - 0.04, edge + 0.16, n);
		c *= smoothstep(0.0, 0.18, y); // thin out into the haze at the horizon
		vec3 cloud = mix(cloud_shade, cloud_light, smoothstep(edge, edge + 0.35, n));
		col = mix(col, mix(cloud, horizon_color, 1.0 - smoothstep(0.0, 0.35, y)), c * 0.92);
	} else {
		col = mix(horizon_color, ground_color, pow(-y, 0.5));
	}
	// Sun disc and glow.
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	col += LIGHT0_COLOR * (smoothstep(0.9993, 0.9997, s) * 3.0 + pow(s, 200.0) * 0.25);
	COLOR = col;
}
