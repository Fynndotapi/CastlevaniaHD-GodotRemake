# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/soma_souls_g7_test.gd
# Souls gap pass items SO-G7 .. SO-G18 (soma.md "Sonnet fix list (souls gap pass, 2026-11-21)").
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

class PlayerStub extends Node2D:
	var mp := 100000.0
	var facing := 1
	var dead := false
	var slide_t := -1.0
	var in_water_at := Callable()
	var healed := 0
	func heal_int(n: int) -> void:
		healed += n
	func mp_available() -> float:
		return mp
	func spend_mp(c: float) -> void:
		mp -= c
	func target_point() -> Vector2:
		return position + Vector2(0, -20)

class Dummy extends Node2D:
	var hp := 100000.0
	var removed := false
	var got: Array = []
	var half := Vector2(8, 40)
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-half.x, -half.y), Vector2(half.x * 2.0, half.y))]
	func receive_hit(power: float, _fl := 0) -> float:
		got.append(power)
		return power

var world: Node2D
var pl: PlayerStub
var atk: SomaSoulAttack

func _fresh(facing := 1) -> void:
	if world != null:
		world.queue_free()
	world = Node2D.new()
	root.add_child(world)
	pl = PlayerStub.new()
	pl.position = Vector2(500, 300)
	pl.facing = facing
	world.add_child(pl)
	atk = SomaSoulAttack.new()
	world.add_child(atk)
	atk.setup(pl, world, [], null)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SePlayer.enabled = false
	await process_frame
	_g7()
	_g8()
	await _g9()
	_g10()
	_g11()
	await _g12()
	_g15()
	_p5_10()
	_g16()
	print("soma_souls_g7_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

# ---- SO-G7 pop part random flip ----
func _g7() -> void:
	seed(7)
	var n := 0
	var follow := true
	for i in 400:
		var b := SomaSoulFishManBall.new()
		b.setup_soul(1, 1, 10.0)
		if b.pop_mirror:
			n += 1
		root.add_child(b)
		b.start_pop()
		b._redraw()
		if b.pop_spr != null and b.pop_spr.flip_h != b.pop_mirror:
			follow = false
		b.free()
	_check("G7 pop_mirror true 200 +- 40 of 400 fish man fireballs", absi(n - 200) <= 40, "n %d" % n)
	_check("G7 the pop sprite's flip_h follows pop_mirror", follow)

# ---- SO-G8 familiar blink-out / release ----
func _fam(kind := SomaSoulFcFamiliar.BAT, i := 1, count := 1) -> SomaSoulFcFamiliar:
	var f := SomaSoulFcFamiliar.new()
	f.owner_point = func() -> Vector2: return Vector2(500, 300)
	f.owner_facing = func() -> int: return 1
	f.setup_fam(kind, i, count, 1, 10.0, 1)
	root.add_child(f)
	f.set_physics_process(false)
	return f

func _g8() -> void:
	# release after a full blink-in -> removed 0.5 s later, and it keeps moving
	var f := _fam()
	for i in 80:
		f.step(DT)
	var p0 := f.position
	f.release()
	var t := 0.0
	while not f.dead and t < 2.0:
		f.step(DT)
		t += DT
	_check("G8 full blink-in: removed 0.5 s (+- 2 updates: state 4 removes on the next one) after the release", absf(t - 0.5) <= DT * 2.5, "t %.3f" % t)
	_check("G8 it moved during the blink-out", f.position.distance_to(p0) > 1.0)
	f.free()
	# release 0.2 s into the blink-in
	f = _fam()
	for i in 12:
		f.step(DT)
	f.release()
	t = 0.0
	while not f.dead and t < 2.0:
		f.step(DT)
		t += DT
	_check("G8 release 0.2 s into the blink-in: removed ~0.2 s later", absf(t - 0.2) <= DT * 3.0, "t %.3f" % t)
	f.free()
	# release during the attack dash: the dash finishes, then the blink-out
	f = _fam()
	for i in 80:
		f.step(DT)
	f.state = 3
	f.sub = 2
	f.tgt = f.position + Vector2(200, 0)
	f.release()
	f.step(DT)
	_check("G8 an attack in progress ignores the ending", f.state == 3 and not f.dead)
	var guard := 0
	while f.state == 3 and guard < 600:
		f.step(DT)
		guard += 1
	_check("G8 the dash ends back in cruise, then the blink-out removes it", f.state == 2 and not f.dead)
	t = 0.0
	while not f.dead and t < 2.0:
		f.step(DT)
		t += DT
	_check("G8 removed after the dash within 0.5 s", f.dead and t <= 0.55, "t %.3f" % t)
	f.free()
	# three bats: the extras end one update after the first
	var a := _fam(SomaSoulFcFamiliar.BAT, 1, 3)
	var b := _fam(SomaSoulFcFamiliar.BAT, 2, 3)
	b.lead = a
	for i in 80:
		a.step(DT)
		b.step(DT)
	b.release()
	_check("G8 an extra does not take the release itself", not b.ending)
	a.release()
	a.step(DT)
	b.step(DT)
	var same := b.ending
	a.step(DT)
	b.step(DT)
	_check("G8 the extra's ending starts one update after the first's", not same and b.ending)
	a.free()
	b.free()

# ---- SO-G9 chapter-1 soul partials ----
func _g9() -> void:
	_fresh()
	# (a) axe: lob (70, -300), frame trail freed with the axe
	var ax := SomaSoulAxe.new()
	world.add_child(ax)
	ax.setup_soul(1, 1, 10.0)
	_check("G9a axe launch velocity (70, -300)", ax.vel.is_equal_approx(Vector2(70, -300)), str(ax.vel))
	var tr: SoulTrail = ax.dtrail
	_check("G9a axe has a trail (0.5, 1.0, 0.1)", tr != null and tr.life == 0.5 and tr.scale0 == 1.0 and tr.interval == 0.1)
	for i in 20:
		ax.step(DT)
	_check("G9a the trail records while flying", tr.samples.size() > 5)
	ax.n = 1   # first contact / fade
	ax.step(DT)
	_check("G9a the trail stops at the first contact", not tr.shown)
	ax.free()
	_check("G9a the trail is freed with the axe", not is_instance_valid(tr))
	# (b) sniper arrow: blue trail, deleted at the first hit
	var ar := SomaSoulSniper.Arrow.new()
	world.add_child(ar)
	for i in 5:
		ar.step(DT)
	var t2: SoulTrail = ar.dtrail
	_check("G9b arrow trail colour 0x0000ff80 (0.5, 1.0, 0.1)", t2 != null and t2.colour == Color8(0, 0, 255, 0x80) and t2.life == 0.5)
	_check("G9b the arrow trail records in flight", t2.samples.size() >= 3)
	ar.on_hit(null)
	_check("G9b the trail is deleted at once on the first hit", not is_instance_valid(t2))
	ar.free()
	# (c) bat / ghost: anim trail, restarted at alpha 255, stopped at the ending, freed with the familiar
	for cls in [SomaSoulBat, SomaSoulGhost]:
		var b = cls.new()
		b.owner_point = func() -> Vector2: return Vector2(500, 300)
		b.setup_bat(1, 1, 1, 10.0, Vector2(500, 300))
		world.add_child(b)
		var t3: AfterimageTrail = b.dtrail
		_check("G9c %s trail (0.3, 1.0, 0.1)" % cls.get_global_name(), t3 != null and t3.life == 0.3 and t3.interval == 0.1)
		for i in 30:
			b.step(DT)
		_check("G9c trail records once faded in", t3.samples.size() > 3, str(t3.samples.size()))
		b.release()
		b.step(DT)
		_check("G9c the ending stops the sampling", not t3.shown)
		b.free()
		_check("G9c the trail is freed with the familiar", not is_instance_valid(t3))
	# (d) merman: the first contact removes the shot; the holder shows the glow and swells after the release
	var mm := SomaSoulMerman.new()
	mm.hold = -1.0
	world.add_child(mm)
	mm.setup_soul(1, 1, 10.0)
	mm.step(DT)
	_check("G9d the holder makes its glow", mm.glow != null)
	_check("G9d every shot is one droplet + one water shot", mm.spawned.size() == 1)
	var w = mm.spawned[0]
	world.add_child(w)
	w.remove()
	_check("G9d the water shot is removed on its first contact", w.dead and w.is_queued_for_deletion())
	var gl := mm.glow
	mm.release()
	_check("G9d the released holder keeps its glow, swelling", mm.dead and gl.released and not mm.is_queued_for_deletion())
	mm.free()
	# (e) fleaman burn: two emitters (30 + 31 objects), box (-3, -7, 8, 18)
	var fl := SomaSoulFleaman.new()
	world.add_child(fl)
	fl.setup_soul(1, 1, 10.0)
	fl.position = Vector2(300, 100)
	var rc: Rect2 = fl.hit_rects()[0]
	_check("G9e fleaman box (-3, -7, 8, 18) from the point", rc == Rect2(Vector2(297, 93), Vector2(8, 18)), str(rc))
	fl.age = 3.0
	fl.step(DT)
	var bursts := world.get_children().filter(func(n): return n is FxBurst)
	var cnt := bursts.map(func(n): return n.count)
	cnt.sort()
	_check("G9e the burn starts emitters of 30 and 31 objects", cnt == [30, 31], str(cnt))
	_check("G9e the burn stops it (v = 0, hit off)", fl.vel == Vector2.ZERO and fl.hit_rects().is_empty())
	fl.free()
	# (e) floor: the body mover, a floor 40 px down is landed on; the byte airborne goes false
	var h := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for ty in range(8, 23):
		for tx in range(10, 70):
			h.set_grid_type(tx, ty, 0)
	for tx in range(10, 70):
		h.set_grid_type(tx, 21, 1)
	var f2 := SomaSoulFleaman.new()
	f2.stage_hit = h
	world.add_child(f2)
	f2.setup_soul(1, 1, 10.0)
	f2.position = Vector2(300, 300)
	f2.vel = Vector2(0, 50)
	var landed := false
	for i in 120:
		f2.step(DT)
		if not f2.airborne:
			landed = true
			break
	_check("G9e the mover lands it (airborne false) on the floor", landed and absf(f2.position.y - 327.0) < 12.0, "y %.1f" % f2.position.y)
	f2.free()
	# (f) une: box (-8, -12, 18, 15), guard ends it
	var un := SomaSoulUne.new()
	world.add_child(un)
	un.setup_soul(1, 1, 10.0)
	un.position = Vector2(300, 300)
	un.state = 2
	un.harmful = true
	var ur: Rect2 = un.hit_rects()[0]
	_check("G9f une box (-8, -12, 18, 15)", ur == Rect2(Vector2(292, 288), Vector2(18, 15)), str(ur))
	un._on_solid()
	_check("G9f a guard region ends the plant early", un.dead and not un.harmful)
	await process_frame
	var un2 := SomaSoulUne.new()
	world.add_child(un2)
	un2.setup_soul(1, 1, 10.0)
	un2._on_solid()   # still a seed: no effect
	_check("G9f a guard before the plant is up does nothing", not un2.dead)
	un2.free()

# ---- SO-G10 Killer Fish: the host's full water test ----
func _cast_fish() -> SomaSoulKillerFish:
	var id := int(SomaSouls.table()[0x36].id) if 0x36 < ItemCatalog.base_count(ItemDef.KIND_SOUL) else SomaSouls.DLC_KEY + 0x36
	atk.souls.absorbed[id] = 1
	atk.souls.bullet = [id, 0, 0, 0]
	if not atk.request(0):
		return null
	for f in 12:
		atk._physics_process(DT)
	for s in atk.shots:
		if s is SomaSoulKillerFish:
			return s
	return null

func _g10() -> void:
	var rect := Rect2(450, 250, 100, 100)   # a "sluice water" region with no water tiles
	_fresh()
	pl.in_water_at = func(p: Vector2) -> bool: return rect.has_point(p)
	pl.position = Vector2(500, 330)
	var f := _cast_fish()
	_check("G10 the fish takes the player's water Callable", f != null and f.water_at.is_valid())
	if f != null:
		f.step(DT)
		_check("G10 cast inside the sluice-water region: hit on (running)", f.in_water)
	_fresh()
	pl.in_water_at = func(p: Vector2) -> bool: return rect.has_point(p)
	pl.position = Vector2(900, 330)
	var g := _cast_fish()
	if g != null:
		g.step(DT)
		_check("G10 cast outside: stays harmless", not g.in_water and not g.box_on)

# ---- SO-G11 Peepillary probe slots ----
func _g11() -> void:
	for d in [1, -1]:
		var res := {}
		for ofs in [8, 12, 16, 20, 24, 28, 32]:
			var p := SomaSoulPeepillary.new()
			p.setup_soul(1, d, 10.0)
			p.position = Vector2(500, 300)
			var wx := 500.0 + float(ofs * d)
			p.is_solid = func(q: Vector2) -> bool: return absf(q.x - wx) < 0.5 and absf(q.y - 300.0) < 0.5
			res[ofs] = p._probes()
			p.free()
		_check("G11 dir %d: terrain at 8 / 16 / 24 / 32 is found by the ceiling / left / right / floor probes" % d, res[8] and res[16] and res[24] and res[32])
		_check("G11 dir %d: terrain at 12 / 20 / 28 is not (no probe there)" % d, not res[12] and not res[20] and not res[28])

# ---- SO-G12 Persephone heal ----
func _g12() -> void:
	var souls := SomaSouls.new()
	var pk := int(SomaSouls.table()[0x29].id) if 0x29 < ItemCatalog.base_count(ItemDef.KIND_SOUL) else SomaSouls.DLC_KEY + 0x29
	souls.absorbed[pk] = 1
	souls.equip_guardian(pk)
	_fresh()
	pl.position = Vector2(500, 400)
	var foes: Array = []
	var g := SomaGuardian.new()
	root.add_child(g)
	g.setup(pl, world, souls)
	g.set_physics_process(false)
	g.frame(DT, true)
	var v: SomaSoulPersephone = g.bats[0] if g.bats.size() > 0 and g.bats[0] is SomaSoulPersephone else null
	_check("G12 the vacuum exists", v != null)
	if v == null:
		return
	await process_frame
	for i in 2:
		var d := Dummy.new()
		d.position = Vector2(-5000, -5000)
		world.add_child(d)
		foes.append(d)
	g.enemies = foes
	for i in 30:
		g.frame(DT, false)
	_check("G12 no enemy in the region: no heal", pl.healed == 0)
	g.frame(DT, false)
	var mid: Vector2 = (v.attack_box() as Rect2).get_center()
	for d in foes:
		d.position = mid + Vector2(0, 10)
	for i in 70:   # 3 hits per enemy (re-hit 30 f), the 4th is at ~93 frames
		g.frame(DT, false)
	_check("G12 two enemies in the vacuum for 1.05 s heal Soma 6 HP (3 hits each, one per hit)", pl.healed == 6, "healed %d" % pl.healed)
	g.queue_free()

# ---- SO-G15 / G17 Final Guard dome vertex formula and extents (R = 24, before the camera zoom) ----
func _g15() -> void:
	for d in [1, -1]:
		var fg := SomaSoulFinalGuard.new()
		fg.dir = d
		var all_min := Vector2(1e9, 1e9)
		var all_max := Vector2(-1e9, -1e9)
		var lit_min := 1e9
		var lit_max := -1e9
		var lit_rings := 0
		for i in 32:
			for j in 33:
				var v := fg.dome_vertex(i, j)
				all_min = all_min.min(v)
				all_max = all_max.max(v)
				if fg.ring_alpha(i) > 0.0:
					lit_min = minf(lit_min, v.x)
					lit_max = maxf(lit_max, v.x)
			if fg.ring_alpha(i) > 0.0:
				lit_rings += 1
		var lo := -8.21 if d > 0 else -13.95
		var hi := 13.95 if d > 0 else 8.21
		_check("G15/G17 facing %d: vertex x range %.2f .. %.2f" % [d, lo, hi], absf(all_min.x - lo) < 0.05 and absf(all_max.x - hi) < 0.05, "%.3f .. %.3f" % [all_min.x, all_max.x])
		_check("G15/G17 facing %d: y -24 .. +24" % d, absf(all_min.y + 24.0) < 0.05 and absf(all_max.y - 24.0) < 0.05, "%.3f .. %.3f" % [all_min.y, all_max.y])
		var llo := -1.24 if d > 0 else -13.95
		var lhi := 13.95 if d > 0 else 1.24
		_check("G15/G17 facing %d: the lit rings (0..20) span x %.2f .. %.2f" % [d, llo, lhi], lit_rings == 21 and absf(lit_min - llo) < 0.05 and absf(lit_max - lhi) < 0.05, "rings %d, %.3f .. %.3f" % [lit_rings, lit_min, lit_max])
		fg.free()

# SO-P5-10: Final Guard dome vertex colours
func _p5_10() -> void:
	var fg := SomaSoulFinalGuard.new()
	var c := fg.ring_color(10, -1)
	var a10 := roundf(fg.ring_alpha(10) * 255.0)
	_check("SO-P5-10 ring 10 colour = (235, 235, 255, alpha_10) / 255", absf(c.r * 255.0 - 235.0) < 0.01 and absf(c.g * 255.0 - 235.0) < 0.01 and absf(c.b - 1.0) < 1e-6 and absf(c.a * 255.0 - a10) < 0.01 and a10 > 0.0, str(c))
	_check("SO-P5-10 ripple on ring 25 (alpha 0) gives alpha 128", fg.ring_alpha(25) == 0.0 and absf(fg.ring_color(25, 25).a * 255.0 - 128.0) < 0.01)
	_check("SO-P5-10 a lit ring brighter than 128 keeps its alpha", absf(fg.ring_color(0, 0).a * 255.0 - roundf(fg.ring_alpha(0) * 255.0)) < 0.01 and fg.ring_alpha(0) * 255.0 > 128.0)
	fg.free()

# ---- SO-G16 White Dragon bite blend ----
func _g16() -> void:
	var c := Vector2(500, 300)
	var dr := SomaSoulWhiteDragon.new()
	dr.owner_point = func() -> Vector2: return c
	dr.setup_dragon(1, 10.0)
	root.add_child(dr)
	dr.pts = dr.rest_points(c, 1.0, false)
	dr.state = 2
	dr.clock = 0.25 - DT
	var old_head: Vector2 = dr.pts[0]
	var old_p5: Vector2 = dr.pts[6]
	var tg: Array = dr.bite_points(c, 0.5)
	dr.step(DT)
	_check("G16 bite at clock 0.25 (k 0.5): the head moves exactly half way to B(0.5)", (dr.pts[0] as Vector2).is_equal_approx(old_head * 0.5 + (tg[0] as Vector2) * 0.5), str(dr.pts[0]))
	_check("G16 bite: bone 5 moves half way to B(5 k / 16)", (dr.pts[6] as Vector2).is_equal_approx(old_p5 * 0.5 + (tg[6] as Vector2) * 0.5))
	# the head target is B(k), not B(1)
	var b1: Array = dr.bite_points(c, 1.0)
	_check("G16 the bite target head B(k) differs from the full bite point at k 0.5", not (tg[0] as Vector2).is_equal_approx(b1[0]))
	# back phase: clock 1.0 -> w 0.5
	dr.state = 2
	dr.clock = 1.0 - DT
	var h2: Vector2 = dr.pts[0]
	var rest: Array = dr.rest_points(c, 1.0, false)
	dr.step(DT)
	_check("G16 back at clock 1.0 (w 0.5): the head moves half way to the rest curve B'(1)", (dr.pts[0] as Vector2).is_equal_approx(h2 * 0.5 + (rest[0] as Vector2) * 0.5), str(dr.pts[0]))
	dr.free()
	# R. Skele-Dragon part depths: layer 3, depth 10000 (the enemy band)
	var sd := SomaSoulSkeleDragon.new()
	sd.setup_dragon(1, 10.0, 1)
	root.add_child(sd)
	_check("G16b Skele-Dragon parts are drawn in layer 3 at depth 10000 (the enemy band), the head last", sd.z_index == DrawOrder.layer_depth(3, 10000.0) and sd.get_child_count() == 17 and sd.get_child(16) == sd.spr_head)
	sd.free()
