shader_type canvas_item;
render_mode unshaded;

// Coordinates in the original chart. The same camera transforms the clickable markers.
uniform vec4 view;
uniform vec4 known; // NW, NE, SW, SE

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
	           mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 pt = view.xy + UV * view.zw;
	vec2 uv = pt * TEXTURE_PIXEL_SIZE;
	float grain = hash(floor(pt * 1.5));
	float cloud = noise(pt / 74.0) * 0.55 + noise(pt / 27.0) * 0.3 + noise(pt / 8.0) * 0.15;
	vec3 sea = vec3(0.12, 0.30, 0.30) + cloud * 0.12 + grain * 0.045;
	vec3 terrain = texture(TEXTURE, uv).rgb;
	vec2 inland = min(uv, 1.0 - uv) / TEXTURE_PIXEL_SIZE;
	terrain = mix(sea, terrain, smoothstep(0.0, 16.0, min(inland.x, inland.y)));

	// Broken ink borders on the divide. Each unknown quarter is completely veiled.
	vec2 d = pt - vec2(836.0, 472.0);
	d += vec2(14.0 * sin(pt.y * 0.026), 9.0 * sin(pt.x * 0.022)) + (cloud - 0.5) * 38.0;
	vec2 side = smoothstep(vec2(-34.0), vec2(34.0), d);
	float shown = mix(mix(known.x, known.y, side.x), mix(known.z, known.w, side.x), side.y);
	float border = min(abs(d.x), abs(d.y));
	float ink = 1.0 - smoothstep(0.8, 2.3, border);
	float dash = step(0.34, fract((abs(d.x) < abs(d.y) ? pt.y : pt.x) / 10.0));
	terrain = mix(terrain, vec3(0.31, 0.13, 0.05), ink * dash * 0.68);
	vec3 fog = mix(vec3(0.065, 0.13, 0.17), vec3(0.33, 0.43, 0.44), cloud) + grain * 0.046;
	vec3 paint = mix(fog, terrain, shown);
	float edge = smoothstep(0.48, 1.36, length((UV - 0.5) * 2.0));
	COLOR = vec4(paint * (1.0 - 0.47 * edge * edge), 1.0);
}
