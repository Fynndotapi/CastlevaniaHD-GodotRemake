# Headless test: godot --headless --path godot --script res://tests/characters/maria_fix_test.gd
# Maria fix list 2026-11-15: M-F1 hit flags, DV-A1 / DV-F1 doves, HY-C1 no cull, XW-G1 Xuan Wu guard, ZQ-T1 afterimage on the flag-1 bird, BH-V1 vanish anim.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var thrower_node := Node2D.new()
	thrower_node.position = Vector2(100, 400)
	world.add_child(thrower_node)
	var d := MariaDoves.new()
	d.thrower = thrower_node
	d.setup_doves(1, 5.0, Vector2(100, 375))
	world.add_child(d)
	var q := MariaQingLong.new()
	var z := MariaZhuQue.new()
	z.setup_bird(1, 0, 5.0, Vector2(100, 400))
	world.add_child(z)
	var b := MariaBaiHu.new()
	var n := MariaHymnNote.new()
	await physics_frame
	th.check_eq("M-F1 flags", [d.get_meta("hit_flags"), z.get_meta("hit_flags"), q.exe_flags, b.exe_flags, n.exe_flags], [0x80000022, 0x80020022, 0x80020222, 0x80000422, 0x80000842])
	th.check_eq("DV-A1 anchor feet - 1 - 24", d._anchor(), Vector2(100, 375))
	var f0 := d.dir
	for i in 30:
		d.step(1.0 / 60.0)
	th.check_eq("DV-F1 the dove turns round at the phase change (motion keeps its direction)", [d.dir, d.mdir], [-f0, f0])
	th.check_eq("ZQ-T1 the flag-1 bird has an afterimage trail", z.after != null, true)
	var hn := MariaHymnNote.new()
	hn.setup_note(1, 0, 5.0, Vector2(0, 0), 8, null)
	world.add_child(hn)
	await physics_frame
	hn.position.x = 5000.0
	hn.step(1.0 / 60.0)
	th.check_eq("HY-C1 no 1000 px cull", hn.dead, false)
	# XW-G1
	var p := Player.new()
	world.add_child(p)
	var xw := MariaXuanWu.new()
	xw.player = p
	xw.active = true
	xw.crouched = true
	th.check_eq("XW-G1 crouch hold: x 0.5, flinch only types 0xb / 0xc", [xw.damage_factor(), xw.flinches(1), xw.flinches(0xb)], [0.5, false, true])
	xw.crouched = false
	th.check_eq("XW-G1 stand state: no guard", xw.damage_factor(), 0.0)
	await _bai_hu_ground(world)
	_pivot_tests(world)
	th.finish()

func _grid() -> StageHit:
	var h := StageHit.new()
	h.w = 40
	h.h = 40
	h.data = PackedByteArray()
	h.data.resize(40 * 40 * 2)
	for tx in 40:
		h.set_grid_type(tx, 30, 3)   # floor at y 480
	return h

func _run_bai_hu(h: StageHit, dir: int, x: float, secs: float) -> MariaBaiHu:
	var b := MariaBaiHu.new()
	b.stage_hit = h
	b.is_solid = func(pt: Vector2) -> bool: return h.solid(int(floor(pt.x)), int(floor(pt.y)))
	b.tile_type = func(pt: Vector2) -> int: return BelmontShot.contact_type(h, pt)
	b.setup_bai_hu(dir, 0, 5.0, Vector2(x, 470))
	root.add_child(b)
	for i in int(secs * 60.0):
		b.step(1.0 / 60.0)
	return b

# BH-T2 / BH-G2: probe (12 dir, 0), ground probe at the object point, no landing snap; the run ends at a 16 px step or a wall.
func _bai_hu_ground(_w: Node) -> void:
	var h := _grid()
	var b := MariaBaiHu.new()
	th.check_eq("BH-G2 tile probe (12 dir, 0)", [_probe_of(1), _probe_of(-1)], [Vector2(12, 0), Vector2(-12, 0)])
	b = _run_bai_hu(h, 1, 100.0, 1.0)   # flat floor: it runs, wobbles within 2 px of the floor
	th.check_eq("BH-G2 flat floor: runs (state 1)", b.state, 1)
	th.check_eq("BH-G2 flat floor: y stays at the floor surface (+-2)", absf(b.position.y - 480.0) <= 2.0, true)
	th.check_eq("BH-G2 flat floor: moved on", b.position.x > 200.0, true)
	b.remove()
	for tx_h in [[22, 1], [22, 2]]:   # a 16 px step (one tile) and a wall (two tiles)
		var g := _grid()
		for k in tx_h[1]:
			g.set_grid_type(22, 29 - k, 3)
		var s := _run_bai_hu(g, 1, 100.0, 3.0)
		th.check_eq("BH-G2 %d-tile obstacle ends the run at its edge (ground probe at the point)" % tx_h[1], [s.state >= 2, s.position.x <= 22 * 16.0], [true, true])
		s.remove()
	var t := MariaBaiHu.new()
	t.stage_hit = StageHit.new()
	t.state = 0
	t._on_tile(3)
	th.check_eq("BH-T2 solid 0x03 never wall-stops: state 1, vy 4, full speed", [t.state, t.vel.y, t.vel.x], [1, 4.0, 0.0 + t.speed * t.dir])

func _probe_of(d: int) -> Vector2:
	var b := MariaBaiHu.new()
	b.setup_bai_hu(d, 0, 1.0, Vector2.ZERO)
	return b.probe

# M-P1: the OPD frame pivot shifts sprite and box (Bai Hu P_CAT (13, 16), Qing Long RYU (33, 42)); a zero pivot is a no-op.
func _pivot_tests(_w: Node) -> void:
	for d in [1, -1]:
		var b := MariaBaiHu.new()
		b.setup_bai_hu(d, 0, 1.0, Vector2(100, 100))
		b.position = Vector2.ZERO
		b.set_frame("mws00", 0)
		th.check_eq("M-P1 Bai Hu box dir %d" % d, b.world_box(), Rect2(-13, -16, 24, 16) if d > 0 else Rect2(-11, -16, 24, 16))
		var q := MariaQingLong.new()
		q.setup_qing_long(d, 0, 1.0, Vector2.ZERO)
		q.position = Vector2.ZERO
		q.set_frame("mws00", 6)
		th.check_eq("M-P1 Qing Long box dir %d" % d, q.world_box(), Rect2(-17, -26, 40, 48) if d > 0 else Rect2(-23, -26, 40, 48))
	var k := BelmontShot.new()
	k.base_dir = MariaShot.MWS
	k.dir = 1
	k.set_frame("mws00", 0)
	th.check_eq("M-P1 the pivot is off in the shared Belmont base", k._box, Rect2(0, 0, 24, 16))
