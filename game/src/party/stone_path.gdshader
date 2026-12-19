shader_type canvas_item;
render_mode unshaded;
// The Job Assignment dais: a raised oval of rounded cobblestones, like a worn stone path, with a
// kerb of cut stone round the rim and a wall of blocks below it. Drawn in chunky pixels.

uniform vec2 rect_size = vec2(1000.0, 450.0);
uniform vec2 center = vec2(500.0, 220.0);
uniform vec2 radii = vec2(450.0, 180.0);
uniform float height = 18.0;  // the wall below the rim
uniform float pixel = 3.0;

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

// Cobbles: distance to the nearest stone's center, the gap to the next one, and which stone.
vec4 cobble(vec2 q) {
	vec2 cell = floor(q);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 best = vec2(0.0);
	vec2 offset = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 o = c + 0.2 + 0.6 * hash2(c) - q;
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

void fragment() {
	vec2 px = floor(UV * rect_size / pixel) * pixel + pixel * 0.5;
	float top = length((px - center) / radii);
	float side = length((px - center - vec2(0.0, height)) / radii);
	float shadow = length((px - center - vec2(0.0, height + 10.0)) / (radii * 1.03));
	vec4 col = vec4(0.0);
	if (top <= 1.0) {
		vec2 q = (px - center) * vec2(1.0, 2.0) / 56.0;
		vec4 c = cobble(q);
		vec3 stone = mix(vec3(0.38, 0.36, 0.33), vec3(0.5, 0.47, 0.42), c.y);
		stone = mix(stone, vec3(0.5, 0.44, 0.36), step(0.82, fract(c.y * 7.3)) * 0.6);  // warmer stones
		stone *= 0.9 + 0.14 * noise(px / 5.0);
		float bevel = dot(normalize(c.zw + 0.0001), vec2(0.6, 0.8));  // lit from the upper left
		stone *= 1.0 + 0.16 * bevel * smoothstep(0.1, 0.3, c.x);
		vec3 grout = vec3(0.16, 0.15, 0.13);
		vec3 path = mix(grout, stone, smoothstep(0.06, 0.12, c.x));
		float lip = smoothstep(0.92, 0.93, top);  // cut-stone kerb round the rim
		float block = step(0.5, fract(atan(px.y - center.y, (px.x - center.x) * radii.y / radii.x) * 36.0 / 6.2832));
		vec3 kerb = mix(vec3(0.5, 0.47, 0.42), vec3(0.56, 0.52, 0.46), block) * (0.9 + 0.15 * noise(px / 4.0));
		kerb = mix(kerb, grout, step(0.985, top));
		col = vec4(mix(path, kerb, lip), 1.0);
	} else if (side <= 1.0) {
		float row = floor((px.y - center.y) / 9.0);
		float u = (px.x + 13.0 * mod(row, 2.0)) / 26.0;
		float seam = step(0.92, fract(u)) + step(0.82, fract((px.y - center.y) / 9.0));
		vec3 wall = vec3(0.28, 0.26, 0.23) * (0.85 + 0.2 * hash(vec2(floor(u), row)));
		col = vec4(mix(wall, vec3(0.12, 0.11, 0.1), clamp(seam, 0.0, 1.0)), 1.0);
	} else if (shadow <= 1.0) {
		col = vec4(0.0, 0.0, 0.0, 0.45);
	}
	col.rgb = floor(col.rgb * 28.0 + 0.5) / 28.0;
	COLOR = col;
}
