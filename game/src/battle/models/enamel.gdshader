shader_type spatial;
render_mode specular_disabled;

// Only the dialogue portrait has its own animated material. UV2 marks the
// eye geometry and the distance along each lid, from inner to outer corner.
uniform float mood = 0.0; // -1 worried, 0 neutral, 1 joyful
uniform float blink = 0.0;
uniform float brow_lift = 0.0;

void vertex() {
	float corner = UV2.y;
	float worry = max(-mood, 0.0);
	float joy = max(mood, 0.0);
	if (UV2.x > 2.5) {
		VERTEX.y += brow_lift + joy * (1.6 - corner) + worry * (1.3 - 5.5 * corner);
	} else if (UV2.x > 0.5) {
		// Keep a curved ink line at full blink. The iris recedes behind it.
		float arch = 1.0 - corner * corner;
		float lid = -7.0 + arch * (2.0 + joy - 2.6 * worry);
		VERTEX.y -= worry * corner * 2.4;
		VERTEX.y = mix(VERTEX.y, lid, max(blink, joy * 0.19) * 0.83);
		if (UV2.x > 1.5) {
			VERTEX.z -= 5.0 * smoothstep(0.72, 1.0, blink);
		}
	}
}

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
