# Brauner's afterimage (0x822719a8 -> 0x82271b78, effect class vtable 0x821e1fe8: init 0x82271c28, update 0x82271c80, draw 0x82271d78): a copy of the body's
# current frame spawned at the body every 0.4 s (0x821c06c4) while `+0xf46e` is set. docs/enemies/brau.md Stage D6, CONFIRMED from the listing:
# - update: t += dt; per frame `+0x70` = 0.005 t (0x821dfaf0), `+0x74` += `+0x70`, sprite scale (1, 1 + `+0x74`) (about 1 + 0.15 t^2 at 60 Hz); sprite blend = 1
#   (additive, the owner passes the BLEND_ADD palette material); removed when 170 - 180 t <= 0 (0.944 s).
# - draw: the frame as a 1 x 2 vertex grid (0x823d46c8, two quads, rows top / middle / bottom; same writer as the Fire Demon husk): top row y -= 0.6 h t
#   (36 h t dt, 0x821cba8c), v = 0.4 t, colour 0xff000000 (red, alpha 0); middle row y = frame top + 0.4 h t (24 h t dt, 0x821cba90), v = 0.6 t, colour
#   (255, 0, 0, (1 - t) x 255); bottom row: position / v unchanged (frame bottom, v = 1), colour 0xff000000 like the top (read 2026-11-15: the grid
#   builder's 9th argument = +0x84 = +0x54 & 0xff000000, +0x54 = 0xffffffff from the effect base ctor 0x822334a8). So the red silhouette is strongest at the
#   middle row and fades toward both the rising top and the bottom.
class_name BraunerGhost extends Node2D

var tex: Texture2D
var rect := Rect2()    # frame rect against the body point (part position + offset, flip already applied)
var flip := false
var t := 0.0
var grow := 0.0        # +0x74

static func make(p_tex: Texture2D, local_pos: Vector2, flip_h: bool, mat: Material, at: Vector2, z: int) -> BraunerGhost:
	var g := BraunerGhost.new()
	g.position = at
	g.tex = p_tex
	g.rect = Rect2(local_pos, p_tex.get_size())
	g.flip = flip_h
	g.material = mat
	g.z_index = z
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return g

func _physics_process(dt: float) -> void:
	t += dt
	if 170.0 - 180.0 * t <= 0.0:
		queue_free()
		return
	grow += 0.005 * t * dt * 60.0   # +0x74 += 0.005 t per frame
	scale = Vector2(1.0, 1.0 + grow)
	queue_redraw()

func _draw() -> void:
	if tex == null:
		return
	var x0 := rect.position.x
	var x1 := x0 + rect.size.x
	var u0 := 1.0 if flip else 0.0
	var u1 := 1.0 - u0
	var top := rect.position.y
	var h := rect.size.y
	var yt := top - 0.6 * h * t
	var ym := top + 0.4 * h * t
	var yb := top + h
	var c_top := Color(1, 0, 0, 0)    # 0xff000000 (RGBA, alpha in the low byte): red, alpha 0
	var c_mid := Color(1, 0, 0, clampf(1.0 - t, 0.0, 1.0))
	var c_bot := c_top                # 0xff000000 too: the grid's default colour = arg 9 = +0x84 = +0x54 (0xffffffff) & 0xff000000 (brau.md "Stage G")
	var vt := 0.4 * t
	var vm := 0.6 * t
	draw_polygon(PackedVector2Array([Vector2(x0, yt), Vector2(x1, yt), Vector2(x1, ym), Vector2(x0, ym)]),
		PackedColorArray([c_top, c_top, c_mid, c_mid]),
		PackedVector2Array([Vector2(u0, vt), Vector2(u1, vt), Vector2(u1, vm), Vector2(u0, vm)]), tex)
	draw_polygon(PackedVector2Array([Vector2(x0, ym), Vector2(x1, ym), Vector2(x1, yb), Vector2(x0, yb)]),
		PackedColorArray([c_mid, c_mid, c_bot, c_bot]),
		PackedVector2Array([Vector2(u0, vm), Vector2(u1, vm), Vector2(u1, 1.0), Vector2(u0, 1.0)]), tex)
