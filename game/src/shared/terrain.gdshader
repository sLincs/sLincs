shader_type spatial;
render_mode specular_disabled;

// Raw sRGB terrain swatches + packed height and surface from MapBuilder.
uniform sampler2D field : filter_nearest, repeat_disable;
const int GRASS = 0;
const int ROAD = 1;
const int PAVING = 2;
const int ROCK = 3;
const int BRUSH = 4;
const int WATER = 5;
const int PINE = 6;

varying vec3 world;
varying vec3 face;
varying flat vec2 cell;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = NORMAL;
	cell = round(UV);  // MapBuilder.terrain_mesh stores each block's cell
}

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), f.x), f.y);
}

vec4 sample_cell(vec2 pos) {
	vec2 size = vec2(textureSize(field, 0));
	if (any(lessThan(pos, vec2(0))) || any(greaterThanEqual(pos, size))) {
		return vec4(0);
	}
	vec4 data = textureLod(field, (pos + 0.5) / size, 0.0);
	data.a = round(data.a * 255.0);
	return data;
}

// Courses of split stone with staggered joints, a sunlit lip and a chipped lower edge.
vec3 masonry(vec3 tint, vec2 p, float grit) {
	float row = floor(p.y);
	p.x += hash(vec2(row, 31.0)) * 3.0;
	vec2 joint = 0.5 - abs(fract(p) - 0.5);
	float seam = min(joint.x * 1.7, joint.y) + 0.08 * (grit - 0.6);
	float slab = hash(floor(p));
	vec3 color = tint * (0.69 + 0.36 * slab + grit * 0.14);
	color *= mix(0.47, 1.0, smoothstep(0.0, 0.07, seam));
	return color + 0.10 * (1.0 - smoothstep(0.03, 0.08, abs(seam - 0.105))) * step(0.5, fract(p.y));
}

vec3 water(vec3 tint, vec2 p, float shore, float fleck) {
	// Broken reflections in short, wind-driven bands. Keep them in world space.
	float curl = noise2(p * 2.8 + TIME * 0.18);
	float wave = noise2(p * vec2(6.0, 22.0) + curl * 3.0 + TIME * vec2(0.4, -1.4));
	float glint = smoothstep(0.78, 0.94, wave) * smoothstep(0.32, 0.6, curl);
	float foam = 1.0 - smoothstep(0.014, 0.046, abs(shore - 0.06 + (curl - 0.5) * 0.12));
	vec3 pool = tint * vec3(0.64, 1.18, 1.1) + vec3(0.04, 0.21, 0.17) * curl;
	pool = mix(pool, vec3(0.39, 0.77, 0.73), 0.75 * (1.0 - smoothstep(0.03, 0.35, shore)));
	return pool + vec3(0.66, 0.83, 0.87) * (glint + foam * fleck * 0.83 + 0.12 * wave);
}

vec3 meadow(vec3 tint, float wear) {
	vec3 grass = tint * vec3(0.82, 0.79, 1.16) * (0.45 + wear);
	return grass + vec3(0.16, 0.105, 0.04) * smoothstep(0.52, 0.78, wear);
}

float verge(vec4 neighbor, float height_delta, float edge, float wear) {
	int surface = int(neighbor.a) % 16;
	if (height_delta != 0.0 || (surface != GRASS && surface != BRUSH && surface != PINE)) {
		return 0.0;
	}
	return 1.0 - smoothstep(0.0, 0.19, edge + (wear - 0.52) * 0.62);
}

void fragment() {
	vec4 tile = sample_cell(cell);
	int kind = int(tile.a) % 16;
	float top = floor(tile.a / 16.0) * 0.5;
	vec2 local = world.xz - cell;
	vec2 edge = 0.5 - abs(local);
	vec2 p = world.xz;
	if (face.y < 0.5) {
		p = vec2(dot(world.xz, abs(face.zx)), world.y);
	}
	// Quantized brush strokes hold together at both the normal view and close zoom.
	p = floor(p * 48.0) / 48.0;
	float grain = hash(p);
	float grit = noise2(p * 13.0) * 0.65 + grain * 0.35;
	float patch = noise2(p * 2.6) * 0.62 + noise2(p * 6.0) * 0.38;
	vec3 color;
	if (face.y < 0.5) {
		float depth = top - world.y;
		vec3 slate = mix(vec3(0.34, 0.31, 0.28), vec3(0.53, 0.52, 0.46), patch);
		vec2 courses = p * vec2(2.1, 5.0) + (patch - 0.5) * vec2(0.62, 0.38);
		color = masonry(slate, courses, grit);
		color *= 0.59 + 0.41 * exp(-depth * 1.3);
		if (kind == WATER) {
			color = tile.rgb * (0.48 + 0.24 * patch);
		} else if (kind != ROCK && kind != PAVING) {
			float root = patch * patch * 0.53 + 0.08 * grain;
			color = mix(color, tile.rgb * (0.52 + 0.45 * grit), smoothstep(depth, depth + 0.05, root));
		}
	} else {
		vec4 x = sample_cell(cell + vec2(sign(local.x), 0));
		vec4 z = sample_cell(cell + vec2(0, sign(local.y)));
		vec2 diff = floor(vec2(x.a, z.a) / 16.0) * 0.5 - top;
		vec2 border = exp(-edge * 8.0);
		float occlusion = dot(border, clamp(diff * 2.0, 0.0, 1.0));
		float rim = dot(border * border, step(diff, vec2(-0.25)));
		float dist = min(edge.x, edge.y);
		float field_noise = noise2(p * 0.65);
		float wear = 0.38 * grit + 0.4 * patch + 0.22 * field_noise;
		if (kind == WATER) {
			float shore = min(int(x.a) % 16 == WATER ? 1.0 : edge.x, int(z.a) % 16 == WATER ? 1.0 : edge.y);
			color = water(tile.rgb, p, shore, grit) * vec3(0.82, 0.76, 0.69);
		} else if (kind == PAVING || kind == ROCK) {
			vec2 courses = p * vec2(1.85, 2.8) + (patch - 0.5) * vec2(0.26, 0.17);
			color = masonry(tile.rgb * vec3(1.05, 1.0, 0.95), courses, grit);
			color = mix(color, vec3(0.29, 0.37, 0.16), 0.6 * smoothstep(0.63, 0.82, wear));
		} else if (kind == ROAD) {
			color = tile.rgb * (0.52 + 0.77 * wear) * vec3(1.0, 0.96, 0.97);
			color = mix(color, meadow(x.rgb, wear), verge(x, diff.x, edge.x, wear));
			color = mix(color, meadow(z.rgb, wear), verge(z, diff.y, edge.y, wear));
			// Shallow wheel ruts across connected sections of road.
			float across = int(z.a) % 16 == ROAD ? local.x : local.y;
			float track = abs(across + 0.07 * (field_noise - 0.5));
			color *= 0.84 + 0.16 * smoothstep(0.02, 0.14, track + 0.08 * (grit - 0.5));
			color += 0.054 * smoothstep(0.7, 0.78, grit);
		} else {
			color = meadow(tile.rgb, wear);
			if (kind == PINE) {
				color *= smoothstep(0.0, 0.5, length(local)) * 0.68 + 0.28;
			}
		}
		color *= 1.0 - 0.37 * min(occlusion, 1.0) + 0.14 * rim;
		// Broad, broken patches of sunlight reach the forest floor.
		float sun = smoothstep(0.27, 0.66, field_noise * 0.65 + patch * 0.35);
		color *= mix(vec3(0.77, 0.84, 0.97), vec3(1.09, 1.06, 1.0), sun);
		// Subtle cell joins keep the grid readable without cutting the scene into boxes.
		float line = 1.0 - smoothstep(0.0, max(fwidth(dist), 0.014), dist);
		color *= 0.975 + 0.05 * hash(cell) - line * (kind == WATER ? 0.05 : 0.17);
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color, vec3(0.0)), vec3(2.2));
}
