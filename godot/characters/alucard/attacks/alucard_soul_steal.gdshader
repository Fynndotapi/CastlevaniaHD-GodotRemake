// Soul Steal flash (alucard_soul_steal.gd), SS-F1 (read 2026-11-20, CONFIRMED, draw 0x8253f488): a ring mesh of 128 quads around the centre; the outer circle R = 96 samples the
// captured screen at its own point (unmoved), the inner circle of radius A = 81 sin(phase) samples the circle CENTRE; so inside A nothing is drawn (the screen shows as is) and the
// disc 0..R of the screen is squeezed radially into the band A..R: sample = centre + dir x R x (r - A) / (R - A). Opaque, normal alpha. The mesh is a 128-gon; here an exact circle.
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amp = 0.0;   // A / 81, 0..1
const float R = 96.0;
const float A_MAX = 81.0;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * (2.0 * R);   // pixels from the centre (the rect is 192 x 192)
	float r = length(d);
	float a = amp * A_MAX;
	if (r < a || r >= R || a <= 0.0) {
		discard;
	}
	vec2 dir = d / max(r, 0.0001);
	float rs = R * (r - a) / (R - a);          // radius of the sampled point
	vec2 suv = SCREEN_UV + dir * (rs - r) * SCREEN_PIXEL_SIZE;
	COLOR = vec4(texture(screen_tex, suv).rgb, 1.0);
}
