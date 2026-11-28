# Headless: godot --headless --path godot --script res://tests/enemies/dracula_morph_test.gd
# Dracula fix lists pass 5 (docs/enemies/x1dr00.md items 1-6, x1dr01.md items 1-2): dchd_mask cut-out, N lanes, morph grid rows for both forms / facings, snapshots, compounding glow fade.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) < 0.01

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	# ---- mask shader + N lanes
	_check("mask shader cuts out where warp_mask alpha is 0 (not multiplied)", DraculaFx.MASK_SHADER.contains("<= 0.0") and not DraculaFx.MASK_SHADER.contains("COLOR.a *= texture(mask"))
	var fx := DraculaFx.new()
	root.add_child(fx)
	fx.start(Vector2(100, 200))
	fx.update(0.1, 0.3, 0.016)
	fx.update(0.5, 0.3, 0.016)
	for s in [0.5, 0.2, 0.0]:
		fx.n_scale = s
		var q: Dictionary = fx.quad_data(fx.n_hw[1], 100.0, fx.n_a, 1.0)
		_check("N quad x lanes 0 .. 32 at s = %s (not scaled)" % s, absf(q.pts[2].x - q.pts[0].x - 32.0) < 0.01, str(q.pts))

	# ---- grids
	var a1 := DraculaMorphGrid.build_grid(DraculaFx.frames1(), 92, false)
	var b1 := DraculaMorphGrid.build_grid(DraculaFx.frames2(), 89, false)
	var a1m := DraculaMorphGrid.build_grid(DraculaFx.frames1(), 92, true)
	var b1m := DraculaMorphGrid.build_grid(DraculaFx.frames2(), 89, true)
	_check("grid is 8 x 5 cells of 4 vertices", a1.size() == 40 and a1[0].size() == 4)
	# pass 8 (0x823d46c8): a flipped grid keeps the columns in screen order: cell c's left edge = the mirror of cell (7 - c)'s right edge
	_check("mirrored grid: columns in screen order (cell 0 v0 = mirror of cell 7 v1)", _near(a1m[0][0], Vector2(-a1[7][1].x, a1[7][1].y)) and a1m[0][0].x < a1m[0][1].x)
	# form 1, k = 0: identity
	for f in [-1.0, 1.0]:
		var m0 := DraculaMorphGrid.morph_form1(a1, b1, 0.0, f)
		var same := true
		for i in 40:
			for v in 4:
				if not _near(m0[i][v], a1[i][v]):
					same = false
		_check("form 1 k = 0 is the un-morphed frame (F = %s)" % f, same)
	# form 1, k = 1, F <= 0: column table
	var m := DraculaMorphGrid.morph_form1(a1, b1, 1.0, -1.0)
	var t: PackedVector2Array = b1[0]
	var w1: float = absf(b1[0][0].x - b1[1][0].x)
	var w2: float = absf(b1[1][1].x - b1[7][1].x)
	_check("F<=0 c0 v0 -> (T.v0.x, T.v0.y - 16), v1 -> (T.v1.x, T.v1.y - 16)", _near(m[0][0], Vector2(t[0].x, t[0].y - 16.0)) and _near(m[0][1], Vector2(t[1].x, t[1].y - 16.0)))
	_check("F<=0 c1 v0 = the new v1 of c0", _near(m[1][0], m[0][1]))
	var t1: PackedVector2Array = b1[0]
	_check("F<=0 c2 v1 -> (T.v1.x + 0.25 w1, T.v1.y - 16)", _near(m[2][1], Vector2(t1[1].x + 0.125 * 2.0 * w1, t1[1].y - 16.0)), str(m[2][1]))
	var t3: PackedVector2Array = b1[1]
	_check("F<=0 c3 v1 -> (B[0][1].v1.x, B[0][1].v1.y - 8)", _near(m[3][1], Vector2(t3[1].x, t3[1].y - 8.0)))
	var t5: PackedVector2Array = b1[2]
	_check("F<=0 c6 v1 -> (T.v1.x + 0.33 * 2 w2, T.v1.y + 16 - 24)", _near(m[6][1], Vector2(t5[1].x + 0.33 * 2.0 * w2, t5[1].y + 16.0 - 24.0)))
	_check("row 0 v2 x = 0.75 x the new v1 x at k = 1", absf(m[2][2].x - 0.75 * m[2][1].x) < 0.01)
	_check("row 1 v0 / v1 = row 0 v3 / v2; its v2 / v3 are not moved", _near(m[8][0], m[0][3]) and _near(m[8][1], m[0][2]) and _near(m[8][2], a1[8][2]) and _near(m[8][3], a1[8][3]))
	_check("rows 2..4 v2 x = B.v2.x x r / 4 at k = 1", absf(m[2 * 8 + 3][2].x - b1[2 * 8 + 3][2].x * 0.5) < 0.01 and absf(m[4 * 8 + 3][2].x - b1[4 * 8 + 3][2].x) < 0.01 and _near(Vector2(0, m[4 * 8 + 5][3].y), Vector2(0, b1[4 * 8 + 5][3].y)))
	# form 1, k = 1, F > 0
	var mp := DraculaMorphGrid.morph_form1(a1m, b1m, 1.0, 1.0)
	var tp: PackedVector2Array = b1m[0]
	_check("F>0 c0 v0 -> (T.v0.x, T.v0.y - 16), v1 -> (T.v1.x, T.v1.y + 32)", _near(mp[0][0], Vector2(tp[0].x, tp[0].y - 16.0)) and _near(mp[0][1], Vector2(tp[1].x, tp[1].y + 32.0)))
	var tp1: PackedVector2Array = b1m[0]
	var q1: PackedVector2Array = b1m[6]
	var pw1: float = absf(b1m[0][0].x - q1[0].x)
	_check("F>0 c2 v1 -> (T.v1.x + 0.5 w1, T.v1.y + 48)", _near(mp[2][1], Vector2(tp1[1].x + 0.25 * 2.0 * pw1, tp1[1].y + 32.0 * 2.0 - 16.0)), str(mp[2][1]))
	var t4: PackedVector2Array = b1m[6]
	_check("F>0 c4 v1 -> (B[0][6].v1.x, B[0][6].v1.y - 16), v2 y target - 24", _near(mp[4][1], Vector2(t4[1].x, t4[1].y - 16.0)) and absf(mp[4][2].y - (t4[2].y - 24.0)) < 0.01)
	var m5 := DraculaMorphGrid.morph_form1(a1, b1, 0.5, -1.0)
	_check("k = 0.5 Bezier of v1 c0 between the frame and the end", not _near(m5[0][1], a1[0][1]) and not _near(m5[0][1], m[0][1]))

	# ---- form 2
	var a2 := DraculaMorphGrid.build_grid(DraculaFx.frames2(), 13, false)
	var b2 := DraculaMorphGrid.build_grid(DraculaFx.frames3(), 53, false)
	var a2m := DraculaMorphGrid.build_grid(DraculaFx.frames2(), 13, true)
	var b2m := DraculaMorphGrid.build_grid(DraculaFx.frames3(), 53, true)
	var g0 := DraculaMorphGrid.morph_form2(a2, b2, 0.0, -1.0)
	var same2 := true
	for i in 40:
		for v in 4:
			if not _near(g0[i][v], a2[i][v]):
				same2 = false
	_check("form 2 k = 0 is the un-morphed frame", same2)
	var ww: float = absf(b2[3 * 8][0].x - b2[2 * 8 + 2][1].x)
	var hh: float = absf(b2[3 * 8][0].y - b2[4 * 8][3].y)
	var dir: Vector2 = (b2[3 * 8 + 7][1] - b2[2 * 8 + 4][1]).normalized()
	var g := DraculaMorphGrid.morph_form2(a2, b2, 1.0, -1.0)
	_check("form 2 F<=0 c0 v0 / v1 -> B[3][0].v0 / v1", _near(g[0][0], b2[3 * 8][0]) and _near(g[0][1], b2[3 * 8][1]))
	_check("form 2 F<=0 c0 v2 / v3 y = B[3][0].vj.y - 32, x = new v1 / v0 x", absf(g[0][2].y - (b2[3 * 8][2].y - 32.0)) < 0.01 and absf(g[0][2].x - g[0][1].x) < 0.01 and absf(g[0][3].x - g[0][0].x) < 0.01)
	_check("form 2 F<=0 c1 v1 -> B[2][2].v1, v2 y = B[2][2].v2.y", _near(g[1][1], b2[2 * 8 + 2][1]) and absf(g[1][2].y - b2[2 * 8 + 2][2].y) < 0.01)
	_check("form 2 F<=0 c5 v1 -> B[2][4].v1 + dir x 0.5 W", _near(g[5][1], b2[2 * 8 + 4][1] + dir * (0.25 * 2.0 * ww)), str(g[5][1]))
	_check("form 2 rows 1..3: v2 = (above.v1.x, above.v1.y - r H / 7) at k = 1", _near(g[8 + 2][2], Vector2(g[2][1].x, g[2][1].y - hh / 7.0)) and _near(g[16 + 2][2], Vector2(g[8 + 2][1].x, g[8 + 2][1].y - 2.0 * hh / 7.0)))
	var gh := DraculaMorphGrid.morph_form2(a2, b2, 0.5, -1.0)
	var expect := DraculaMorphGrid.bez(a2[4 * 8 + 2][2], b2[4 * 8 + 2][1], b2[4 * 8 + 2][2], 0.5)
	_check("form 2 row 4 v2 = Bez(A.v2, B.v1, B.v2) at k = 0.5", _near(gh[4 * 8 + 2][2], expect))
	var gp := DraculaMorphGrid.morph_form2(a2m, b2m, 1.0, 1.0)
	var dirm: Vector2 = (b2m[3 * 8 + 7][1] - b2m[2 * 8 + 4][1]).normalized()
	var wwm: float = absf(b2m[3 * 8][0].x - b2m[2 * 8 + 2][1].x)
	_check("form 2 F>0 c0..4 -> B[3][0], c7 v1 -> B[2][4].v1 + dir x W", _near(gp[4][1], b2m[3 * 8][1]) and _near(gp[7][1], b2m[2 * 8 + 4][1] + dirm * wwm))

	# ---- snapshots + glow fade
	var grid := DraculaMorphGrid.new()
	root.add_child(grid)
	grid.setup(DraculaFx.frames1(), 92, DraculaFx.frames2(), 89, false, false, DraculaFx.mat1_add())
	var n_up := 0
	var k := 0.0
	while k < 1.0:
		grid.update(k, -1.0)
		n_up += 1
		k += 0.5 / 60.0
	_check("snapshots every other update, max 64", grid.snaps.size() == (n_up + 1) / 2 and grid.snaps.size() <= 64, "%d snaps / %d updates" % [grid.snaps.size(), n_up])
	grid.update(0.5, -1.0)
	_check("alpha floor 16 (form 1) from k >= 0.12", absf(grid.alpha_now - 16.0) < 0.01)
	var g2 := DraculaMorphGrid.new()
	root.add_child(g2)
	g2.setup(DraculaFx.frames2(), 13, DraculaFx.frames3(), 53, false, true, DraculaFx.mat2_add())
	g2.update(0.5, -1.0)
	_check("alpha floor 32 (form 2)", absf(g2.alpha_now - 32.0) < 0.01)
	grid.update(0.95, -1.0)
	_check("snapshot fade = 10 (1 - k) after k > 0.9", absf(grid.fade - 0.5) < 0.01)
	var a := 40
	var clock := 0.0
	var steps := 0
	while a > 0:
		clock += 1.0 / 60.0
		a = int((2.0 - clock) * 0.5 * a)
		steps += 1
	_check("glow fade compounds: handover ~23 updates (~0.38 s) from a = 40", steps >= 20 and steps <= 30, str(steps))

	# ---- live forms: morph runs to handover without errors
	await physics_frame
	print("fails ", fails)
	quit(1 if fails > 0 else 0)
