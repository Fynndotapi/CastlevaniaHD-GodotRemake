# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/stage/shell_mover_exe_test.gd
# SO-P6-1: the exact shell body mover 0x82484eb0 (ShellMover.run; docs/enemies/succ.md "Body mover" steps (1)..(6)).
extends SceneTree
var fails := 0
func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _grid() -> StageHit:
	var sh := StageHit.new()
	sh.w = 100; sh.h = 40
	sh.data = PackedByteArray()
	sh.data.resize(sh.w * sh.h * 2)
	for ty in sh.h:
		for tx in sh.w:
			sh.data[(ty * sh.w + tx) * 2 + 1] = 3 if ty >= 20 else 0   # floor from y = 320
	return sh

const RECT := Vector4(0, 5, 5, 0)

func _init() -> void:
	var h := _grid()
	# flat floor: a floor point 4.4 px into the floor: the lift (-5) gets +1, so (int)(y + r1 + 1) ends on the floor top row (320)
	var r := ShellMover.run(h, Callable(), Vector2(100.0, 318.4), Vector2(0, 50), 1.0 / 60.0, RECT, false)
	_check("flat floor: point 4.4 px deep -> (int)(y + r1 + 1) on the floor top row", not r.airborne and int(r.pos.y + 5.0 + 1.0) == 320 and absf(r.pos.y - 314.4) < 1e-4, str(r.pos))
	# resting object: a second pass leaves it where it is
	var r1 := ShellMover.run(h, Callable(), r.pos, Vector2(0, 0), 1.0 / 60.0, RECT, false)
	_check("resting object stays on the first floor row", int(r1.pos.y + 6.0) == 320 and not r1.airborne, str(r1.pos))
	# a 20 px deep floor point: blocked, position truncated, no lift
	var d := ShellMover.run(h, Callable(), Vector2(100.6, 330.3), Vector2(0, 50), 1.0 / 60.0, RECT, false)
	_check("20 px deep floor point: blocked, position truncated, no lift", d.blocked and d.pos == Vector2(100.0, 330.0), str(d.pos))
	# vx = 0, right side point 3 px into a wall: edge -4, then +1 -> x moves by -3
	var w := _grid()
	for ty in 20:
		w.data[(ty * w.w + 50) * 2 + 1] = 3   # wall column x 800..815
	var rw := ShellMover.run(w, Callable(), Vector2(797.0, 100.0), Vector2.ZERO, 1.0 / 60.0, RECT, true)
	_check("vx = 0: right side point 3 px in a wall -> x -3", is_equal_approx(rw.pos.x, 794.0) and rw.airborne, str(rw.pos))
	# leading side point (vx > 0) the same
	var rl := ShellMover.run(w, Callable(), Vector2(797.0, 100.0), Vector2(100, 0), 1.0 / 60.0, RECT, true)
	_check("vx > 0: leading point 3 px in a wall -> x -3", is_equal_approx(rl.pos.x, 794.0), str(rl.pos))
	# type 0xff is a full wall for the edge probe
	w.data[(6 * w.w + 60) * 2 + 1] = 0xff
	var rf := ShellMover.run(w, Callable(), Vector2(956.0, 104.0), Vector2.ZERO, 1.0 / 60.0, RECT, true)   # vx = 0: the edge probe itself (a leading-point pass reads 0xff's bits 0xc0 as slope bits: no push)
	_check("vx = 0, type 0xff cell: pushed out like a wall", is_equal_approx(rf.pos.x, 954.0), str(rf.pos))
	# a slope cell 16 px back of the leading point: no side push
	var s := _grid()
	s.data[(6 * s.w + 60) * 2 + 1] = 3
	var rn := ShellMover.run(s, Callable(), Vector2(956.0, 104.0), Vector2(100, 0), 1.0 / 60.0, RECT, true)
	_check("control: wall cell with air 16 px back -> pushed (-3 + 1)", is_equal_approx(rn.pos.x, 954.0), str(rn.pos))
	s.data[(6 * s.w + 59) * 2 + 1] = 0x41
	var rs := ShellMover.run(s, Callable(), Vector2(956.0, 104.0), Vector2(100, 0), 1.0 / 60.0, RECT, true)
	_check("slope cell 16 px back: no side push", is_equal_approx(rs.pos.x, 956.0), str(rs.pos))
	# slope follow: dy gains k |vx| dt after the lift: 0x41 moving right -> + (follow down), 0x45 -> - (climb); k = 1
	var yy := 0.0
	var sl := _grid()
	sl.data[(19 * sl.w + 10) * 2 + 1] = 0x41
	for y in range(290, 330):   # the first y at which the probe finds the slope floor
		if sl.floor_ofs(168, y + 6) < 0:
			yy = float(y)
			break
	_check("slope floor found for the slope-follow test", yy > 0.0, str(yy))
	var f := sl.floor_ofs(168, int(yy) + 6)
	var vx := 600.0   # |vx| dt = 10
	var a := ShellMover.run(sl, Callable(), Vector2(168.0, yy), Vector2(vx, 0), 1.0 / 60.0, RECT, false)
	var want_a := float(f) + 10.0
	want_a += 1.0 if want_a < 0.0 else 0.0
	_check("0x41 moving right: dy = lift + |vx| dt (k 1), then the negative-dy +1", absf(a.pos.y - (yy + want_a)) < 0.01 and a.type == 0x41, "%s want %.2f type %x" % [a.pos, yy + want_a, a.type])
	sl.data[(19 * sl.w + 10) * 2 + 1] = 0x45
	if sl.floor_ofs(168, int(yy) + 6) < 0:
		var f2 := sl.floor_ofs(168, int(yy) + 6)
		var b := ShellMover.run(sl, Callable(), Vector2(168.0, yy), Vector2(vx, 0), 1.0 / 60.0, RECT, false)
		var want_b := float(f2) - 10.0 + 1.0
		_check("0x45 moving right: dy = lift - |vx| dt (climb)", absf(b.pos.y - (yy + want_b)) < 0.01, "%s want %.2f" % [b.pos, yy + want_b])
	print("RESULT ", "OK" if fails == 0 else "FAILED (%d)" % fails)
	quit(1 if fails else 0)
