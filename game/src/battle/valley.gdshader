shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Beyond the last playable tile are successive ridges in the mist. Draw only
// where the stage leaves the background exposed, without any extra map cells.
uniform float drift;
varying vec2 screen;

void vertex() {
	screen = vec2(VERTEX.x, -VERTEX.y) * abs(vec2(PROJECTION_MATRIX[0].x, PROJECTION_MATRIX[1].y)) * 0.5 + 0.5;
}

float seed(float i) {
	return fract(sin(i * 31.47) * 1427.34);
}

float slope(float x) {
	return mix(seed(floor(x)), seed(floor(x) + 1.0), smoothstep(0.0, 1.0, fract(x)));
}

void fragment() {
	float y = screen.y;
	vec3 mist = mix(vec3(0.58, 0.67, 0.65), vec3(0.35, 0.50, 0.53), smoothstep(0.0, 0.75, y));
	vec3 color = mist;
	for (int i = 0; i < 5; i++) {
		float layer = float(i);
		float x = screen.x + drift * (0.14 + layer * 0.05) + 2.83 * layer;
		float ridge = 0.02 + layer * 0.174 + 0.21 * (slope(x * 4.1) - 0.5)
				+ 0.058 * slope(x * 17.0) + 0.017 * slope(x * 55.0);
		float trees = x * (169.0 - 31.0 * layer);
		float height = (0.035 + 0.006 * layer * layer) * (0.15 + 0.85 * seed(floor(trees)));
		float trunk = 2.0 * abs(fract(trees) - 0.5);
		float tier = fract((ridge - y) * 5.0 / height);
		float pine = max(0.0, 1.0 - trunk * (0.86 + tier * 0.42));
		float density = smoothstep(-0.017, 0.032, y - ridge + height * pine);
		float fog = smoothstep(ridge, ridge + 0.36, y);
		vec3 shade = mix(vec3(0.32, 0.44, 0.46), vec3(0.033, 0.10, 0.14), layer * 0.25);
		color = mix(color, shade, density * (0.48 + layer * 0.12 - 0.21 * fog));
	}
	color *= 1.0 - 0.44 * y;
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}
