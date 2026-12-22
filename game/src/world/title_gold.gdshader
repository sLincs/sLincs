shader_type canvas_item;

// Keep the gold continuous across the whole wordmark, including the gap between words.
varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Leave the dark letter shadows untouched.
	if (COLOR.r > 0.5) {
		float y = clamp((local.y - 18.0) / 66.0, 0.0, 1.0);
		vec3 gold = mix(vec3(1.0, 0.81, 0.37), vec3(1.0, 0.99, 0.86), smoothstep(0.0, 0.39, y));
		gold = mix(gold, vec3(0.83, 0.46, 0.13), smoothstep(0.4, 0.55, y));
		gold = mix(gold, vec3(1.0, 0.88, 0.55), smoothstep(0.55, 0.94, y));
		float across = local.x + local.y * 0.42 - (mod(TIME, 7.0) * 480.0 - 100.0);
		float glint = 1.0 - smoothstep(0.0, 55.0, abs(across));
		COLOR.rgb = mix(gold, vec3(1.0), glint * 0.88);
	}
}
