shader_type spatial;

// Floor with world-space grid lines, so speed and direction are readable.
uniform vec3 base_color : source_color = vec3(0.86, 0.86, 0.83);
uniform vec3 line_color : source_color = vec3(0.62, 0.62, 0.6);
uniform float cell_size = 4.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 dist = abs(fract(world_pos.xz / cell_size - 0.5) - 0.5) * cell_size;
	float line = 1.0 - smoothstep(0.04, 0.1, min(dist.x, dist.y));
	ALBEDO = mix(base_color, line_color, line);
}
