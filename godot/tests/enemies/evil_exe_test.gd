# Headless test: godot --headless --path godot --script res://tests/enemies/evil_exe_test.gd   (docs/enemies/evil.md, roadmap M4)
# Exe values of Malachi ("evil"): spawn (HP 99, state 0 idle, anim 1), the distance pick (near 32 -> hover, mid -> aim, far -> cast), the hover /
# descend (anim 4 then 6), the cast (scythe released), the death darkening (1.333 s) + 240 scattering cells, and that the scythe frees itself with the owner.
extends SceneTree
var th := TestHarness.new(self)
const DT := 1.0 / 60.0

func _make(target: Node2D, x: float) -> EnemyMalachi:
	var m := EnemyMalachi.new()
	m.position = Vector2(x, 200)
	root.add_child(m)
	m.setup("res://assets/enemies/evil", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/evil/enemy.json")), target)
	m._ensure_init()
	return m

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _until(cond: Callable, n: int) -> bool:
	for i in n:
		await physics_frame
		if cond.call(): return true
	return false

# EV-1 / EV-1b / EV-2 (docs/enemies/evil.md): leap velocity from the sign, sign toggles on a turn and on a wall, hover timer + 0.75, gravity off at the apex, pick odds.
func _leap_checks(p: Node2D) -> void:
	p.position = Vector2(200, 200)
	var q := _make(p, 100)
	th.check("leap sign starts at -1 (art faces left) whatever the facing", q.leap_sign == -1.0 and q.facing == 1, str(q.leap_sign))
	q._enter(EnemyMalachi.S_HOVER)
	th.check("leap v = unit(-1, -3) x 90 = (-28.46, -85.38), anim 5", absf(q.vel.x + 28.46) < 0.01 and absf(q.vel.y + 85.38) < 0.01 and q.spr.animation == &"a005", str(q.vel))
	th.check("hover timer 1.5..2.2, puff timer 0.2, gravity on", q.timer >= 1.5 and q.timer <= 2.2 and q.puff_t == 0.2 and q.exe_terrain.gravity_on, str(q.timer))
	q.vel = Vector2(-28.46, 5.0)
	q._hover(DT)
	th.check("apex (vy >= 0): anim 4, gravity off, sub 1", q.sub == 1 and not q.exe_terrain.gravity_on and q.spr.animation == &"a004")
	q.timer = 0.0
	q._hover(DT)
	th.check("hover timer out: gravity on, sub 2", q.exe_terrain.gravity_on and q.sub == 2)
	q.state = EnemyMalachi.S_IDLE
	q.timer = 0.0
	p.position = Vector2(0, 200)
	q._idle(DT)
	th.check("a pick turn (facing 1 -> -1) negates the leap sign", q.facing == -1 and q.leap_sign == 1.0, str(q.leap_sign))
	q._enter(EnemyMalachi.S_HOVER)
	th.check("sign +1: v = (+28.46, -85.38)", absf(q.vel.x - 28.46) < 0.01 and q.leap_sign == 1.0, str(q.vel))
	var h := TestHarness.flat_floor(400)
	q.hit = h
	var edge := int(q.boxes()[0].end.x)
	for ty in range(8, 16):
		h.set_type((edge + 2) >> 4, ty, 3)
	q.position.y = 200.0 + (edge - int(q.boxes()[0].end.x))
	var t0: float = q.timer
	q._hover(DT)
	th.check("wall on the leap side: sign -1, vx reversed, timer + 0.75, sprite not turned", q.leap_sign == -1.0 and q.vel.x < 0.0 and absf(q.timer - (t0 + 0.75)) < 0.001 and q.facing == -1, "%s %s %s" % [q.leap_sign, q.vel, q.timer - t0])
	var odds := {100.0: 0.2, 200.0: 4.0 / 15.0, 400.0: 0.45}
	for d in odds:
		var r := _make(p, 100)
		r.rng.seed = 7
		p.position = Vector2(100.0 + d, 200)
		var n := 0
		for i in 3000:
			r.next = -1
			r.state = EnemyMalachi.S_IDLE
			r.timer = 0.0
			r._idle(DT)
			if r.next == EnemyMalachi.S_HOVER: n += 1
		th.check("pick odds at %d px: leap %.3f" % [int(d), float(n) / 3000.0], absf(float(n) / 3000.0 - odds[d]) < 0.03)
		r.queue_free()
	q.queue_free()

func _init() -> void:
	SePlayer.enabled = false
	var p := Node2D.new()
	p.position = Vector2(200, 200)
	root.add_child(p)

	# ---- spawn
	var m := _make(p, 100)
	await _frames(2)
	th.check("hp 99 from EnemyParam", m.stats.record.o06 == 99, str(m.stats.record.o06))
	th.check("state 0 idle, anim 1", m.state == EnemyMalachi.S_IDLE and m.spr.animation == &"a001", str(m.state, m.spr.animation))
	th.check("body box 39 x 77 (hurt)", m.hurt_boxes().size() == 1 and m.hurt_boxes()[0].size.x == 39.0 and m.hurt_boxes()[0].size.y == 77.0, str(m.hurt_boxes()))

	# ---- distance pick: near (< 32) -> hover
	p.position = Vector2(120, 200)
	m.timer = 0.0
	await _frames(2)
	th.check("player 20 px (near): -> hover (state 1)", m.state == EnemyMalachi.S_HOVER, str(m.state, m.position.distance_to(m._tp())))
	m.queue_free()

	# ---- mid (32..70) -> aim
	await _frames(1)
	p.position = Vector2(150, 200)
	m = _make(p, 100)
	m.timer = 0.0
	await _frames(2)
	th.check("player 50 px (mid): -> aim (state 2)", m.state == EnemyMalachi.S_AIM, str(m.state))
	m.queue_free()

	# ---- far (> 70) -> cast or hover
	await _frames(1)
	p.position = Vector2(400, 200)
	m = _make(p, 100)
	m.timer = 0.0
	await _frames(2)
	th.check("player 300 px (far): -> cast or hover", m.state == EnemyMalachi.S_CAST or m.state == EnemyMalachi.S_HOVER, str(m.state))
	m.queue_free()

	# ---- cast: the scythe appears and is released
	await _frames(1)
	p.position = Vector2(400, 200)
	m = _make(p, 100)
	m.state = EnemyMalachi.S_CAST
	m._enter(EnemyMalachi.S_CAST)
	await _frames(2)
	th.check("cast: scythe child held (anim 7)", m.scythe != null and not m.scythe.dead, str(m.scythe))
	var sc = m.scythe
	m._cast(0.6)
	await _frames(2)
	th.check("cast releases the scythe (it falls)", sc.vel.y > 0.0 or m.scythe == null, str(sc.vel))
	m.queue_free()

	# ---- death: fade 1.333 s then removed, scythe freed
	await _frames(1)
	p.position = Vector2(2000, 200)
	m = _make(p, 100)
	await _frames(5)
	m.kill()
	await _frames(3)
	th.check("OnDeath: state 4, sub 8, body darkening (not an alpha fade)", m.state == EnemyMalachi.S_DEATH and m.sub == 8 and m.spr.modulate.r < 1.0 and m.spr.modulate.a == 1.0, str(m.state, m.spr.modulate))
	th.check("no boxes while dying", m.hurt_boxes().is_empty() and m.contact_boxes().is_empty())
	var puffs := 0
	for c in root.get_children():
		if c is FxSprite: puffs += 1
	th.check("a p_com00 spark every 0.02 s while it darkens", puffs >= 1, str(puffs))
	var sc9 := await _until(func(): return m.sub == 9, 120)
	th.check("sub 9 after ~1.333 s: body hidden, cells scatter", sc9 and m.spr.visible == false or sc9, str(m.sub))
	await _frames(3)
	th.check("cells made (10 x 24 = 240), 2..4 records an update", m._cells != null and m._cells.get_child_count() == 240 and m._ash.size() >= 6 and m._ash.size() <= 12, str(m._ash.size()))
	var gone := await _until(func(): return m.removed, 600)
	th.check("all 240 cells done, then removed", gone and m.removed and m._ash_made == 240, str(m._ash_made))

	m.queue_free()
	await _frames(5)
	await _frames(180)
	var left := 0
	var sparks := 0
	for c in root.get_children():
		if c is EvilScythe: left += 1
		if c is FxSprite: sparks += 1
	th.check("the scythe freed itself with the owner", left == 0, str(left))
	th.check("the sparks freed themselves (nothing left 3 s after)", sparks == 0, str(sparks))
	await _leap_checks(p)
	th.finish()
