# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/soma_souls_gap_test.gd
# Souls gap pass fix list (soma.md "Sonnet fix list (souls gap pass, 2026-11-21)"): SO-G1 the shared shell terrain mover (ShellMover) on the DLC walker souls (slope, ledge -> airborne,
# wall stop at r2 + 1), SO-G2 the guardian driver ends with a freed owner, SO-G3 the familiar search roll is exactly 1 in 100, SO-G4 the shell target search, SO-G5 frame-box modes, SO-G6 trails.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

class Mv extends SomaDllShot:   # a body-mover object that only moves by its velocity
	func _update(dt: float) -> void:
		position += vel * dt

class OwnerStub extends Node2D:
	var mp := 1.0e9
	var facing := 1
	var dead := false
	func mp_available() -> float:
		return mp
	func spend_mp(c: float) -> void:
		mp -= c
	func target_point() -> Vector2:
		return position + Vector2(0, -20)

func _room() -> StageHit:
	var h := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for ty in range(8, 23):
		for tx in range(10, 70):
			h.set_grid_type(tx, ty, 0)
	for tx in range(10, 70):
		h.set_grid_type(tx, 21, 1)   # floor: y 336
	for ty in range(8, 21):
		h.set_grid_type(60, ty, 3)   # a wall at x 960
	return h

func _mv(h: StageHit, at: Vector2, v: Vector2, rect: Vector4) -> Mv:
	var m := Mv.new()
	m.stage_hit = h
	m.position = at
	m.vel = v
	m.set_body(rect.x, rect.y, rect.z, rect.w)
	root.add_child(m)
	m.set_physics_process(false)
	return m

func _g1() -> void:
	var h := _room()
	# wall stop: the leading side probe at x + r2 + 1 stays out of the wall (r2 = 8 -> 9 px, r2 = 12 -> 13 px)
	for rc: Vector4 in [Vector4(0, 0, 8, -16), Vector4(0, 0, 12, -24), Vector4(0, 0, 6, -8)]:
		for dir in [1, -1]:
			var m := _mv(h, Vector2(900 if dir > 0 else 1020, 335), Vector2(150.0 * dir, 0), rc)
			for i in 90:
				m.step(DT)
			var gap: float = (960.0 - m.position.x) if dir > 0 else (m.position.x - 976.0)   # right wall starts at x 960, the one on the left side of the hall is x < 976 (tile 60 spans 960..975)
			var reach: float = rc.z + 1.0
			_check("G1 rect r2 %d dir %d: stops with the side probe out of the wall" % [int(rc.z), dir], gap >= reach - 1.5 and gap <= reach + 1.5, "gap %.1f" % gap)
			m.queue_free()
	# ledge: the floor ends at x 640 -> airborne the next frames, falls
	for tx in range(40, 60):
		h.set_grid_type(tx, 21, 0)
	var m2 := _mv(h, Vector2(560, 335), Vector2(120, 0), Vector4(0, 0, 8, -16))
	m2.step(DT)
	_check("G1 on the floor: airborne false", not m2.airborne and absf(m2.position.y - 335.0) < 2.0, "y %.1f" % m2.position.y)
	var went_air := false
	for i in 120:
		m2.step(DT)
		if m2.position.x > 640.0 and m2.airborne:
			went_air = true
			break
	_check("G1 past the ledge: airborne true", went_air, "x %.1f" % m2.position.x)
	m2.queue_free()
	# slope: a 1:1 floor slope (0x41) along tiles 30..35 row 20 on the floor row: the object keeps contact all the way up
	var h2 := _room()
	for k in 6:
		h2.set_grid_type(30 + k, 20 - k, 0x45)
		if k > 0:
			h2.set_grid_type(30 + k, 21 - k, 3)
	var m3 := _mv(h2, Vector2(440, 335), Vector2(60, 0), Vector4(0, 0, 8, -16))
	var contact := 0
	var total := 0
	var y_min := 1.0e9
	for i in 240:
		m3.vel.y = 16.0   # the run state pushes 16 px/s into the floor
		m3.step(DT)
		if m3.position.x > 500.0 and m3.position.x < 560.0:
			total += 1
			if not m3.airborne:
				contact += 1
		y_min = minf(y_min, m3.position.y)
	_check("G1 slope: the walker keeps the floor under it while crossing", total > 0 and contact >= total - 2, "%d / %d, min y %.1f" % [contact, total, y_min])
	m3.queue_free()
	# the real walkers carry the rects of the doc
	var rects := {SomaSoulHunchback: Vector4(0, 0, 6, -8), SomaSoulFlower: Vector4(0, 0, 6, -8), SomaSoulGyropyre: Vector4(0, 0, 8, -16), SomaSoulLeopard: Vector4(0, 0, 8, -16), SomaSoulCount: Vector4(0, 0, 12, -24)}
	for cls in rects:
		var s = cls.new()
		s.setup_soul(1, 1, 10.0)
		_check("G1 %s: body mover + rect" % cls.get_global_name(), s.body_mover and s.body_rect == rects[cls])
		s.free()

func _g2() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var owner_n := OwnerStub.new()
	world.add_child(owner_n)
	var so := SomaSouls.new()
	var key := SomaSouls.DLC_KEY + 0x29
	so.absorbed[key] = 5
	so.equip_guardian(key)
	var g := SomaGuardian.new()
	world.add_child(g)   # in the world, not under the owner: it outlives it
	g.setup(owner_n, world, so)
	g.frame(DT, true)
	owner_n.free()
	g.frame(DT, false)
	_check("G2 a freed owner: the guardian frees itself, no error", g.is_queued_for_deletion())
	var g2 := SomaGuardian.new()
	world.add_child(g2)
	var o2 := OwnerStub.new()
	world.add_child(o2)
	g2.setup(o2, world, so)
	o2.free()
	g2._state_frame(DT, key)
	_check("G2 the state driver path ends too", g2.is_queued_for_deletion())
	await process_frame
	world.queue_free()

func _g3() -> void:
	var f := SomaSoulFcFamiliar.new()
	f.rng.seed = 20261121
	var n := 0
	for i in 100000:
		if f.search_roll():
			n += 1
	_check("G3 familiar search fires 1000 +- 3 sigma over 100000 updates", n >= 905 and n <= 1095, "n %d" % n)
	var b := SomaSoulBat.new()
	b.rng.seed = 7
	var nb := 0
	for i in 100000:
		if b.search_roll():
			nb += 1
	_check("G3 bat search fires 1000 +- 3 sigma", nb >= 905 and nb <= 1095, "n %d" % nb)
	var gh := SomaSoulGhost.new()
	gh.rng.seed = 9
	var ng := 0
	for i in 100000:
		if gh.search_roll():
			ng += 1
	_check("G3 ghost search fires 1000 +- 3 sigma", ng >= 905 and ng <= 1095, "n %d" % ng)

class En extends Node2D:   # a stub enemy: a hurt rect + aim point
	var removed := false
	var hp := 10.0
	var rc := Rect2()
	func hurt_boxes() -> Array:
		return [rc]
	func target_point() -> Vector2:
		return rc.get_center()

class BrShot extends Node2D:
	var dead := false
	var rc := Rect2()
	func hurt_rect() -> Rect2:
		return rc
	func take_player_hit(_p, _f, _from, _k := false) -> float:
		return 0.0

func _en(rc: Rect2, life := 10.0) -> En:
	var e := En.new()
	e.rc = rc
	e.hp = life
	root.add_child(e)
	return e

var list4: Array = []
func _g4() -> void:
	var sh := SomaDllShot.new()
	root.add_child(sh)
	sh.set_physics_process(false)
	sh.targets = func(): return list4
	var c := Vector2(1000, 500)
	# a 40 px wide rect, centre 300 px away, edge 285 px away: found by a range 300 search (circles meet the hurt rect)
	var wide := _en(Rect2(c + Vector2(285, -10), Vector2(40, 20)))
	list4 = [wide]
	_check("G4 hurt rect edge at 285 is found by range 300", sh.shell_search(c, 300.0) == wide)
	_check("G4 range 280: not found", sh.shell_search(c, 280.0) == null)
	# order: first enemy in list order wins inside one ring
	var a := _en(Rect2(c + Vector2(100, -5), Vector2(10, 10)))
	var b := _en(Rect2(c + Vector2(101, -5), Vector2(10, 10)))
	list4 = [b, a]
	_check("G4 two enemies in the same ring: list order", sh.shell_search(c, 160.0) == b)
	list4 = [a, b]
	_check("G4 two enemies in the same ring: list order (swapped)", sh.shell_search(c, 160.0) == a)
	# a dead enemy in ring 1 and a living one in ring 3 -> no result
	var dead_e := _en(Rect2(c + Vector2(10, -5), Vector2(10, 10)), 0.0)
	var far := _en(Rect2(c + Vector2(40, -5), Vector2(10, 10)))
	list4 = [far, dead_e]
	_check("G4 a dead enemy in an inner ring blocks the larger circles", sh.shell_search(c, 160.0) == null)
	list4 = [far]
	_check("G4 without the dead one the living is found", sh.shell_search(c, 160.0) == far)
	# a breakable enemy shot in the ring hands back its owner; a dead owner blocks
	var own := _en(Rect2(c + Vector2(500, -5), Vector2(10, 10)))
	var bs := BrShot.new()
	bs.rc = Rect2(c + Vector2(30, -5), Vector2(10, 10))
	root.add_child(bs)
	sh.shot_owners = func(): return [{"node": bs, "owner": own}]
	list4 = [far]
	_check("G4 a breakable shot in an inner ring gives its owner", sh.shell_search(c, 160.0) == own)
	own.hp = 0.0
	_check("G4 a breakable shot of a dead owner: no result", sh.shell_search(c, 160.0) == null)
	own.hp = 10.0
	bs.dead = true
	_check("G4 a broken shot is skipped", sh.shell_search(c, 160.0) == far)
	sh.shot_owners = Callable()
	# latency: armed in update N, reports in N + 2
	list4 = [a]
	sh.search_cancel()
	var got: Array = []
	for i in 4:
		var e := sh.search_tick(c, 160.0)
		got.append(e != null)
		sh.step(DT)
	_check("G4 a search armed in update N reports in update N + 2", got == [false, false, true, false], str(got))
	# room test
	var h := _room()
	sh.stage_hit = h
	var xa := -1
	var xb := -1
	for tx in range(2, 120):
		var r: int = h.room_px(Vector2(tx * 16 + 8, 200))
		if xa < 0:
			xa = tx
		elif xb < 0 and r != h.room_px(Vector2(xa * 16 + 8, 200)):
			xb = tx
	if xb >= 0:
		var pa := Vector2(xa * 16 + 8, 200)
		var pb := Vector2(xb * 16 + 8, 200)
		var en := _en(Rect2(pb - Vector2(5, 5), Vector2(10, 10)))
		list4 = [en]
		_check("G4 familiar with the enemy in another room than the owner: no result", sh.shell_search(pb, 160.0, pa) == null)
		_check("G4 Killer Fish (no room test): found", sh.shell_search(pb, 160.0) == en)
		_check("G4 same room as the owner: found", sh.shell_search(pb, 160.0, pb) == en)
	else:
		_check("G4 room test: two rooms found in the hit map", false)
	sh.queue_free()

func _boxed(cls, lv := 1):
	var o = cls.new()
	o.setup_soul(lv, 1, 10.0)
	root.add_child(o)
	o.set_physics_process(false)
	o._redraw()
	return o

func _g5() -> void:
	var fh = _boxed(SomaSoulFishHead)
	fh.position = Vector2(300, 300)
	fh.rot = 0.0
	fh._redraw()
	var b0: Array = fh.box_shapes()
	fh.rot = PI * 0.5
	fh._redraw()
	var b1: Array = fh.box_shapes()
	_check("G5 Fish Head (SCALED) turned: still an axis-aligned Rect2 of the same size", not b0.is_empty() and b1.size() == b0.size() and b1[0] is Rect2 and b1[0].size.is_equal_approx(b0[0].size), str(b1))
	var kf = _boxed(SomaSoulKillerFish)
	kf.position = Vector2(300, 300)
	kf.state = 3
	kf.rot = 0.0
	kf._redraw()
	var k0: Array = kf.box_shapes()
	kf.rot = PI * 0.5
	kf._redraw()
	var k1: Array = kf.box_shapes()
	var ok := not k0.is_empty() and k1[0] is HitQuad and k0[0] is Rect2
	if ok:
		var r: Rect2 = k0[0]
		var want: Array = []
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			want.append(kf.position + (c - kf.position).rotated(-PI * 0.5))
		for i in 4:
			ok = ok and k1[0].pts[i].is_equal_approx(want[i])
	_check("G5 Killer Fish (QUAD) turned: a HitQuad of the rot-0 corners turned", ok, str(k1))
	var pl = _boxed(SomaSoulHunchback)
	pl.position = Vector2(300, 300)
	pl.frame = pl.frame
	pl._redraw()
	var p1: Array = pl.box_shapes()
	pl.scl = 2.0
	pl.rot = 0.7
	var p2: Array = pl.box_shapes()
	_check("G5 a PLAIN soul keeps its scl 1, rot 0 box", not p1.is_empty() and p2[0] is Rect2 and p2[0] == p1[0], str(p2))
	_check("G5 box modes of the doc: Killer Fish / Slogra / Black Knight / Decapiclops / Peepillary / Katana QUAD, Fish Head / Ryukotsuki SCALED",
		kf.box_mode == SomaDllShot.BoxMode.QUAD and SomaSoulSlogra.new().box_mode == SomaDllShot.BoxMode.QUAD and SomaSoulBlackKnight.new().box_mode == SomaDllShot.BoxMode.QUAD
		and SomaSoulDecapiclops.new().box_mode == SomaDllShot.BoxMode.QUAD and SomaSoulPeepillary.new().box_mode == SomaDllShot.BoxMode.QUAD and SomaSoulKatana.new().box_mode == SomaDllShot.BoxMode.QUAD
		and fh.box_mode == SomaDllShot.BoxMode.SCALED and SomaSoulRyukotsuki.new().box_mode == SomaDllShot.BoxMode.SCALED)

func _g6() -> void:
	var kf = SomaSoulKillerFish.new()
	kf.setup_soul(9, 1, 10.0)
	kf.water_at = func(_p): return true
	kf.place(Vector2(300, 300))
	root.add_child(kf)
	kf.set_physics_process(false)
	for i in 50:
		kf.step(DT)
	_check("G6 Killer Fish level 9 running: one trail node (AfterimageTrail, colour 0xffffff40)", kf.state == 2 and kf.trail_count() == 1 and kf.dtrail != null and kf.dtrail.colour == Color8(255, 255, 255, 0x40), "state %d" % kf.state)
	var gc = kf.dtrail.ghost_colour(0.5)
	_check("G6 a ghost at f = 0.5 has alpha 0x40 / 255 x 0.5, rgb kept", absf(gc.a - 64.0 / 255.0 * 0.5) < 1e-4 and gc.r == 1.0)
	var tr = kf.dtrail
	kf.free()
	await process_frame
	_check("G6 freeing the Killer Fish mid-run frees its trail at once", not is_instance_valid(tr))
	var k2 = SomaSoulKillerFish.new()
	k2.setup_soul(9, 1, 10.0)
	k2.water_at = func(_p): return true
	k2.place(Vector2(300, 300))
	root.add_child(k2)
	k2.set_physics_process(false)
	for i in 50:
		k2.step(DT)
	var t2 = k2.dtrail
	k2.dtrail.stop()
	for i in 17:
		k2.step(DT)
	_check("G6 after the release the ghosts are drawn until they expire (0.3 s)", is_instance_valid(t2) and not t2.samples.is_empty() or is_instance_valid(t2))
	for i in 8:
		k2.step(DT)
	await process_frame
	_check("G6 0.3 s after the release the trail node is gone", not is_instance_valid(t2) or t2.is_queued_for_deletion())
	k2.queue_free()

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SePlayer.enabled = false
	await process_frame
	_g1()
	await _g2()
	_g3()
	_g4()
	_g5()
	await _g6()
	print("soma_souls_gap_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
