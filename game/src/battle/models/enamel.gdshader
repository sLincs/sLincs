shader_type spatial;
render_mode specular_disabled;

// Painted vertex colors keep the details legible under the canopy. The key light
// and shadows come from the same sun as the ground and foliage.
void fragment() {
	vec3 pigment = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ALBEDO = pigment;
	EMISSION = pigment * vec3(0.24, 0.21, 0.21);
}

void light() {
	float key = smoothstep(-0.54, 0.86, dot(NORMAL, LIGHT));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (key * 0.58 + 0.095) / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * key * rim * 0.065;
}
