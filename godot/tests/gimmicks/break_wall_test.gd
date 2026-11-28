# Headless test: godot --headless --path godot --script res://tests/gimmicks/break_wall_test.gd   (docs/roadmap/M1/56)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [])
	var w: GimmickBreakWall = so.nodes_by_index[99]
	var got := [-1]
	w.broke.connect(func(_w, id): got[0] = id)
	var c := w.rect().get_center()
	_check("wall 99 is solid, item 0xd0035 -> 2374", hit.solid(int(c.x), int(c.y)) and w.item_id == 2374, "%s %d" % [w.rect(), w.item_id])
	# the wall is tile cells (type 3) of the collision grid, not a mover: every 16 px cell of the rect, nothing outside it
	var r0 := w.rect()
	var all_cells := true
	for ty in range(int(r0.position.y) >> 4, int(r0.end.y) >> 4):
		for tx in range(int(r0.position.x) >> 4, int(r0.end.x) >> 4):
			if hit.type_at(tx, ty) != 3:
				all_cells = false
	_check("every 16 px cell of the rect is tile type 3 (0x8237ba94), no mover", all_cells and not hit.movers.has(w) and not w.solid, str(r0))
	# power 0 counts as a hit; the cool-down is the hitting region's re-hit time (0.5 s when it has none)
	w.next_rehit = 0.3
	_check("first hit counts (power 0 too)", w.take_hit(0.0) and w.hits == 2)
	_check("cool-down = the attack's re-hit time 0.3 s", absf(w.cool - 0.3) < 0.001 and w.next_rehit == 0.0, str(w.cool))
	for i in 24: w.step(1.0 / 60.0)   # 0.4 s > 0.3 s
	_check("re-hit after its own 0.3 s (not 0.5 s)", w.cool == 0.0)
	w.hits = 3
	w.cool = 0.0
	SePlayer.played.clear()
	var puffs0 := so.get_children().filter(func(n): return n is AnimatedSprite2D).size()
	_check("hit again with no re-hit time: 0.5 s", w.take_hit(5.0) and w.hits == 2 and absf(w.cool - 0.5) < 0.001)
	var puffs := so.get_children().filter(func(n): return n is AnimatedSprite2D)
	_check("a hit raises 8 dust puffs (0x8237cc78) over the wall", puffs.size() - puffs0 == 8 and puffs[-1].sprite_frames != null and puffs[-1].animation == "a033" and w.rect().grow(1).has_point(puffs[-1].position), str(puffs.size() - puffs0))
	_check("hit sound SE_GM_KUZUREYUKA_START", SePlayer.played.has(SePlayer.cue(0xfd)), SePlayer.cue(0xfd))
	_check("cool-down blocks a second hit at once", not w.take_hit(5.0) and w.hits == 2)
	for i in 32: await physics_frame
	w.take_hit(5.0)
	for i in 32: await physics_frame
	w.take_hit(5.0)
	_check("3rd hit breaks it, drops its item", w.broken and got[0] == 2374, str(got[0]))
	_check("collision cleared (cells type 0)", not hit.solid(int(c.x), int(c.y)) and hit.type_at(int(c.x) >> 4, int(c.y) >> 4) == 0)
	var cols := ((int(w.size.x) + 15) >> 4) + 1
	var rows := ((int(w.size.y) + 15) >> 4) + 1
	_check("grid debris: cols x rows textured pieces of the wall (0x82379c78)", w.debris_n == cols * rows and cols * rows > 0, "%d vs %d x %d" % [w.debris_n, cols, rows])
	var deb = w.debris
	_check("debris emitter node exists, one piece per grid cell, alpha 1, spin 2 pi..3 pi, speed 80..200 within +-30 deg of the push", deb != null and deb.pieces.size() == cols * rows, "%d" % deb.pieces.size())
	var okp := true
	for pc in deb.pieces:
		okp = okp and pc.spin >= TAU - 1e-4 and pc.spin <= 3.0 * PI + 1e-4 and pc.vel.length() >= 79.9 and pc.vel.length() <= 200.1 and pc.alpha == 1.0
	_check("piece parameters from the emitter ctor", okp)
	_check("zero-push default direction is (0, +1) (down)", GimmickBreakWall.DEFAULT_PUSH == Vector2(0, 1) and GimmickBreakWall.DEBRIS_GRAVITY == 250.0)
	# motion: gravity 250, fade from 3.0 s to 3.5 s, freed by 5 s; terrain death
	var p0: Dictionary = deb.pieces[0]
	var vy0: float = p0.vel.y
	deb.hit = null   # free flight first
	deb.step(1.0 / 60.0)
	_check("gravity 250 px/s^2 on vy", absf(p0.vel.y - (vy0 + 250.0 / 60.0)) < 1e-3)
	deb.t = 3.25
	deb.step(1.0 / 60.0)
	_check("alpha 1 - (t - 3.0) / 0.5 after 3.0 s", absf(p0.alpha - (1.0 - (3.25 + 1.0 / 60.0 - 3.0) / 0.5)) < 1e-3, str(p0.alpha))
	deb.t = 3.6
	deb.step(1.0 / 60.0)
	_check("every piece gone at alpha 0 (emitter frees itself)", deb.is_queued_for_deletion())
	# terrain death: a piece about to enter a solid tile dies with a puff
	var d2 := GimmickBreakWall.WallDebris.new()
	d2.tex = deb.tex
	d2.hit = hit
	so.add_child(d2)
	var solid_tile := Vector2(-1, -1)
	for ty in 60:
		for tx in 60:
			if (hit.type_at(tx, ty) & 3) != 0 and hit.type_at(tx, ty - 1) == 0:
				solid_tile = Vector2(tx, ty)
				break
		if solid_tile.x >= 0:
			break
	d2.pieces.append({"c": solid_tile * 16.0 + Vector2(8, -2), "vel": Vector2(0, 600), "ang": 0.0, "spin": 3.0, "poly": PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)]), "uv": PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), "alpha": 1.0, "alive": true})
	d2.step(0.05)
	_check("a piece whose next position has (tile & 3) != 0 dies and puffs", solid_tile.x >= 0 and not d2.pieces[0].alive and d2.puffs == 1, str(solid_tile))
	var pf: FxSprite = null
	for ch in so.get_children():
		if ch is FxSprite and ch.life == 0.5 and absf(ch.modulate.r - 0.8) < 0.01:
			pf = ch
	_check("fix 11: puff = anim 0x21, scale 0.5 -> 1.5 over 0.5 s, fade, grey 0xcccccc, rising 4 px/s, layer 5", pf != null and pf.animation == "a033" and absf(pf.scale.x - 0.5) < 1e-6 and absf(pf.grow - 2.0) < 1e-6 and pf.fade_out and absf(pf.modulate.g - 0.8) < 0.01 and absf(pf.vel.y + 4.0) < 1e-6 and pf.z_index == DrawOrder.FRONT, str(pf.animation if pf else null))
	d2.queue_free()
	_check("SE 0x102 at the break", SePlayer.played.has(SePlayer.cue(0x102)))
	# draw layer / depth (Init p7 / p8): default FRONT; p7 = 1 -> BG band
	_check("default draw layer FRONT", w.layer == 5 and w.spr.z_index == DrawOrder.FRONT, "%d %d" % [w.layer, w.spr.z_index])
	var bg := GimmickBreakWall.add_to(so, {"x": 64, "y": 64, "params": [0, 0, 0, 0, 0, 0, 0, 1, 20000.0]})
	_check("p7 = 1, p8 = 20000 -> layer 2 BG band behind the candles", bg.layer == 2 and bg.depth == 20000.0 and bg.z == DrawOrder.BG_OBJECT - 1 and bg.spr.z_index == bg.z, "%d" % bg.z)
	var l0 := GimmickBreakWall.add_to(so, {"x": 64, "y": 64, "params": [0, 0, 0, 0, 0, 0, 0, 0, 0.0]})
	var lf := GimmickBreakWall.add_to(so, {"x": 64, "y": 64, "params": [0, 0, 0, 0, 0, 0, 0, 3, 0.0]})
	_check("p7 = 0 -> layer 0, other -> FRONT; reveal markers one step above", l0.layer == 0 and lf.layer == 5 and lf._markers.z_index == lf.z + 1)
	# online: the host relay applies the hit on every console, the item spawns there too (world events)
	var ow := GimmickBreakWall.add_to(so, {"x": 3200, "y": 160, "params": [0, 0, 0x00d0017, 0, 0, 0, 0]})
	var got2 := [-1]
	ow.broke.connect(func(_w, id): got2[0] = id)
	for k in 3:
		so.apply_world(ow, "hit", 0.0, 0)
		ow.cool = 0.0
	_check("world 'hit' x3 (receive, power 0) breaks it and reports the item", ow.broken and got2[0] == ow.item_id, str(got2[0]))
	var pks: Array = so.pickups.filter(func(pk): return is_instance_valid(pk) and pk.id == 2374)
	_check("item spawned as a pickup at the wall centre (0x82377e78)", pks.size() == 1 and pks[0].position.distance_to(c) < 1.0 and pks[0].flags == 0, str(pks.size()))
	# Peeping Eye (50, class 11) equipped in the enchant slot reveals the breakable walls (+0x1b0, 0x8237ba10)
	var w2: GimmickBreakWall = null
	for k in so.nodes_by_index:
		if so.nodes_by_index[k] is GimmickBreakWall and not so.nodes_by_index[k].broken:
			w2 = so.nodes_by_index[k]
	var souls := SomaSouls.new()
	GimmickBreakWall.reveal_check = func() -> bool: return souls.reveals_walls()
	await physics_frame
	await physics_frame
	_check("not revealed without the soul", w2 != null and not w2.revealed)
	_check("Peeping Eye equips as enchant", souls.equip_enchant(50) and souls.reveals_walls())
	await physics_frame
	await physics_frame
	_check("revealed with Peeping Eye equipped", w2.revealed)
	var m0 := GimmickBreakWall.marker(0.0)
	_check("marker pulse: alpha (192 + 48 sin(pi/4)) / 255, size 14 + 2 sin(pi/4)", absf(m0[0] - (192.0 + 48.0 * sin(PI / 4.0)) / 255.0) < 0.001 and absf(m0[1] - (14.0 + 2.0 * sin(PI / 4.0))) < 0.001)
	_check("fix 10: marker rim alpha (64 + 48 sin(pi/4)) / 255 (centre yellow, rim white)", absf(m0[2] - (64.0 + 48.0 * sin(PI / 4.0)) / 255.0) < 0.001)
	souls.equip_enchant(0)
	await physics_frame
	await physics_frame
	_check("hidden again when unequipped", not w2.revealed)
	GimmickBreakWall.reveal_check = Callable()
	print("DONE fails=", fails)
	quit(1 if fails else 0)
