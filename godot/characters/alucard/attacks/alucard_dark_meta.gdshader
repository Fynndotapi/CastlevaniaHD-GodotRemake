// Dark Metamorphosis aura (alucard_dark_meta.gd): the owner's body frame as a silhouette in the vertex colour (red, alpha = ring alpha / intensity)
// added onto the scene. The vertex colour replaces the frame colours: V's Xenia screenshot shows a solid red (255, 20, 20) outline, not a tinted body.
// The additive blend is INFERRED (the host draw state of 0x823d2648 was not traced; it fits red added onto the dark background).
shader_type canvas_item;
render_mode blend_add;
uniform sampler2D palette : filter_nearest, repeat_disable;   // kept for the material setup (unused by the silhouette)
uniform int palette_offset = 0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(tint.rgb, a * tint.a);
}
