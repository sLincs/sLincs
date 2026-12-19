shader_type canvas_item;
render_mode unshaded;
// The Job Assignment dais: a raised turntable built of individual fieldstones, like an old stone
// bridge. Rough stones of mixed grey and tan, each lit from the upper left, set in deep dark
// joints across the top and down a masonry wall.

uniform vec2 rect_size = vec2(1000.0, 450.0);
uniform vec2 center = vec2(500.0, 220.0);
uniform vec2 radii = vec2(450.0, 180.0);
uniform float height = 36.0;  // the wall below the rim
uniform float spin = 0.0;  // how far the turntable has turned, in radians

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash2(vec2 p) {
	return vec2(hash(p), hash(p + 19.19));
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Stones: the joint width here (gap to the next stone), which stone, and the offset to its middle.
vec4 stones(vec2 q) {
	vec2 cell = floor(q);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 best = vec2(0.0);
	vec2 offset = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 o = c + 0.15 + 0.7 * hash2(c) - q;
			float d = length(o);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best = c;
				offset = o;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec4(d2 - d1, hash(best), offset);
}

// One stone's color: mixed greys and tans, rough grain, a lit upper left and dark deep joints.
vec3 masonry(vec4 s, vec2 px, float light) {
	float h = s.y;
	vec3 base = mix(vec3(0.27, 0.26, 0.25), vec3(0.62, 0.6, 0.56), fract(h * 3.7));
	base = mix(base, vec3(0.52, 0.45, 0.36), step(0.7, fract(h * 11.3)) * 0.7);  // tan stones
	base = mix(base, vec3(0.3, 0.33, 0.27), step(0.93, fract(h * 23.1)) * 0.6);  // a little moss
	base *= 0.82 + 0.3 * noise(px / 3.0 + h * 40.0);
	float dome = clamp(dot(normalize(s.zw + 0.0001), vec2(0.6, 0.8)), -1.0, 1.0) * smoothstep(0.05, 0.45, length(s.zw));
	base *= light * (1.0 + 0.3 * dome);
	base *= mix(0.55, 1.0, smoothstep(0.04, 0.2, s.x));  // stones darken into the joints
	return mix(vec3(0.06, 0.055, 0.05), base, smoothstep(0.05, 0.09, s.x));
}

void fragment() {
	vec2 px = UV * rect_size;
	float top = length((px - center) / radii);
	float side = length((px - center - vec2(0.0, height)) / radii);
	float shadow = length((px - center - vec2(0.0, height + 12.0)) / (radii * 1.03));
	vec4 col = vec4(0.0);
	if (top <= 1.0) {
		vec2 n = (px - center) / radii;  // on the unit disc, turned with the table
		n = mat2(vec2(cos(spin), -sin(spin)), vec2(sin(spin), cos(spin))) * n;
		vec2 q = n * radii.x / 32.0;
		float rim = smoothstep(0.9, 1.0, top);
		col = vec4(masonry(stones(q), px, 1.0 - 0.15 * rim), 1.0);
		// The worn front edge catches the light where the top turns down into the wall.
		col.rgb = mix(col.rgb, col.rgb * 1.35 + 0.05, step(0.965, top) * step(center.y, px.y));
	} else if (side <= 1.0) {
		// The wall: the same stonework standing upright, flatter stones, darker toward the base.
		float down = (px.y - (center.y + radii.y * sqrt(max(0.0, 1.0 - pow((px.x - center.x) / radii.x, 2.0))))) / height;
		float around = acos(clamp((px.x - center.x) / radii.x, -1.0, 1.0)) - spin;  // turns with the table
		vec2 q = vec2(around * radii.x / 26.0, px.y / 15.0);
		float face = 0.55 + 0.25 * (1.0 - abs(px.x - center.x) / radii.x);  // the curve turns away at the ends
		col = vec4(masonry(stones(q), px, face * mix(1.0, 0.6, clamp(down, 0.0, 1.0))), 1.0);
	} else if (shadow <= 1.0) {
		col = vec4(0.0, 0.0, 0.0, 0.5);
	}
	COLOR = col;
}
