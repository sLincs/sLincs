shader_type canvas_item;
render_mode blend_premul_alpha;

// Let the shoulders fade into the leather and lift the silhouette off it.
void fragment() {
	float shadow = texture(TEXTURE, UV - TEXTURE_PIXEL_SIZE * vec2(2.0, 4.0)).a;
	COLOR.a += 0.32 * shadow * (1.0 - COLOR.a);
	COLOR *= smoothstep(0.0, 0.12, 1.0 - UV.y);
}
