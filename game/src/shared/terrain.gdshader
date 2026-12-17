shader_type spatial;

uniform vec4 tile_color : source_color;
varying vec2 tile_pos;
varying float top_face;

void vertex() {
	tile_pos = VERTEX.xz;
	top_face = max(NORMAL.y, 0.0);
}

void fragment() {
	// Outline all four edges on the top, including those beside an empty cell.
	vec2 distance_to_edge = 0.5 - abs(tile_pos);
	vec2 pixel = max(fwidth(tile_pos), vec2(0.0001));
	vec2 inside = smoothstep(vec2(0.0), max(pixel, vec2(0.03)), distance_to_edge);
	float surface = mix(0.56, 1.0, min(inside.x, inside.y));
	ALBEDO = tile_color.rgb * mix(0.62, surface, top_face);
	ROUGHNESS = 0.9;
}
