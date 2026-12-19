shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled, specular_disabled;

// AnimatedSprite3D supplies the UVs, pose and frame. A soft fill preserves the
// painted detail in shadow, with a rim on the edge facing the sun.
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	vec4 paint = texture(sheet, UV);
	ALPHA = paint.a;
	ALBEDO = paint.rgb * mix(0.74, 1.0, smoothstep(0.0, 0.65, height));
	EMISSION = ALBEDO * vec3(0.32, 0.29, 0.28);
}

void light() {
	vec2 toward_sun = vec2(LIGHT.x, -max(LIGHT.y, 0.35));
	vec2 step_uv = toward_sun * 4.0 / vec2(textureSize(sheet, 0));
	float rim = 1.0 - texture(sheet, UV + step_uv).a;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.39 + 0.08 * LIGHT.z) / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * rim * 0.09;
}
