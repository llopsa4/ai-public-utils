shader_type spatial;
render_mode specular_disabled;
// Per-instance custom data: x = how much is faded away (0 to 1), y = 1 to draw the tile grid.
// Fading drops pixels in a pattern, which stays cheap: nothing is blended or sorted.

uniform float tile_size = 1.5;

varying vec3 world;
varying vec3 world_normal;
varying flat vec2 custom;

const float BAYER[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
	custom = INSTANCE_CUSTOM.xy;
}

void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	if (custom.x > (BAYER[p.y * 4 + p.x] + 0.5) / 16.0) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	if (custom.y > 0.5 && world_normal.y > 0.1) {
		vec2 edge = abs(fract(world.xz / tile_size + 0.5) - 0.5) * tile_size;
		vec2 width = max(fwidth(world.xz), vec2(0.02));
		float line = 1.0 - min(smoothstep(0.0, width.x, edge.x), smoothstep(0.0, width.y, edge.y));
		ALBEDO *= 1.0 - 0.28 * line;
	}
	ROUGHNESS = 1.0;
}
