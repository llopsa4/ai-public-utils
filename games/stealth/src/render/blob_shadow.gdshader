shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	float radius = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.028, 0.031, 0.027);
	ALPHA = (1.0 - smoothstep(0.48, 1.0, radius)) * 0.65;
}
