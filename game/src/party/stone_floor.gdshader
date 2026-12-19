shader_type canvas_item;
render_mode unshaded;
// Job Assignment's floor: worn flagstones in running bond, seen at the battle maps' isometric
// angle, lit from above the dais.

uniform vec2 rect_size = vec2(1600.0, 900.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 c = px - rect_size * vec2(0.36, 0.55);  // light pools over the dais
	vec2 p = c * vec2(1.0, 2.0);
	vec2 g = vec2(p.x + p.y, p.y - p.x) / vec2(230.0, 150.0);
	float row = floor(g.y);
	g.x += 0.5 * mod(row, 2.0);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float h = hash(cell);
	vec3 stone = mix(vec3(0.3, 0.29, 0.27), vec3(0.45, 0.42, 0.37), h);
	stone = mix(stone, vec3(0.34, 0.36, 0.3), step(0.86, hash(cell + 7.0)) * 0.5);  // a few mossy slabs
	float grain = noise(px / 10.0) * 0.6 + noise(px / 4.0) * 0.4;
	stone *= 0.8 + 0.32 * grain;
	float crack = smoothstep(0.035, 0.0, abs(f.x - 0.3 - 0.4 * noise(cell * 3.1 + f.y * 2.5) ) ) * step(0.8, hash(cell + 3.0));
	stone *= 1.0 - 0.35 * crack;
	vec2 edge = vec2(f.x, f.y) * vec2(230.0, 150.0) / 150.0;
	vec2 far = (1.0 - f) * vec2(230.0, 150.0) / 150.0;
	float mortar = smoothstep(0.045, 0.028, min(min(edge.x, edge.y), min(far.x, far.y)));
	float lit = smoothstep(0.085, 0.065, min(edge.x, edge.y)) * (1.0 - mortar);
	float shade = smoothstep(0.085, 0.065, min(far.x, far.y)) * (1.0 - mortar);
	vec3 col = stone * (1.0 + 0.16 * lit - 0.2 * shade);
	col = mix(col, vec3(0.1, 0.09, 0.08), mortar);
	float light = 1.0 - smoothstep(150.0, 1250.0, length(p));
	col *= mix(0.22, 1.05, light);
	COLOR = vec4(col, 1.0);
}
