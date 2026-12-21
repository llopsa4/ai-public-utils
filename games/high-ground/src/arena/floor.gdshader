shader_type spatial;

varying vec2 floor_position;

void vertex() {
	floor_position = VERTEX.xz;
}

void fragment() {
	vec2 tile = floor_position / 4.0;
	vec2 seam_distance = abs(fract(tile + 0.5) - 0.5);
	float seam = min(seam_distance.x, seam_distance.y);
	ALBEDO = mix(vec3(0.255, 0.315, 0.345), vec3(0.30, 0.36, 0.39),
		smoothstep(0.006, 0.024, seam));
	ROUGHNESS = 1.0;
}
