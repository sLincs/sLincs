shader_type canvas_item;
render_mode unshaded;

uniform vec2 rect_size = vec2(1600.0, 900.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Thin brass inlay. Keep the width legible across window sizes.
float rule(float distance_to_line, float width) {
	return 1.0 - smoothstep(0.0, width + fwidth(distance_to_line), abs(distance_to_line));
}

float compass(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float ticks = rule(sin(a * 64.0) * 8.0, 0.8);
	float tick_length = 8.0 + 12.0 * step(0.98, cos(a * 16.0));
	float rim = rule(r - 580.0, 1.4) + rule(r - 553.0, 1.0) + rule(r - 541.0, 2.0);
	rim += ticks * step(abs(r - 566.0), tick_length);
	// Fold the plane into eighths to draw alternating long and short compass points.
	vec2 q = abs(p);
	q = vec2(max(q.x, q.y), min(q.x, q.y));
	float cardinal = q.x + 5.1 * q.y;
	float diagonal = (q.x + q.y + 4.2 * (q.x - q.y)) * 0.7071;
	float star = min(cardinal / 528.0, diagonal / 370.0);
	float points = rule((star - 1.0) * 90.0, 1.4) + 0.22 * step(star, 1.0);
	return rim + points + 0.55 * rule(r - 317.0, 1.5);
}

void fragment() {
	// Night sky reflected in the isometric tiles.
	vec2 px = (UV - vec2(0.5, 0.46)) * rect_size;
	vec2 p = px * vec2(1.0, 2.0);
	float light = 1.0 - smoothstep(0.0, 920.0, length(p));
	vec3 col = mix(vec3(0.024, 0.045, 0.084), vec3(0.076, 0.183, 0.255), light);
	vec2 g = vec2(p.x + p.y, p.y - p.x) / 126.0;
	float tile = hash(floor(g));
	vec2 edge = abs(fract(g) - 0.5);
	float grid = rule((0.5 - max(edge.x, edge.y)) * 64.0, 0.4);
	col += vec3(0.35, 0.6, 0.8) * (0.04 * tile + 0.073 * grid) * (0.18 + light);
	col += vec3(0.17, 0.123, 0.054) * compass(p);
	// Scattered flecks of light, with a few bright four-point stars.
	vec2 cell = floor(px / 76.0);
	vec2 dot_pos = abs(fract(px / 76.0) - 0.1 - 0.8 * vec2(hash(cell), hash(cell.yx + 3.0))) * 76.0;
	float shine = hash(cell + 12.0);
	float d = length(dot_pos);
	float flare = max(0.0, 1.0 - d / 7.0) * max(0.0, 1.0 - min(dot_pos.x, dot_pos.y));
	col += vec3(0.96, 0.76, 0.44) * smoothstep(0.53, 1.0, shine)
			* (0.5 / (1.0 + d * d) + 0.48 * step(0.94, shine) * flare);
	float shade = smoothstep(0.5, 1.0, abs(UV.y - 0.45) * 2.0);
	COLOR = vec4(col * (1.0 - 0.72 * shade), 1.0);
}
