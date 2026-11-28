// Screen-capture ripple (alucard_ripple.gd, exe `0x82548090` / draw `0x82548a18`): rings at base radius k x R / rings sample the captured screen at their base
// radius + bump (<= 6 px); between two rings the sample radius is interpolated (the mesh strip). Vertex colour = tint (outer ring alpha 0, the next half).
// Blend CONFIRMED 2026-11-27: dchd_captured = texture.rgb with alpha 1, x vertex colour; out = (sample.rgb x tint.rgb, tint.a x ring alpha).
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float bump[40];
uniform int rings = 15;
uniform float radius = 30.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float half_size = 40.0;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * half_size * 2.0;
	float rho = length(d);
	float step_r = radius / float(rings);
	if (rho >= radius || rho < step_r) {
		discard;
	}
	float f = rho / step_r;
	int k = int(floor(f));   // ring k (1-based) is the strip's inner edge
	float t = f - float(k);
	float b0 = float(k) * step_r + bump[k - 1];
	float b1 = float(k + 1) * step_r + bump[min(k, rings - 1)];
	float s = mix(b0, b1, t);
	vec2 dir = rho > 0.0 ? d / rho : vec2(0.0);
	vec2 suv = SCREEN_UV + dir * (s - rho) * SCREEN_PIXEL_SIZE;
	float a0 = k >= rings ? 0.0 : (k == rings - 1 ? 0.5 : 1.0);
	float a1 = k + 1 >= rings ? 0.0 : (k + 1 == rings - 1 ? 0.5 : 1.0);
	COLOR = vec4(texture(screen_tex, suv).rgb * tint.rgb, tint.a * mix(a0, a1, t));
}
