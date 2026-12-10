shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;

void fragment() {
	float falloff = 1.0 - smoothstep(0.0, 0.5, length(UV - vec2(0.5)));
	ALBEDO = vec3(0.035, 0.042, 0.025);
	ALPHA = falloff * 0.43;
}
