shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

// One small patch of drifting pollen per pine. Always anchored in world space.
varying float light;

void vertex() {
	float phase = float(INSTANCE_ID) * 2.4;
	float t = TIME * 0.38 + phase;
	vec3 motes = vec3(0.66 * sin(t), 0.44 * sin(t * 0.83), 0.55 * cos(t * 1.3));
	VERTEX = motes + mat3(INV_VIEW_MATRIX) * VERTEX;
	light = 0.46 + 0.41 * sin(1.67 * t + phase);
}

void fragment() {
	float r = length(UV - 0.5);
	ALBEDO = vec3(1.0, 0.79, 0.32);
	ALPHA = light * (0.18 * exp(-7.0 * r) + 0.8 * (1.0 - smoothstep(0.03, 0.15, r)));
}
