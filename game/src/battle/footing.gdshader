shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec4 team : source_color;

void fragment() {
	float radius = length(UV - 0.5);
	float edge = max(fwidth(radius), 0.006);
	float rim = 1.0 - smoothstep(0.016, 0.016 + edge, abs(radius - 0.4));
	float shade = 1.0 - smoothstep(0.06, 0.4, radius);
	ALBEDO = mix(vec3(0.015, 0.011, 0.026), team.rgb, rim);
	ALPHA = 0.63 * shade + 0.96 * rim;
}
