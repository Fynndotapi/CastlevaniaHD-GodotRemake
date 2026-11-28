# Headless test: godot --headless --path godot --script res://tests/enemies/dll_furyukibi_test.gd   (docs/enemies/DLL_FuRyukibi.md)
# Values from the DLL (0x892913f8 .. 0x89295a70): room probes (-8, 0) / (8, 0) / (0, -8) / (0, 8) growing 8 px per update, hover y = floor - 100, side bounds walls -+ 32, column bounds walls -+ 64
# (16 columns), links DLL_FuKyokotsu (3872, 1248) and DLL_FuDokugan (416, 1624), hold 1.5 s (Hard 1.0), intro 1 s, pick by the souls arrived (700000 / 400000 / 650000 / 900000 thresholds),
# column drop (100 px/s, 1 s, 56 px in 0.3 s, 0.5 s, back), turn over (0.35 / 0.4 / 0.5 / 0.4 / 0.35 s), side dash (300 px/s) and fan (14 x 0.35 s), periodic shots every 2 s,
# souls (A: DLL_FuKyokotsu 9 s, B: DLL_FuDokugan 4 s, 20 wisps each), death (29 effects at 0.1 s + 4 final, SE 0x35).
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_ryukibi/ryukibi"
const DT := 1.0 / 60.0
var fails := 0

class Comp extends Node2D:
	var pub_dead := false
	var pub_pos := Vector2.ZERO

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: EnemyBase, n: int) -> void:
	for i in n:
		e._physics_process(DT)

var finds: Array = []
var comps := {}

func _find(n: String, pt: Vector2, _me: Node) -> Node2D:
	finds.append([n, pt])
	return comps.get(n, null)

func _r(pos: Vector2, target: Node2D, hard := false) -> EnemyDllFuRyukibi:
	var z := EnemyDllFuRyukibi.new()
	z.position = pos
	z.facing = 1
	z.room_at = func(p: Vector2) -> int: return 1 if p.y < 5000.0 else 2
	z.find_enemy = _find
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuRyukibi")}, target, hard)
	return z

func _probe_hit(d: EnemyDllFuRyukibi) -> void:   # the four probes find the walls / ceiling / floor
	d.p_wall_l_ofs.x = -40.0
	d.p_wall_r_ofs.x = 480.0
	d.p_ceil_ofs.y = -56.0
	d.p_floor_ofs.y = 200.0
	d.r_wall_l = 4
	d.r_wall_r = -2
	d.r_ceil = 3
	d.r_floor = -1

func _to_pick(d: EnemyDllFuRyukibi, t: Node2D) -> void:   # init pass, links, then the target in the room, hold, intro
	_step(d, 2)
	_probe_hit(d)
	_step(d, 8)
	t.position = Vector2(500, 300)
	_step(d, 60 * 5)

func _init() -> void:
	SePlayer.enabled = false
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(9000, 9000)   # other room
	var kyo := Comp.new()
	var dok := Comp.new()
	root.add_child(kyo)
	root.add_child(dok)
	comps["DLL_FuKyokotsu"] = kyo
	comps["DLL_FuDokugan"] = dok
	var d := _r(Vector2(600, 300), t)
	_step(d, 1)
	_check("state 0 sub 1: probes on at (-8, 0), (8, 0), (0, -8), (0, 8)", d.state == 0 and d.sub == 1 and d.p_wall_l and d.p_wall_r and d.p_ceil and d.p_floor and d.p_wall_l_ofs == Vector2(-8, 0) and d.p_wall_r_ofs == Vector2(8, 0) and d.p_ceil_ofs == Vector2(0, -8) and d.p_floor_ofs == Vector2(0, 8), "%s %s %s %s" % [d.p_wall_l_ofs, d.p_wall_r_ofs, d.p_ceil_ofs, d.p_floor_ofs])
	d.r_wall_l = 0
	d.r_wall_r = 0
	d.r_ceil = 0
	d.r_floor = 0
	_step(d, 3)
	_check("each probe grows 8 px per update while it finds nothing", d.p_wall_l_ofs.x == -8.0 - 24.0 and d.p_wall_r_ofs.x == 8.0 + 24.0 and d.p_ceil_ofs.y == -8.0 - 24.0 and d.p_floor_ofs.y == 8.0 + 24.0, "%s %s %s %s" % [d.p_wall_l_ofs, d.p_wall_r_ofs, d.p_ceil_ofs, d.p_floor_ofs])
	_probe_hit(d)
	_step(d, 1)
	# left wall = -40 + 4 + 600 = 564, right = 480 - 2 + 600 = 1078, ceiling = -56 + 3 + 300 = 247, floor = 200 - 1 + 300 = 499
	_check("room: floor y 499, ceiling y 247, hover y = floor - 100", d.floor_y == 499.0 and d.ceil_y == 247.0 and d.base_y == 399.0, "%s %s %s" % [d.floor_y, d.ceil_y, d.base_y])
	_check("bounds: walls -+ 32 (596 / 1046), columns -+ 64 (628 / 1014)", d.bound_l == 596.0 and d.bound_r == 1046.0 and d.col_l == 628.0 and d.col_r == 1014.0, "%s %s %s %s" % [d.bound_l, d.bound_r, d.col_l, d.col_r])
	_step(d, 5)
	_check("links searched in order: DLL_FuKyokotsu (3872, 1248), then DLL_FuDokugan (416, 1624)", finds.size() >= 2 and finds[0] == ["DLL_FuKyokotsu", Vector2(3872, 1248)] and finds[1] == ["DLL_FuDokugan", Vector2(416, 1624)], str(finds.slice(0, 3)))
	_check("both links resolved, state 1 (wait)", d.comp[0] == kyo and d.comp[1] == dok and d.dokugan_found and d.state == EnemyDllFuRyukibi.S_WAIT, "%s %s" % [d.state, d.sub])
	_check("wait: the target in another room keeps it waiting", d.state == EnemyDllFuRyukibi.S_WAIT and d.souls_active)
	t.position = Vector2(500, 300)
	_step(d, 1)
	_check("target in the room: hold (state 9) toward the intro", d.state == EnemyDllFuRyukibi.S_HOLD and d.hold_next == EnemyDllFuRyukibi.S_INTRO)
	var held := 0
	while d.state == EnemyDllFuRyukibi.S_HOLD and held < 400:
		_step(d, 1)
		held += 1
	_check("hold lasts 1.5 s", held >= 88 and held <= 92, str(held))
	_check("intro: state 2, y eases from the start y toward the hover y", d.state == EnemyDllFuRyukibi.S_INTRO)
	var y0 := d.position.y
	_step(d, 30)
	_check("intro half way at 0.5 s (linear)", absf(d.position.y - (y0 + (d.base_y - y0) * 0.5)) < 2.0, "%s %s" % [d.position.y, d.base_y])
	_step(d, 40)
	_check("intro ends at the hover y after 1 s, then state 3 (which picks at once: hold 9)", d.position.y == d.base_y and (d.state == EnemyDllFuRyukibi.S_PICK or d.state == EnemyDllFuRyukibi.S_HOLD), "%s %s" % [d.position.y, d.state])
	_check("state 3 entry: anim 5, shot clock + shots on, v = 0", d.spr.animation == "a005" and d.shot_clk_on and d.shots_on and d.vel == Vector2.ZERO)

	# ---- the pick by the souls arrived (0x89293200)
	var counts := {}
	for i in 600:
		d.souls = 0
		d.state = EnemyDllFuRyukibi.S_PICK
		d._pick()
		counts[d.hold_next] = counts.get(d.hold_next, 0) + 1
	_check("pick, no soul: only column (4, ~70 %) or wall fan (7, ~30 %)", counts.size() == 2 and counts.has(4) and counts.has(7) and counts[4] > counts[7] * 1.4 and counts[4] > 330, str(counts))
	counts.clear()
	var rep_ok := true
	for i in 1500:
		d.souls = 1
		d.repeat = 0
		d.state = EnemyDllFuRyukibi.S_PICK
		d._pick()
		counts[d.hold_next] = counts.get(d.hold_next, 0) + 1
		if d.hold_next == 5:
			rep_ok = false   # repeat < 3 caps the roll at 800000: never the turn over
	_check("pick, one soul, repeat < 3: 4 (40 %) / 7 (31 %) / 6 (31 %), never 5", rep_ok and counts.has(4) and counts.has(6) and counts.has(7) and not counts.has(5), str(counts))
	counts.clear()
	for i in 1500:
		d.souls = 1
		d.repeat = 5
		d.state = EnemyDllFuRyukibi.S_PICK
		d._pick()
		counts[d.hold_next] = counts.get(d.hold_next, 0) + 1
	_check("pick, one soul, repeat >= 3: the turn over (10 %) appears and resets the repeat counter", counts.has(5) and counts[5] > 80 and counts[5] < 230, str(counts))
	d.souls = 1
	d.repeat = 5
	for i in 200:
		d.state = EnemyDllFuRyukibi.S_PICK
		d.repeat = 5
		d._pick()
		if d.hold_next == 5:
			break
	_check("... repeat = 0 after a turn over", d.repeat == 0 and d.hold_next == 5, str(d.repeat))
	d.souls = 2
	d.vert = 1.0
	var all5 := true
	for i in 100:
		d.state = EnemyDllFuRyukibi.S_PICK
		d._pick()
		if d.hold_next != 5:
			all5 = false
	_check("pick, two souls, upright: always the turn over", all5)
	counts.clear()
	d.vert = -1.0
	for i in 1500:
		d.state = EnemyDllFuRyukibi.S_PICK
		d._pick()
		counts[d.hold_next] = counts.get(d.hold_next, 0) + 1
	_check("pick, two souls, turned over: 4 (40 %) / 7 (30 %) / 6 (30 %), never 5", counts.has(4) and counts.has(6) and counts.has(7) and not counts.has(5), str(counts))
	d.vert = 1.0
	# column pick: 0 .. 15, never the same twice
	var cols := {}
	var same := false
	var last := d.col
	for i in 400:
		d.state = EnemyDllFuRyukibi.S_PICK
		d.souls = 0
		d._column_pick()
		if d.col == last:
			same = true
		last = d.col
		cols[d.col] = true
	var cmax := 0
	for k in cols.keys():
		cmax = maxi(cmax, k)
	_check("column pick covers 0 .. 15 and never repeats", not same and cmax == 15 and cols.size() == 16, "%s %s" % [cmax, cols.size()])
	d.position.y = 123.0   # a nearer side
	d.position.x = 1000.0
	d._nearer_side()
	_check("nearer side: right bound nearer -> byte 0", not d.side)
	d.position.x = 700.0
	d._nearer_side()
	_check("nearer side: left bound nearer -> byte 1", d.side)

	# ---- state 4: the column drop
	var c := _r(Vector2(700, 300), t)
	_to_pick(c, t)
	c.state = EnemyDllFuRyukibi.S_COLUMN
	c.entered = false
	c.col = 5
	c.position = Vector2(700, c.base_y)
	_step(c, 1)
	var ex: float = (c.col_r - c.col_l) / 16.0 * 5.0 + c.col_l
	_check("column x = left + (right - left) / 16 x col; flies at 100 px/s toward it", c.col_x == ex and absf(c.vel.x - 100.0 * c.dir) < 0.001 and c.dir == (1.0 if ex >= 700.0 else -1.0), "%s %s %s" % [c.col_x, c.vel, c.dir])
	var n := 0
	while c.sub == 0 and n < 600:
		_step(c, 1)
		n += 1
	_check("reaches the column x exactly, v = 0, sub 1", c.position.x == c.col_x and c.vel.x == 0.0 and c.sub == 1, "%s %s" % [c.position.x, c.sub])
	_step(c, 61)
	_check("1 s wait, then the drop begins", c.sub == 2)
	_step(c, 9)
	_check("the 56 px drop is linear over 0.3 s (half way at 0.15 s)", absf(c.position.y - (c.base_y + 56.0 * 0.5)) < 6.0, str(c.position.y - c.base_y))
	_step(c, 12)
	_check("down 56 at 0.3 s, then a 0.5 s wait", c.position.y == c.base_y + 56.0 and c.sub == 3, "%s %s" % [c.position.y, c.sub])
	_step(c, 31)
	_check("rise back over 0.3 s", c.sub == 4)
	_step(c, 20)
	_check("back at the hover y, then state 3 again", c.position.y == c.base_y and (c.sub == 5 or c.state == EnemyDllFuRyukibi.S_PICK), "%s %s" % [c.sub, c.state])

	# ---- state 5: the turn over
	var f := _r(Vector2(700, 300), t)
	_to_pick(f, t)
	f.state = EnemyDllFuRyukibi.S_TURN
	f.entered = false
	f.position = Vector2(700, f.base_y)
	f.souls = 2
	_step(f, 1)
	_check("turn entry: anim 3, shots off, part B shown, part 0 colour 0 (not seen)", f.spr.animation == "a003" and not f.shots_on and f.part_b and f.part0_clear and f.spr.self_modulate.a == 0.0 and f.part_b_spr != null and f.part_b_spr.visible)
	_step(f, 22)
	_check("0.35 s: down 56, sub 1, part B flag on", f.sub == 1 and absf(f.position.y - (f.base_y + 56.0)) < 0.01 and f.part_b_flag, "%s %s" % [f.sub, f.position.y - f.base_y])
	var sq: Array = []
	var stepped_crop_bad := false
	for i in 26:
		_step(f, 1)
		if f.sub == 1:
			sq.append(snappedf(f.scale_y, 0.01))
			if f.part_b_spr != null and f.part_b_spr.visible and absf(f.part_b_spr.region_rect.size.y - 96.0 * f.crop_g) > 0.01:
				stepped_crop_bad = true
	var stepped := true
	for v in sq:
		if absf(v * 10.0 - roundf(v * 10.0)) > 0.011:
			stepped = false
	_check("the part 0 y scale moves in tenths (stepped) down toward 0, x scale stays 1 (record +0x38); part B is cropped to the top g of frame 9 (hook 0x89292788)", stepped and f.scale_x == 1.0 and not stepped_crop_bad, str(sq.slice(0, 8)))
	_check("sub 2: scale 0, part 0 hidden, part B collapsed (g 0), y = start + 48", f.sub == 2 and f.scale_y == 0.0 and f.crop_g == 0.0 and not f.part_b_spr.visible and not f.spr.visible and absf(f.position.y - (f.base_y + 56.0 + 48.0)) < 0.01, "%s %s" % [f.sub, f.position.y - f.base_y])
	var v0: float = f.vert
	_step(f, 32)
	_check("after 0.5 s the vertical sign flips, part 0 shows again, flip bit 0 set", f.vert == -v0 and f.spr.visible and f.vflip and f.sub == 3, "%s %s %s" % [f.vert, f.vflip, f.sub])
	n = 0
	while f.sub == 3 and n < 100:
		_step(f, 1)
		n += 1
	_check("0.4 s growing back: scale 1, y back at the saved y + 56 - 56, part B flag off", f.sub == 4 and f.scale_y == 1.0 and f.crop_g == 1.0 and not f.part_b_flag and absf(f.position.y - (f.base_y + 56.0)) < 0.01 and n >= 18 and n <= 27, "%s %s %s" % [f.sub, f.position.y - f.base_y, n])
	n = 0
	while f.state == EnemyDllFuRyukibi.S_TURN and n < 100:
		_step(f, 1)
		n += 1
	_check("0.35 s up, then state 3; part B hidden, part 0 colour back (0xffffffff)", f.state == EnemyDllFuRyukibi.S_PICK and f.position.y == f.base_y and not f.part_b and not f.part0_clear, "%s %s" % [f.state, f.position.y - f.base_y])
	# turned over: boxes mirrored about the object point
	f.position = Vector2(700, 400)
	f.spr.visible = true
	var bx: Array = f.boxes()
	f.vflip = false
	var bn: Array = f.boxes()
	_check("turned over: the body box is mirrored vertically (-48..47 -> -47..48)", not bx.is_empty() and not bn.is_empty() and absf((bx[0].position.y - 400.0) + (bn[0].position.y - 400.0 + bn[0].size.y)) < 0.01, "%s %s" % [bx, bn])
	f.vflip = true
	f.scale_y = 0.5
	var bq: Array = f.boxes()
	f.scale_y = 1.0
	_check("squash: the box follows the part y scale about the part point (0x823d3700): height 95 -> 47.5, x unscaled", not bq.is_empty() and absf(bq[0].size.y - bx[0].size.y * 0.5) < 0.01 and bq[0].size.x == bx[0].size.x and absf(bq[0].position.y - (400.0 + (bx[0].position.y - 400.0) * 0.5)) < 0.01, str(bq))

	# ---- state 6: the wall dash; state 7: the wall fan
	for fan in [false, true]:
		var w := _r(Vector2(700, 300), t)
		_to_pick(w, t)
		w.state = EnemyDllFuRyukibi.S_FAN if fan else EnemyDllFuRyukibi.S_DASH
		w.entered = false
		w.side = false   # right bound is nearer: fly right, face left
		w.position = Vector2(1000, w.base_y)
		_step(w, 1)
		var nm := "fan" if fan else "dash"
		_check("%s entry: byte 0 faces left, flies right at 100 px/s, shots off, anim 3" % nm, w.dir == -1.0 and absf(w.vel.x - 100.0) < 0.001 and not w.shots_on and w.spr.animation == "a003", "%s %s" % [w.dir, w.vel])
		n = 0
		while w.sub == 0 and n < 300:
			_step(w, 1)
			n += 1
		_check("%s: stops at the right bound 1046" % nm, w.position.x == w.bound_r and w.vel.x == 0.0 and w.sub == 1, "%s %s" % [w.position.x, w.sub])
		var drop := 24.0 if fan else 48.0
		_step(w, 31)
		_check("%s: %d px lower after 0.5 s" % [nm, drop], w.sub == 2 and absf(w.position.y - (w.base_y + drop)) < 0.01, "%s %s" % [w.sub, w.position.y - w.base_y])
		_step(w, 61)
		if fan:
			_check("fan: open head (anim 4), v = 0, counter 0", w.sub == 3 and w.spr.animation == "a004" and w.vel.x == 0.0)
			var s0 := w.shot_log.size()
			_step(w, 60 * 5)
			var fs: Array = w.shot_log.slice(s0)
			_check("fan: 14 pairs of shots, mode 6, id 0x59, flags 0x40001042", fs.size() == 28 and fs.all(func(s): return s.id == 0x59 and s.mode == 6 and s.flags == 0x40001042), str(fs.size()))
			var a1: Vector2 = fs[0].vel
			var a14: Vector2 = fs[26].vel
			_check("fan: first angle +45 deg (cos, sin), last -52.5 deg; second record of a pair mirrored in y", absf(a1.x - (-1.0 * cos(PI / 4.0))) < 0.001 and absf(a1.y - sin(PI / 4.0)) < 0.001 and absf(a14.y - sin(PI / 4.0 - 13.0 * PI / 24.0)) < 0.001 and absf(fs[1].vel.y + fs[0].vel.y) < 0.001, "%s %s" % [a1, a14])
			_check("fan: spawn at y + 36 and y - 32 (upright)", absf(fs[0].pos.y - (w.position.y + 36.0)) < 0.01 and absf(fs[1].pos.y - (w.position.y - 32.0)) < 0.01)
			_check("fan: head closed again (anim 3)", w.spr.animation == "a003" and w.sub >= 4, "%s %s" % [w.spr.animation, w.sub])
		else:
			_check("dash: sub 3, v.x = dir x 300 (left)", w.sub == 3 and absf(w.vel.x + 300.0) < 0.001, "%s %s" % [w.sub, w.vel])
			n = 0
			while w.sub == 3 and n < 400:
				_step(w, 1)
				n += 1
			_check("dash: stops at the left bound 596", w.position.x == w.bound_l and w.vel.x == 0.0 and w.sub == 4, "%s %s" % [w.position.x, w.sub])
		var m := 0
		while w.state != EnemyDllFuRyukibi.S_PICK and m < 600:
			_step(w, 1)
			m += 1
		_check("%s: ends back at the hover y in state 3" % nm, w.state == EnemyDllFuRyukibi.S_PICK and w.position.y == w.base_y, "%s %s" % [w.state, w.position.y - w.base_y])

	# ---- the periodic shots (state 3 on): every 2 s two records
	var p := _r(Vector2(700, 300), t)
	_to_pick(p, t)
	_step(p, 1)
	p.state = EnemyDllFuRyukibi.S_PICK   # stay in the pick state: stop the picks from moving it
	p.shot_clk = 0.0
	var ps := p.shot_log.size()
	p.vel = Vector2.ZERO
	p.shot_clk_on = true
	p.shots_on = true
	p.state = EnemyDllFuRyukibi.S_HOLD   # a long hold keeps it still
	p.hold_dur = 1000.0
	p.entered = false
	p.souls = 0
	_step(p, 125)
	var shots: Array = p.shot_log.slice(ps)
	_check("periodic: 2 records after 2 s (0x11 below, 0x21 above), flags 0x40001042", shots.size() >= 2 and shots[0].mode == 0x111 and shots[1].mode == 0x21 and shots[0].flags == 0x40001042 and shots[0].id == 0x59, str(shots.map(func(s): return s.mode)))
	_check("periodic: spawn y + 36 / y - 32, x + 0 / x + dir x 8", absf(shots[0].pos.y - (p.position.y + 36.0)) < 0.01 and absf(shots[1].pos.y - (p.position.y - 32.0)) < 0.01 and absf(shots[1].pos.x - (p.position.x + p.dir * 8.0)) < 0.01)
	p.souls = 2
	p.vert = -1.0
	p.shot_clk = 1.99
	var p2 := p.shot_log.size()
	_step(p, 3)
	var s2: Array = p.shot_log.slice(p2)
	_check("periodic: turned over with two souls = modes 0x11 | 0x200 and 0x121, y mirrored", s2.size() >= 2 and s2[0].mode == 0x211 and s2[1].mode == 0x121 and absf(s2[0].pos.y - (p.position.y - 36.0)) < 0.01, str(s2.map(func(s): return s.mode)))
	p.shots_on = false
	p.shot_clk = 1.99
	var p3 := p.shot_log.size()
	_step(p, 3)
	_check("shots off: the clock runs, no records", p.shot_log.size() == p3)

	# ---- souls: A = DLL_FuKyokotsu (9 s), B = DLL_FuDokugan (4 s)
	var s := _r(Vector2(700, 300), t)
	_to_pick(s, t)
	kyo.pub_pos = Vector2(3872, 1248)
	dok.pub_pos = Vector2(416, 1624)
	s.state = EnemyDllFuRyukibi.S_HOLD
	s.hold_dur = 1000.0
	s.entered = false
	var sl := s.shot_log.size()
	dok.pub_dead = true
	_step(s, 60)
	_check("Dokugan dead: soul B released, wisps at its point", s.soul_state[1] == 2 and s.soul_count[1] >= 9 and s.soul_state[0] == 1, "%s %s" % [s.soul_state, s.soul_count])
	_step(s, 60 * 3 + 10)
	_check("soul B arrives after 4 s: souls 1, part 2 visible, flash (576, 656) is the second flash table entry only when it is the second", s.souls == 1 and s.soul_vis[1] and s.soul_state[1] == 4, "%s %s" % [s.souls, s.soul_state])
	var wisps: Array = s.shot_log.slice(sl).filter(func(r): return r.id == 0x59 and r.mode == 4)
	_check("exactly 20 wisps for soul B (id 0x59, mode 4)", wisps.size() == 20, str(wisps.size()))
	var fl1: Array = s.shot_log.slice(sl).filter(func(r): return r.id == 0x59 and r.mode == 5)
	_check("arrival flash with the souls count 1 at (576, 624)", fl1.size() == 1 and fl1[0].pos == Vector2(576, 624), str(fl1))
	kyo.pub_dead = true
	_step(s, 60)
	var wa: Array = s.shot_log.slice(sl).filter(func(r): return r.id == 0x59 and r.mode == 4 and r.pos.y < 1500.0)
	_check("Kyokotsu dead: soul A wisps are 32 px above its point (y - 32 +- 16)", wa.size() >= 9 and wa.all(func(r): return absf(r.pos.y - (1248.0 - 32.0)) <= 16.01 and absf(r.pos.x - 3872.0) <= 16.01), str(wa.size()))
	_step(s, 60 * 9)
	_check("soul A arrives after 9 s: souls 2, flash at (576, 656)", s.souls == 2 and s.soul_vis[0] and s.shot_log.slice(sl).any(func(r): return r.mode == 5 and r.pos == Vector2(576, 656)), str(s.souls))
	_step(s, 120)
	var anchor: Vector2 = s.position + Vector2(s.dir * 32.0, -48.0)
	_check("soul A follows to (dir x 32, -48), soul B to (-dir x 32, -48)", s.soul_pos[0].distance_to(anchor) < 40.0 and s.soul_pos[1].distance_to(s.position + Vector2(-s.dir * 32.0, -48.0)) < 40.0, "%s %s" % [s.soul_pos[0], anchor])

	# ---- death
	var dd := _r(Vector2(700, 300), t)
	_to_pick(dd, t)
	dd.kill()
	_step(dd, 1)
	_check("death: state 8, published dead flag, anim frozen, shots off", dd.state == EnemyDllFuRyukibi.S_DYING and dd.pub_dead and dd.spr.speed_scale == 0.0 and not dd.shots_on and not dd.souls_active, str(dd.state))
	var fxn: Array = []
	for i in 400:
		await physics_frame
		_step(dd, 1)
		for ch in root.get_children():
			if ch is AnimatedSprite2D and not ch is EnemyBase and ch.get_parent() == root and not fxn.has(ch):
				fxn.append(ch)
		if dd.done:
			break
	_check("29 random effects then the 4 final ones (33)", dd.effects_made == 33, str(dd.effects_made))
	_check("SE 0x35 with every effect (29 + 1)", dd.sounds.count(0x35) == 30, str(dd.sounds.count(0x35)))
	_check("done after ~3 s: hidden, removed", dd.done and dd.removed and not dd.spr.visible, str(dd.clock))
	for i in 120:
		await physics_frame
	var left := fxn.filter(func(ch): return is_instance_valid(ch) and not ch.is_queued_for_deletion())
	_check("every effect frees itself", left.is_empty() and fxn.size() >= 33, "%s %s" % [left.size(), fxn.size()])
	# Hard
	var h := _r(Vector2(700, 300), t, true)
	_to_pick(h, t)
	_check("Hard: hold 1.0 s, fly speed 150", h.hold_dur == 1.0 and h._speed() == 150.0, "%s %s" % [h.hold_dur, h._speed()])
	print("fails: ", fails)
	quit(fails)
