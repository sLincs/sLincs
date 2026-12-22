shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Only the dialogue portrait animates its own copy of this material. Battle figures keep the
// defaults, which leave every face as modelled. UV2.x tags the eye geometry (1 lids, 2 whites,
// 3 brows, 4 iris and pupil), UV2.y runs from the inner (0) to the outer (1) corner.
// Head space: +x is the figure's left, +y up. DialogEmotes documents each control.
uniform float blink = 0.0;
uniform float wink = 0.0;
uniform float lid = 0.0;
uniform float smile = 0.0;
uniform float squeeze = 0.0;
uniform float wide = 0.0;
uniform float pupil = 0.0;
uniform vec2 gaze = vec2(0.0);
uniform float brow_lift = 0.0;
uniform float brow_tilt = 0.0;
uniform float brow_skew = 0.0;

const float LINE = -0.12;  // the middle of the eye
const vec2 IRIS = vec2(4.9, -0.05);

void vertex() {
	int feature = int(UV2.x + 0.5);
	if (feature > 0) {
		float corner = UV2.y;
		float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
		float skew = brow_skew * side;
		if (feature == 3) {
			VERTEX.y += 1.25 * brow_lift + 0.95 * skew + 1.5 * brow_tilt * (0.6 - corner);
			VERTEX.x -= side * 0.5 * max(-brow_tilt, 0.0) * (1.0 - corner);
		} else {
			float u = clamp(corner * 2.0 - 1.0, -1.0, 1.0);
			float arch = 1.0 - u * u;
			if (feature == 4) {
				vec2 centre = IRIS * vec2(side, 1.0);
				VERTEX.xy = centre + (VERTEX.xy - centre) * (1.0 + 0.28 * pupil) + gaze * vec2(1.0, 0.35);
			} else {
				VERTEX.y = LINE + (VERTEX.y - LINE) * (1.0 + 0.3 * wide);
			}
			// The brows drag the upper lids: anger lowers the inner corners, sorrow the outer,
			// and the lower brow of a skeptical face narrows its eye.
			float droop = lid + 0.4 * max(-brow_tilt, 0.0) * (0.5 - 0.5 * u)
				+ 0.3 * max(brow_tilt, 0.0) * (0.5 + 0.5 * u) + 0.35 * max(-skew, 0.0)
				+ 0.2 * max(-brow_lift, 0.0);
			float shut = max(blink, max(wink * side, 0.0));
			float top = min(max(max(shut, droop), squeeze), 1.0) * 0.86;
			float bottom = min(max(max(shut, smile), squeeze), 1.0) * 0.86;
			// Relaxed lids meet on a soft downward curve, smiling ones on an arch, and
			// screwed-shut ones in a chevron that opens away from the nose.
			float meet = -0.35 + arch * (1.5 * smile - 0.2) * (1.0 - squeeze);
			float spread = squeeze * 0.8 * (0.5 + 0.5 * u);
			// The lid that closes further sets where the halves join, so they never fold.
			float join = LINE + max(top, bottom) * (meet - LINE);
			if (VERTEX.y > LINE) {
				VERTEX.y = max(mix(VERTEX.y, meet + spread, top), join);
			} else {
				VERTEX.y = min(mix(VERTEX.y, meet - spread, bottom), join);
			}
			// Hide the whites and iris behind the ink line once the eye is shut.
			if (feature != 1) {
				VERTEX.z -= 5.0 * smoothstep(0.62, 0.86, min(top, bottom));
			}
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
