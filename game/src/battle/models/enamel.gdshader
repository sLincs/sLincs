shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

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
		VERTEX.y += brow_lift * 0.38 + joy * (0.8 - corner) + worry * (0.73 - 2.1 * corner);
	} else if (UV2.x > 0.5) {
		// Keep a curved ink line at full blink. The iris recedes behind it.
		float arch = 1.0 - corner * corner;
		float lid = -0.46 + arch * (0.36 + 0.52 * joy - 0.66 * worry);
		VERTEX.y -= worry * corner * 0.9;
		VERTEX.y = mix(VERTEX.y, lid, max(blink, joy * 0.19) * 0.83);
		if (UV2.x > 1.5) {
			VERTEX.z -= 5.0 * smoothstep(0.72, 1.0, blink);
		}
	}
}

// Vertex alpha encodes cloth, metal and luminous stones at 0, 0.5 and 1.
// Keep the deep folds of the study even in the brightly lit party previews.
varying float finish_kind;

void fragment() {
	finish_kind = COLOR.a;
	vec3 pigment = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float stone = step(0.8, COLOR.a);
	float sky = max(0.0, NORMAL.y);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 fill = vec3(0.39, 0.40, 0.51) + sky * vec3(0.09, 0.11, 0.14);
	ALBEDO = pigment;
	EMISSION = pigment * (mix(fill, fill * fill, float(!OUTPUT_IS_SRGB)) + stone * 0.59)
		+ rim * vec3(0.044, 0.055, 0.08);
}

void light() {
	float key = smoothstep(-0.16, 0.93, dot(NORMAL, LIGHT));
	float metal = 1.0 - step(0.25, abs(finish_kind - 0.5));
	float highlight = max(0.0, dot(NORMAL, normalize(LIGHT + VIEW)));
	float gleam = pow(highlight, mix(23.0, 65.0, metal)) * (0.048 + 0.68 * metal);
	vec3 energy = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += energy * key * (OUTPUT_IS_SRGB ? 0.56 : 0.77);
	SPECULAR_LIGHT += energy * mix(ALBEDO, vec3(1.0), 0.48) * gleam;
}
