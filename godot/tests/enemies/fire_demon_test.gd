# Headless test: godot --headless --path godot --script res://tests/enemies/fire_demon_test.gd   (docs/enemies/frdm.md, roadmap M4/02)
extends SceneTree
var fails := 0
var shots: Array = []

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _make(target: Node2D, at: Vector2, param := 0) -> EnemyFireDemon:
	var m := EnemyFireDemon.new()
	m.position = at
	m.param = param
	m.facing = -1
	m.spawn_shot = func(s) -> void:
		root.add_child(s)
		shots.append(s)
	root.add_child(m)
	m.setup("res://assets/enemies/frdm00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/frdm00/enemy.json")), target)
	return m

func _until(cond: Callable, n: int) -> bool:
	for i in n:
		await physics_frame
		if cond.call(): return true
	return false

func _fx_count() -> int:
	var n := 0
	for c in root.get_children():
		if c is FxSprite: n += 1
	return n

func _init() -> void:
	SePlayer.enabled = false
	var p := Node2D.new()
	p.position = Vector2(1000, 400)
	root.add_child(p)
	var m := _make(p, Vector2(400, 300))
	for i in 5: await physics_frame
	_check("visible idle, player far", m.state == EnemyFireDemon.S_IDLE and m.jp.visible)
	_check("body point = position + (0, -40), no bob", m.body() == m.position + Vector2(0, -40))
	var j := m.jnt_point()
	_check("before a touch: body rect x -16..16, y -28..36 at the jnt point (hurt only)", m.hurt_boxes().size() == 1 and m.contact_boxes().is_empty()
		and m.hurt_boxes()[0] == Rect2(j + Vector2(-16, -28), Vector2(32, 64)), str(m.hurt_boxes()))
	# the jnt frames are drawn with their OPD pivot on the joint (0x823d2648): torso joint 1 = frame 7, pivot (-1, -49), part (-16, -62)
	var fr7: Dictionary = m.jp.frames[7]
	var s1: Sprite2D = m.jp.sprites[1]
	var ex := float(fr7.ox) - float(fr7.px)
	_check("jnt draw: frame offset = part - pivot", fr7.has("px") and absf((s1.offset.x if not s1.flip_h else -s1.offset.x - fr7.w) - ex) < 0.01, str(s1.offset))
	_check("wing phase starts in [0, 1 s)", m.wing_t >= 0.0 and m.wing_t < 1.0)
	p.position = Vector2(500, 300)
	var woke := await _until(func(): return m.state == EnemyFireDemon.S_WAKE, 5)
	_check("player within 150: wakes", woke)
	var n := 0
	while m.state == EnemyFireDemon.S_WAKE and n < 90:
		await physics_frame
		n += 1
	_check("1 s later: hover (the wake test comes before the timer step)", m.state == EnemyFireDemon.S_HOVER and n >= 60 and n <= 62, str(n))
	await physics_frame
	_check("hover point beside the player, above it", m.off.y <= -55.0 and m.off.y >= -85.0 and absf(m.off.x) >= 55.0)
	var top := 0.0
	for i in 60:
		await physics_frame
		top = maxf(top, m.vel.length())
	_check("hover speed capped at 200", top <= 200.01 and top > 10.0, str(top))
	var picked := await _until(func(): return m.state == EnemyFireDemon.S_RISE or m.state == EnemyFireDemon.S_APPROACH or m.state == EnemyFireDemon.S_BRAKE, 400)
	_check("after 3 s near the point: attack pick", picked, str(m.state))
	# rise entry: RNG bit 3 clear -> straight to the brake (no rise)
	var skipped := 0
	var rose := 0
	for i in 40:
		m._go(EnemyFireDemon.S_RISE)
		m._state(1.0 / 60.0)
		if m.state == EnemyFireDemon.S_BRAKE: skipped += 1
		elif m.state == EnemyFireDemon.S_RISE and m.vel.y <= -99.0: rose += 1
	_check("rise: some skip straight to the brake, the others rise at vy -100", skipped > 3 and rose > 3, "%d / %d" % [skipped, rose])
	# dive kick path
	m._go(EnemyFireDemon.S_BRAKE)
	var kicked := await _until(func(): return m.state == EnemyFireDemon.S_KICK, 400)
	_check("brake -> wind-up -> kick", kicked)
	# wind-up: v = away x 100, a = normalize(v) x -100 -> slows to ~0 over the 1 s (0x8231e8f0)
	m._go(EnemyFireDemon.S_WINDUP)
	m._state(0.0)
	var away: Vector2 = (m.body() - m._tp()).normalized()
	_check("wind-up start: v = 100 away from the player", m.vel.distance_to(away * 100.0) < 0.01, str(m.vel))
	for i in 30: await physics_frame
	_check("wind-up: decelerating (accel opposes v, 100 px/s^2)", m.state == EnemyFireDemon.S_WINDUP and m.acc.length() > 99.0 and m.acc.dot(m.vel) < 0.0 and m.vel.length() < 60.0 and m.vel.length() > 20.0, str(m.vel))
	await _until(func(): return m.state == EnemyFireDemon.S_KICK, 100)
	var fast := 0.0
	for i in 120:
		await physics_frame
		fast = maxf(fast, m.vel.length())
		if m.state == EnemyFireDemon.S_HOVER: break
	_check("kick: fast dash (cap 600), then hover", fast > 250.0 and fast <= 600.01 and m.state == EnemyFireDemon.S_HOVER, str(fast))
	# fireball path
	m._go(EnemyFireDemon.S_APPROACH)
	var shot := await _until(func(): return m.shots > 0, 400)
	_check("approach -> aim -> hold -> shoot: one fireball", shot and m.shots == 1 and shots.size() == 1)
	if shot:
		var f: EnemyFlameShot = shots[0]
		_check("fireball flies along the facing, power = ATK", f.heading.x == m._dir() and f.atk == m.atk and f.atk > 0.0)
		_check("fireball: no bit 8, not breakable (rule 9)", (f.flags & 8) == 0 and not f.has_method("take_player_hit"))
		for i in 60: await physics_frame
		_check("fireball speeds up to <= 400 px/s", is_instance_valid(f) and f.vel.length() > 300.0 and f.vel.length() <= 400.01, str(f.vel) if is_instance_valid(f) else "freed")
		if is_instance_valid(f):
			f.on_player_hit()
			_check("fireball ends when it hits a player", f.ended and not f.harmful)
	var rec := await _until(func(): return m.state == EnemyFireDemon.S_HOVER, 200)
	_check("recovers into hover", rec)
	# the player touches the detect rect -> pts8 boxes, half per update (even 4 / odd 3), contact on
	p.position = m.body() + Vector2(10, 20)
	await physics_frame
	await physics_frame
	var c1 := m.hurt_boxes().size()
	await physics_frame
	var c2 := m.hurt_boxes().size()
	_check("touched: pts8 boxes, even / odd halves alternate", m.touched and c1 + c2 == 7 and (c1 == 4 or c1 == 3) and m.contact_boxes().size() == c2, "%d %d" % [c1, c2])
	# the switch is recomputed: away from the detect rect and the boxes -> body rect again
	m._go(EnemyFireDemon.S_BRAKE)
	m.vel = Vector2.ZERO
	p.position = m.body() + Vector2(149, 0)
	var back := await _until(func(): return not m.touched and m.hurt_boxes().size() == 1, 10)
	_check("player leaves: touch flag clears, body rect again", back)
	# lost target -> visible idle, v 0
	var q := Node2D.new()
	root.add_child(q)
	p.position = m.body() + Vector2(400, 0)
	m.lock = q
	m._go(EnemyFireDemon.S_HOVER)
	q.free()
	await physics_frame
	_check("lost target: visible idle, stopped", m.state == EnemyFireDemon.S_IDLE and m.vel == Vector2.ZERO)
	# hit wake: the attacker (hit_attacker) becomes the lock, not the base target
	var atk_n := Node2D.new()
	root.add_child(atk_n)
	m._go(EnemyFireDemon.S_IDLE)
	m.hit_attacker = atk_n
	m._on_hit_alive()
	_check("hit wake: the attacker becomes the target (0x8231c6f8)", m.lock == atk_n and m.state == EnemyFireDemon.S_WAKE)
	m.hit_attacker = null
	atk_n.free()
	m._go(EnemyFireDemon.S_IDLE)
	# hidden start appears over 2 s with flame puffs
	var h := _make(p, Vector2(1600, 300), 1)
	for i in 3: await physics_frame
	_check("param != 0: hidden, no boxes", h.state == EnemyFireDemon.S_HIDDEN and not h.jp.visible and h.boxes().is_empty())
	p.position = Vector2(1650, 300)
	var ap := await _until(func(): return h.state == EnemyFireDemon.S_APPEAR, 80)
	await physics_frame
	_check("hidden demon wakes into the 2 s appearance", ap and h.jp.modulate.a < 0.1)
	var shown := await _until(func(): return h.state == EnemyFireDemon.S_HOVER, 140)
	_check("appears fully, then hovers; puffs every 0.02 s (~100)", shown and h.jp.modulate.a == 1.0 and h.puffs >= 95 and h.puffs <= 102, str(h.puffs))
	_check("appear puffs are p_com00 effects in the stage", _fx_count() > 0)
	# death: 1.5 s, husk 3 s, removed
	h.kill()
	await physics_frame
	_check("death: stopped, no boxes", h.state == EnemyFireDemon.S_DEATH and h.vel == Vector2.ZERO and h.boxes().is_empty())
	var husk := await _until(func(): return h.state == EnemyFireDemon.S_HUSK, 100)
	await physics_frame
	_check("husk after 1.5 s", husk and h.husk.visible and not h.jp.visible)
	await _until(func(): return h.husk.t > 1.5, 120)
	_check("husk dissolve runs on the husk timer", h.husk.t > 1.5 and h.husk.t < 1.6)
	var gone := await _until(func(): return h.removed, 200)
	_check("removed after the 3 s fade", gone)
	# FD-1: the base Move 0x82241f10 caps the step at dt x 60 x 8 = 8 px per 1/60 s (480 px/s); v is not changed
	var cp := Node2D.new()
	cp.position = Vector2(5000, 400)
	root.add_child(cp)
	var cm := _make(cp, Vector2(400, 300))
	for i in 3: await physics_frame
	cm.state = EnemyFireDemon.S_GONE   # Think does nothing: only the base Move runs
	cm.vel = Vector2(600, 0)
	var x0 := cm.position.x
	cm._physics_process(1.0 / 60.0)
	_check("FD-1: vel 600 moves 8 px in one 1/60 s update, v unchanged", absf(cm.position.x - x0 - 8.0) < 0.001 and cm.vel.x == 600.0, "%s %s" % [cm.position.x - x0, cm.vel])
	cm.vel = Vector2(300, 0)
	x0 = cm.position.x
	cm._physics_process(1.0 / 60.0)
	_check("FD-1: vel 300 moves 5 px (under the cap)", absf(cm.position.x - x0 - 5.0) < 0.001, str(cm.position.x - x0))
	# FD-2 (b): no tile collision in the exe (+0x125 = 0): the demon steers through solid tiles and reaches its point
	var hit := StageHit.load_bin("res://assets/stage00_04/stage00_04_hit.bin")
	var sx := -1
	var sy := -1
	for ty in range(20, 120):
		for tx in range(20, 200):
			var ok := true
			for k in 8:
				if (hit.type_at(tx + k, ty) & 3) == 0: ok = false
			if ok and sx < 0:
				sx = tx
				sy = ty
	_check("a solid row of 8 tiles found on 00_04", sx >= 0)
	cm.hit = hit
	cm.position = Vector2(sx * 16 + 8, sy * 16 + 8 + 40)
	cm.vel = Vector2(240, 0)
	var sx0 := cm.position.x
	for i in 30: cm._physics_process(1.0 / 60.0)
	_check("FD-2: moves through solid tiles (no clip)", absf(cm.position.x - sx0 - 120.0) < 0.5 and cm.vel.x == 240.0, "%s %s" % [cm.position.x - sx0, cm.vel])
	cp.queue_free()
	cm.queue_free()
	# effects free themselves when the owner is gone
	h.queue_free()
	m.queue_free()
	for i in 50: await physics_frame
	_check("flame puffs free themselves (owner removed)", _fx_count() == 0, str(_fx_count()))
	print("DONE fails=%d" % fails)
	quit(1 if fails else 0)
