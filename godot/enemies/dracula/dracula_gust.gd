# Dracula form 3 wing gust (effect 0x8228dbd0, 0x8c bytes, vtable 0x821e2570, base effect 0x822334a8; made by 0x8228d530(DRA3, side) every 0.05 s through the S4 / S5 strafe for the shoulder
# part and the hand part): a smear copy of the part's CURRENT frame at its position, drawn additive, alive while 170 - 1700 x age > 0 = 0.1 s; y scale 1 + the sum of the ages (update),
# alpha (1 - 2 age) x 255; docs/enemies/DRA3.md "RE pass 4" item G and "RE pass 7" G (draw 0x8228dda0, CONFIRMED). No box. Freed with its owner.
# Draw (pass 7 G): the grid 0x823d46c8(sprite, frame, x, y, 1 column, 2 rows) = 2 quads of 4 vertices (row 0: top-left, top-right, bottom-right, bottom-left; row 1 likewise). With s = 2 age,
# h = the frame height, dt = the update step: TOP vertices y = top + dt h s 36 (up), v = 0.4 s, colour 0xff000000 (alpha 0); MIDDLE vertices (row 0's bottom, row 1's top) y = top - dt h s 24 (down),
# v = 0.6 s, colour 0xff0000AA with AA = int((1 - s) 255); BOTTOM vertices unchanged (frame bottom, v = 1, white with the effect alpha). Colour words are RGBA, low byte alpha (the shared
# convention, death.md): the middle row reads R 255 / G 0 / B 0. So a short smear: transparent at the top edge, the texture rows 0.4 s..0.6 s squeezed above / just under it, the rows 0.6 s..1 stretched
# over the rest of the frame. dt = the physics step actually run (the exe's +8).
class_name DraculaGust extends Node2D

const LIFE := 0.1
var age := 0.0
var owner_form: Node = null
var tex: Texture2D = null
var rect := Rect2()      # the frame rect in node coordinates (offset, size)
var flip := false
var dt_step := 1.0 / 60.0

## The three vertex rows at `age` for a frame of height h: {top_y, mid_y, bot_y (offsets from the frame top, screen y down), v_top, v_mid, v_bot, a_top, a_mid, a_bot}.
static func rows(h: float, dt: float, age_: float) -> Dictionary:
	var s := 2.0 * age_
	return {"top_y": -dt * h * s * 36.0, "mid_y": dt * h * s * 24.0, "bot_y": h, "v_top": 0.4 * s, "v_mid": 0.6 * s, "v_bot": 1.0,
		"a_top": 0.0, "a_mid": float(int((1.0 - s) * 255.0)) / 255.0, "a_bot": clampf(1.0 - s, 0.0, 1.0)}

## Copies the current frame of `part` (a DeathPart) as a gust child of `parent`.
static func spawn(parent: Node, part: AnimatedSprite2D, mat: Material, form: Node) -> DraculaGust:
	if parent == null or part == null or part.sprite_frames == null:
		return null
	var g := DraculaGust.new()
	g.tex = part.sprite_frames.get_frame_texture(part.animation, part.frame)
	if g.tex == null:
		return null
	g.rect = Rect2(part.offset, g.tex.get_size())
	g.flip = part.flip_h
	g.position = part.position
	g.material = mat
	g.z_index = part.z_index
	g.owner_form = form
	parent.add_child(g)
	return g

func _physics_process(delta: float) -> void:
	var dt := minf(delta, Player.DT_MAX)
	if owner_form == null or not is_instance_valid(owner_form) or owner_form.get("removed") == true:
		queue_free()
		return
	dt_step = dt
	age += dt
	if 170.0 - 1700.0 * age <= 0.0:
		queue_free()
		return
	var n := float(int(age * 60.0))   # updates so far; the y scale = 1 + the sum of the ages (frame based: n (n + 1) / 2 x 1/60)
	scale = Vector2(1.0, 1.0 + n * (n + 1.0) / 120.0)
	queue_redraw()

func _draw() -> void:
	if tex == null:
		return
	var r := rows(rect.size.y, dt_step, age)
	var x0 := rect.position.x
	var x1 := rect.position.x + rect.size.x
	var yt := rect.position.y + float(r.top_y)
	var ym := rect.position.y + float(r.mid_y)
	var yb := rect.position.y + float(r.bot_y)
	var ul := 1.0 if flip else 0.0
	var ur := 0.0 if flip else 1.0
	var t: Texture2D = tex
	var uo := Vector2.ZERO   # an AtlasTexture frame: draw_polygon UVs address the whole atlas, so map the 0..1 frame UVs into its region
	var us := Vector2.ONE
	if tex is AtlasTexture and (tex as AtlasTexture).atlas != null:
		var at := tex as AtlasTexture
		t = at.atlas
		var asz := at.atlas.get_size()
		uo = at.region.position / asz
		us = at.region.size / asz
	var red_top := Color(1, 0, 0, float(r.a_top))
	var red_mid := Color(1, 0, 0, float(r.a_mid))
	var white := Color(1, 1, 1, float(r.a_bot))
	# row 0: top edge -> middle; row 1: middle -> bottom
	draw_polygon(PackedVector2Array([Vector2(x0, yt), Vector2(x1, yt), Vector2(x1, ym), Vector2(x0, ym)]),
		PackedColorArray([red_top, red_top, red_mid, red_mid]),
		PackedVector2Array([Vector2(ul, float(r.v_top)) * us + uo, Vector2(ur, float(r.v_top)) * us + uo, Vector2(ur, float(r.v_mid)) * us + uo, Vector2(ul, float(r.v_mid)) * us + uo]), t)
	draw_polygon(PackedVector2Array([Vector2(x0, ym), Vector2(x1, ym), Vector2(x1, yb), Vector2(x0, yb)]),
		PackedColorArray([red_mid, red_mid, white, white]),
		PackedVector2Array([Vector2(ul, float(r.v_mid)) * us + uo, Vector2(ur, float(r.v_mid)) * us + uo, Vector2(ur, float(r.v_bot)) * us + uo, Vector2(ul, float(r.v_bot)) * us + uo]), t)
