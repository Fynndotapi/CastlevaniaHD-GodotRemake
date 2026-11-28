# Succubus death draw hook 0x8234bc68 (the draw slot 0x823485c0 calls it while +0xf420 is set, i.e. in the death state). Re-read 2026-11-09 (decompile;
# the 2026-11-02 reading took the quads for the 7 OPD parts): body part vt+0x14(1, 100) = 0x823d46c8 builds ONE packet of 1 x 100 quads over the
# whole composed die frame (29): 100 horizontal strips, row 0 at the top (vertex stride 0x28, per quad TL, TR, BR, BL, D3D y-up). Then with t =
# +0xf424: n = int(33.33 t) (0x821df938); vertices 0 .. 4n - 3 (the loop starts at index -2 and skips indices >= 400) get y = vertex 0's y + 10 t
# (0x828f6fb4: 10 px above the frame top) and colour 0xffffff00 (alpha 0): strips 0 .. n - 2 vanish, strip n - 1 keeps its opaque bottom edge and
# its transparent top edge is pulled up to the top + 10 t (a fading smear); then vertices 0..398 (not 399) get x *= 1 - t / 3 (0x821df680) about
# the part origin (her position). So the body is erased from the top down over 3 s while it squashes in x; she is removed at 3 s.
class_name SuccubusDissolve extends Node2D

const STRIPS := 100
const RATE := 33.33333206176758
const LIFT := 10.0
var spr: AnimatedSprite2D
var t := 0.0

func setup(p_spr: AnimatedSprite2D, _parts: Array = []) -> void:
	spr = p_spr
	material = spr.material

func hidden_strips() -> int:   # strips fully hidden (0 .. n - 2)
	return clampi(int(t * RATE) - 1, 0, STRIPS)

func _physics_process(dt: float) -> void:
	t += dt
	scale.x = 1.0 - t * 0.3333333432674408
	queue_redraw()

func _draw() -> void:
	if spr == null:
		return
	var tex := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	if tex == null:
		return
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	var x0 := spr.position.x
	var x1 := x0 + w
	var u0 := 1.0 if spr.flip_h else 0.0
	var u1 := 1.0 - u0
	var top := spr.position.y
	var n := int(t * RATE)
	var lifted := top - LIFT * t
	for i in range(clampi(n - 1, 0, STRIPS), STRIPS):
		var ya := top + h * float(i) / STRIPS
		var yb := top + h * float(i + 1) / STRIPS
		var va := float(i) / STRIPS
		var vb := float(i + 1) / STRIPS
		var ca := Color(1, 1, 1, 1)
		if i == n - 1:   # the edge strip: top vertices pulled up to the top + 10 t, alpha 0
			ya = lifted
			ca = Color(1, 1, 1, 0)
		draw_polygon(PackedVector2Array([Vector2(x0, ya), Vector2(x1, ya), Vector2(x1, yb), Vector2(x0, yb)]),
			PackedColorArray([ca, ca, Color.WHITE, Color.WHITE]),
			PackedVector2Array([Vector2(u0, va), Vector2(u1, va), Vector2(u1, vb), Vector2(u0, vb)]), tex)
