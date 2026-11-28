# Headless test: godot --headless --path godot --script res://tests/enemies/glasya_labolas_death_test.gd   (docs/enemies/grasha.md "Death", "Puff")
# Death part after 1 s below the fading body, 67 pieces at the frame-21 cell centres, they fall onto a floor and burn out with one puff each,
# the enemy is removed only after the 67th; landing dust (4 puffs per burst at x -23 / -6 / 10 / 23) on hop and slide; puff values; nothing
# stays after the enemy is removed or freed mid-death; rule 9 (pieces and puffs have no hit region).
extends SceneTree
var fails := 0
const FLOOR := 260.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _make(target: Node2D) -> EnemyGlasyaLabolas:
	var g := EnemyGlasyaLabolas.new()
	g.position = Vector2(400, 200)
	g.facing = 1
	g.on_ground = func() -> bool: return g.position.y >= 200.0
	g.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR   # floor 60 px below the feet: pieces drop onto it
	root.add_child(g)
	g.setup("res://assets/enemies/grasha", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/grasha/enemy.json")), target)
	return g

func _fx() -> Array:
	return root.get_children().filter(func(n): return n is FxSprite and not n.is_queued_for_deletion())

func _deaths(n: Node) -> int:
	var k := 1 if n is GlasyaDeath and not n.is_queued_for_deletion() else 0
	for ch in n.get_children():
		k += _deaths(ch)
	return k

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(4000, 200)   # far: it idles
	root.add_child(target)

	# --- puff 0x823229a8 values
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var ok := true
	for i in 200:
		var bias := 0.2 if i % 2 == 0 else 0.0
		var p := GlasyaDeath.puff(root, Vector2(10, 10), bias, r)
		var s1: float = p.scale.x + p.grow * p.life
		ok = ok and p.life >= 0.1 and p.life <= 0.8 and p.scale.x >= 0.1 and p.scale.x <= 0.4 and s1 >= bias + 0.4 - 1e-4 and s1 <= bias + 0.8 + 1e-4
		ok = ok and is_equal_approx(p.alpha, 128.0 / 255.0) and p.fade_out and p.vel.x == 0.0 and p.vel.y <= 0.0 and p.vel.y >= -32.0 and p.animation == "a033"
		ok = ok and not p.has_method("take_player_hit") and not p.has_method("hurt_rect")
	_check("puff: life 0.1..0.8, scale 0.1..0.4 -> bias + 0.4..0.8, alpha 0x80 fading, rise 0..32, anim 0x21, no hit region", ok)
	for i in 60: await physics_frame
	_check("puffs free themselves (life <= 0.8 s)", _fx().is_empty(), str(_fx().size()))

	# --- death sequence
	var g := _make(target)
	for i in 30: await physics_frame
	g.receive_hit(9999.0)
	_check("death state 8", g.state == EnemyGlasyaLabolas.S_DEAD)
	for i in 50: await physics_frame
	_check("first second: death part not shown, body full", (g.death == null or not g.death.visible) and g.spr.modulate == Color.WHITE)
	for i in 14: await physics_frame
	_check("after 1 s: death part shown (67 cells) below the body", g.death != null and g.death.visible and g.death.pieces.size() == 67 and g.death.get_index() < g.spr.get_index())
	var m := g.spr.modulate
	_check("body fades and darkens: colour (a, a, a, a)", m.a < 1.0 and is_equal_approx(m.r, m.a) and is_equal_approx(m.g, m.a) and is_equal_approx(m.b, m.a), str(m))
	var frames_to_9 := 0
	while g.state != EnemyGlasyaLabolas.S_GONE and frames_to_9 < 60:
		await physics_frame
		frames_to_9 += 1
	_check("fade 255 / 960 s, then state 9 (pieces on), body hidden, enemy kept", g.state == EnemyGlasyaLabolas.S_GONE and not g.spr.visible and g.visible and not g.removed and g.death.started, "frames=%d" % frames_to_9)
	var d: GlasyaDeath = g.death
	var rest := true
	for i in 67:
		var cell: Array = GlasyaDeath.CELLS[i]
		var cx := float(cell[0]) + float(cell[2]) * 0.5
		var cy := float(cell[1]) + float(cell[3]) * 0.5
		var want := Vector2(2.0 * g._pivot_x() - cx if g.facing != g.art_dir else cx, cy)
		rest = rest and d.c[i].is_equal_approx(want)
	_check("67 pieces at the frame-21 cell centres (mirrored like the body)", rest)
	var fx_seen := {}
	var puffs := 0
	var fell := false
	var frames := 0
	while not g.removed and frames < 1200:
		await physics_frame
		frames += 1
		for f in _fx():
			if not fx_seen.has(f):
				fx_seen[f] = true
				puffs += 1
		if is_instance_valid(d) and not g.removed:
			for i in 67:
				if d.a[i].y > 1.0: fell = true
	_check("pieces fall (1 in 4 per frame start)", fell)
	_check("each piece burns out on the floor with one puff; removed after the 67th", g.removed and not g.visible and puffs == 67, "puffs=%d frames=%d" % [puffs, frames])
	_check("death node freed with the removal", not is_instance_valid(d) or d.is_queued_for_deletion())
	for i in 60: await physics_frame
	_check("+1 s: no puffs, no death node left", _fx().is_empty() and _deaths(root) == 0, "fx=%d" % _fx().size())
	g.queue_free()

	# --- enemy freed mid-death (pieces falling)
	var g2 := _make(target)
	for i in 5: await physics_frame
	g2.kill()
	var n := 0
	while g2.state != EnemyGlasyaLabolas.S_GONE and n < 200:
		await physics_frame
		n += 1
	for i in 12: await physics_frame
	_check("mid-death: pieces running", _deaths(root) == 1)
	g2.queue_free()
	await physics_frame
	_check("mid-death free: death node goes with the enemy", _deaths(root) == 0)
	for i in 60: await physics_frame
	_check("mid-death free: no effect left after 1 s", _fx().is_empty(), str(_fx().size()))

	# --- landing dust: hop (state 4) and slide (state 5)
	for hop in [true, false]:
		var g3 := _make(target)
		for i in 5: await physics_frame
		g3.state = EnemyGlasyaLabolas.S_HOP if hop else EnemyGlasyaLabolas.S_SLIDE
		g3.sub = 0
		g3.t = 0.0
		var seen := {}
		var offs := []
		var bursts := {}
		var fr := 0
		var done := false
		while fr < 600 and not done:
			await physics_frame
			fr += 1
			if g3.position.y > 200.0: g3.position.y = 200.0
			for f in _fx():
				if not seen.has(f):
					seen[f] = true
					offs.append(roundi(f.position.x - g3.position.x))
					bursts[Engine.get_physics_frames()] = bursts.get(Engine.get_physics_frames(), 0) + 1
			done = g3.state == EnemyGlasyaLabolas.S_IDLE and fr > 30
		var per_burst := bursts.values().all(func(v): return v == 4)
		var xs_ok := offs.all(func(x): return absi(x - -23) <= 1 or absi(x - -6) <= 1 or absi(x - 10) <= 1 or absi(x - 23) <= 1)
		_check("%s: landing dust, 4 puffs per burst at x -23 / -6 / 10 / 23" % ("hop" if hop else "slide"), offs.size() >= 4 and per_burst and xs_ok, "puffs=%d bursts=%s offs=%s" % [offs.size(), str(bursts.values()), str(offs.slice(0, 8))])
		g3.queue_free()
		for i in 60: await physics_frame
		_check("%s: dust frees itself" % ("hop" if hop else "slide"), _fx().is_empty())

	# rule 9: the death part / pieces have no hit region (0x82322f80 registers only the body list +0x108)
	_check("pieces are not player targets", not GlasyaDeath.new().has_method("take_player_hit"))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
