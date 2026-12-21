shader_type canvas_item;
render_mode blend_premul_alpha;

// FigureBooth photos come from a transparent 3D render, so their edges carry
// premultiplied alpha. Scale every channel by the tint's alpha to keep fades and
// the locked-job shadow free of light fringes.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 photo = texture(TEXTURE, UV);
	COLOR = vec4(photo.rgb * tint.rgb, photo.a) * tint.a;
}
