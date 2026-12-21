shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec3 canyon = texture(TEXTURE, UV).rgb;
	float shade = 0.4 * (1.0 - smoothstep(0.13, 0.8, UV.x));
	float edge = smoothstep(0.52, 0.78, length(UV - vec2(0.52, 0.45)));
	COLOR = vec4(mix(canyon, vec3(0.039, 0.071, 0.094), shade + edge * 0.24), 1.0);
}
