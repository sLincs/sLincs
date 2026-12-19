shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec4 tint : source_color;

void fragment() {
	vec2 d = abs(UV - 0.5);
	float edge = 0.5 - max(d.x, d.y);
	float line = 1.0 - smoothstep(0.012, 0.035, abs(edge - 0.036));
	float corner = smoothstep(0.29, 0.43, min(d.x, d.y));
	vec3 border = mix(tint.rgb, vec3(1.0), 0.27 + 0.61 * corner);
	ALBEDO = mix(tint.rgb * (0.58 + smoothstep(0.0, 0.22, edge) * 0.25), border, line);
	ALPHA = mix(tint.a, 0.98, line);
}
