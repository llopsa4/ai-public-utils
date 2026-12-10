shader_type spatial;
render_mode cull_back;

varying vec2 forest_position;
uniform sampler2D litter : source_color, filter_linear_mipmap, repeat_enable;

float grain(vec2 cell) {
	return fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715))));
}

void vertex() {
	forest_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 soil = forest_position * 1.65;
	vec2 cell = floor(soil);
	vec2 weight = smoothstep(vec2(0.0), vec2(1.0), fract(soil));
	float a = mix(grain(cell), grain(cell + vec2(1.0, 0.0)), weight.x);
	float b = mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), weight.x);
	float dampness = mix(a, b, weight.y);
	vec3 needles = texture(litter, forest_position * 0.62, 0.25).rgb;
	float relief = dot(needles, vec3(0.30, 0.52, 0.18));
	float trail = smoothstep(0.21, 0.78, UV.x + (dampness - 0.5) * 0.36);
	vec3 woodland = mix(vec3(0.102, 0.109, 0.065), needles * vec3(0.72, 0.91, 0.73), 0.48);
	vec3 dirt = vec3(0.28, 0.211, 0.137) * (0.70 + relief * 0.65);
	ALBEDO = mix(woodland, dirt, trail * 0.82) * (0.78 + dampness * 0.31);
	ROUGHNESS = 1.0;
}
