shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Composited before the HUD so the interface always stays crisp.
uniform sampler2D scene : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 sunlight;
uniform float focus;
uniform vec2 band;

float shaft(float x, float center, float spread) {
	return 1.0 - smoothstep(0.0, spread, abs(x - center));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv * 2.0 - 1.0;
	float fade = smoothstep(0.40, 1.28, length(d));
	// Tilt-shift falloff at the margins. A wide overview needs the entire field in focus.
	float blur = smoothstep(0.0, 0.52, abs(d.y - clamp(d.y, band.x, band.y)));
	float lod = focus * (2.08 * blur + 0.33 * fade);
	vec3 color = textureLod(scene, uv, lod).rgb;
	vec3 soft = textureLod(scene, uv, 3.7).rgb;
	float light = dot(color, vec3(0.24, 0.62, 0.14));
	vec3 bloom = max(soft - 0.51, vec3(0.0)) * 0.18;
	// Cool foliage shadows, warm reflected light and a soft rolloff at the edges.
	color = mix(vec3(light), color, 0.84);
	color *= mix(vec3(0.74, 0.86, 1.03), vec3(1.09, 0.99, 0.89), smoothstep(0.1, 0.85, light));
	color += vec3(0.025, 0.038, 0.066) * (1.0 - light) + bloom;
	color *= 1.0 - 0.35 * fade;

	// Shafts through the canopy turn with the sun when the camera orbits.
	vec2 plane = d * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 axis = normalize(sunlight);
	float t = dot(plane, axis);
	float u = dot(plane, vec2(-axis.y, axis.x)) + sin(TIME * 0.12) * 0.027;
	float beams = shaft(u, -0.30, 0.24) + 0.6 * shaft(u, -0.59, 0.072)
			+ 0.74 * shaft(u, 0.56, 0.36) + 0.46 * shaft(u, 0.29, 0.055);
	float warmth = smoothstep(-0.75, 1.92, t);
	color = mix(color, vec3(0.70, 0.81, 0.87), 0.21 * pow(1.0 - uv.y, 4.0));
	color += vec3(1.0, 0.78, 0.41) * (0.14 + 0.28 * beams) * warmth;
	COLOR = vec4(color, 1.0);
}
