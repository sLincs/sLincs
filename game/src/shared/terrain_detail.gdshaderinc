// Shared by terrain_detail.gdshader (opaque, for every tuft, stone and pine) and
// terrain_detail_fade.gdshader (a pine that would hide a combatant). Only the fading copy
// discards, so the GPU can reject hidden foliage early everywhere else.
render_mode cull_disabled, specular_disabled;

#ifdef FADE
// Height on screen above this tree's root where it would cover a combatant.
instance uniform float clearance = 100.0;
varying float rise;
#endif
varying vec3 lit_normal;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float breeze = sin(p.x * 1.6 + p.z + TIME * 1.8) + 0.45 * sin(p.z * 2.5 - TIME * 2.3);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(0.84, 0.0, 0.36) * breeze * UV.x * VERTEX.y;
	lit_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
#ifdef FADE
	rise = (MODELVIEW_MATRIX * vec4(VERTEX, 0.0)).y;
#endif
}

void fragment() {
#ifdef FADE
	if (rise > clearance - 0.4 && !IN_SHADOW_PASS) {
		float dither = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711, 0.00584))));
		if (dither < smoothstep(clearance - 0.4, clearance, rise)) {
			discard;
		}
	}
#endif
	// Both sides of a spray of needles share the light on its upper surface.
	NORMAL = normalize(lit_normal);
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
}
