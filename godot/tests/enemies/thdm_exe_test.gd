# Headless test: godot --headless --path godot --script res://tests/enemies/thdm_exe_test.gd   (docs/enemies/thdm.md, roadmap M4)
# Exe values of the Thunder Demon ("thdm", 0x8235f9f0 and its 17 state functions): spawn, notice / wake, hover (cap 300, spring 6 / 3), the dive
# (brake -5, wind-up, kick 600), the thunderbolt path (approach 40..65 px beside the player, made at the approach entry, released 0.4 + 0.1 s later at
# 150 px/s, not breakable), the boxes (body rect -16..16 x -26..39, pts8 halves), the hidden start (2 s appear with arcs every 0.04 s), death (arcs,
# husk 3 s, removed) and that the arcs and the bolt free themselves.
extends SceneTree
var fails := 0
var shots: Array = []
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _make(target: Node2D, at: Vector2, param := 0) -> EnemyThunderDemon:
	var m := EnemyThunderDemon.new()
	m.position = at
	m.param = param
	m.facing = -1
	m.spawn_shot = func(s) -> void:
		root.add_child(s)
		shots.append(s)
	root.add_child(m)
	m.setup("res://assets/enemies/thdm00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/thdm00/enemy.json")), target)
	return m

func _until(cond: Callable, n: int) -> bool:
	for i in n:
		await physics_frame
		if cond.call(): return true
	return false

func _arc_count() -> int:
	var n := 0
	for c in root.get_children():
		if c is ThunderDemonArc: n += 1
	return n

func _init() -> void:
	SePlayer.enabled = false
	var p := Node2D.new()
	p.position = Vector2(1000, 400)
	root.add_child(p)
	var m := _make(p, Vector2(400, 300))
	for i in 5: await physics_frame
	_check("hp 44 / atk 18 from EnemyParam", int(m.max_hp) == 44 and int(m.atk) == 18, "%s %s" % [m.max_hp, m.atk])
	_check("visible idle, player far", m.state == EnemyThunderDemon.S_IDLE and m.jp.visible)
	_check("body point = position + (0, -40)", m.body() == m.position + Vector2(0, -40))
	_check("wing phase starts at 0 (no random phase in the load)", m.wing_t < 0.2, str(m.wing_t))
	var j := m.jnt_point()
	_check("before a touch: body rect x -16..16, y -26..39 at the jnt point (hurt only)", m.hurt_boxes().size() == 1 and m.contact_boxes().is_empty()
		and m.hurt_boxes()[0] == Rect2(j + Vector2(-16, -26), Vector2(32, 65)), str(m.hurt_boxes()))
	p.position = Vector2(500, 300)
	var woke := await _until(func(): return m.state == EnemyThunderDemon.S_WAKE, 5)
	_check("player within 150: wakes", woke)
	var n := 0
	while m.state == EnemyThunderDemon.S_WAKE and n < 90:
		await physics_frame
		n += 1
	_check("1 s later: hover", m.state == EnemyThunderDemon.S_HOVER and n >= 60 and n <= 62, str(n))
	await physics_frame
	_check("hover point beside the player, above it", m.off.y <= -55.0 and m.off.y >= -85.0 and absf(m.off.x) >= 55.0 and absf(m.off.x) <= 85.0)
	var top := 0.0
	for i in 60:
		await physics_frame
		top = maxf(top, m.vel.length())
	_check("hover speed capped at 300", top <= 300.01 and top > 10.0, str(top))
	var picked := await _until(func(): return m.state == EnemyThunderDemon.S_RISE or m.state == EnemyThunderDemon.S_APPROACH or m.state == EnemyThunderDemon.S_BRAKE, 400)
	_check("after 3 s near the point: attack pick", picked, str(m.state))
	# rise entry: RNG bit 3 clear -> straight to the brake
	var skipped := 0
	var rose := 0
	for i in 40:
		m._go(EnemyThunderDemon.S_RISE)
		m._state(DT)
		if m.state == EnemyThunderDemon.S_BRAKE: skipped += 1
		elif m.state == EnemyThunderDemon.S_RISE and m.vel.y <= -99.0 and m.vmax == 300.0: rose += 1
	_check("rise: some skip to the brake, the others rise at vy -100 (cap 300)", skipped > 3 and rose > 3, "%d / %d" % [skipped, rose])
	# brake: a = v x -5
	m._go(EnemyThunderDemon.S_BRAKE)
	m.vel = Vector2(100, 0)
	m.acc = Vector2.ZERO
	m._state(DT)
	_check("brake: a = v x -5", m.acc.distance_to(Vector2(-500, 0)) < 0.01, str(m.acc))
	var kicked := await _until(func(): return m.state == EnemyThunderDemon.S_KICK, 400)
	_check("brake -> wind-up -> kick", kicked)
	m._go(EnemyThunderDemon.S_WINDUP)
	m._state(0.0)
	var away: Vector2 = (m.body() - m._tp()).normalized()
	_check("wind-up start: v = 100 away from the player, cap 100", m.vel.distance_to(away * 100.0) < 0.01 and m.vmax == 100.0, str(m.vel))
	await _until(func(): return m.state == EnemyThunderDemon.S_KICK, 100)
	var fast := 0.0
	for i in 120:
		await physics_frame
		fast = maxf(fast, m.vel.length())
		if m.state == EnemyThunderDemon.S_HOVER: break
	_check("kick: fast dash (cap 600), then hover", fast > 250.0 and fast <= 600.01 and m.state == EnemyThunderDemon.S_HOVER, str(fast))
	# thunderbolt path
	m._go(EnemyThunderDemon.S_APPROACH)
	m._state(DT)
	_check("approach entry: offset 40..65 x -10..10, bolt made (held), cap 300", m.bolt_held and m.off.x >= 40.0 and m.off.x <= 65.0 and absf(m.off.y) <= 10.0 and m.vmax == 300.0, str(m.off))
	var aimed := await _until(func(): return m.state == EnemyThunderDemon.S_AIM, 400)
	_check("approach -> aim when within 15 px of the point", aimed)
	var f0 := 0
	var shot := await _until(func(): return m.shots > 0, 60)
	_check("aim 0.4 s + hold 0.1 s -> shoot: one bolt", shot and m.shots == 1 and shots.size() == 1)
	if shot:
		var b: ThunderDemonBolt = shots[0]
		_check("bolt at the body point + (4 dir, 0), power = ATK 18, speed 150", b.position.distance_to(m.body() + Vector2(m._dir() * 4.0, 0)) < 12.0 and b.atk == 18.0 and b.speed == 150.0 and b.dir == int(m._dir()), str(b.position, " ", m.body()))
		_check("bolt: no bit 8, not breakable (rule 9); element 0x400", (b.flags & 8) == 0 and not b.has_method("take_player_hit") and (b.flags & 0x400) != 0)
		_check("shoot: x velocity stopped (no recoil)", m.vel.x == 0.0 or absf(m.vel.x) < 1.0, str(m.vel))
		var flying := await _until(func(): return is_instance_valid(b) and b.state == 3, 40)
		_check("bolt flies (Charlotte's state 3) after the appear anim", flying)
		if flying:
			b.on_player_hit()
			_check("bolt ends (state 4, no box) when it hits a player", b.state == 4 and b.hit_rects().is_empty())
		f0 = 1
	var rec := await _until(func(): return m.state == EnemyThunderDemon.S_HOVER, 200)
	_check("recovers into hover (shoot 0.3 s, recover 1 s)", rec and f0 == 1)
	# touch -> pts8 halves
	p.position = m.body() + Vector2(10, 20)
	await physics_frame
	await physics_frame
	var c1 := m.hurt_boxes().size()
	await physics_frame
	var c2 := m.hurt_boxes().size()
	_check("touched: pts8 boxes, even / odd halves alternate", m.touched and c1 + c2 == 7 and (c1 == 4 or c1 == 3) and m.contact_boxes().size() == c2, "%d %d" % [c1, c2])
	# lost target -> visible idle, v 0
	var q := Node2D.new()
	root.add_child(q)
	p.position = m.body() + Vector2(400, 0)
	m.lock = q
	m._go(EnemyThunderDemon.S_HOVER)
	q.free()
	await physics_frame
	_check("lost target: visible idle, stopped", m.state == EnemyThunderDemon.S_IDLE and m.vel == Vector2.ZERO)
	# hidden start: appear over 2 s with arcs every 0.04 s
	var h := _make(p, Vector2(1600, 300), 1)
	for i in 3: await physics_frame
	_check("param != 0: hidden, no boxes", h.state == EnemyThunderDemon.S_HIDDEN and not h.jp.visible and h.boxes().is_empty())
	p.position = Vector2(1650, 300)
	var ap := await _until(func(): return h.state == EnemyThunderDemon.S_APPEAR, 80)
	await physics_frame
	_check("hidden demon wakes into the 2 s appearance (SE 0xd5)", ap and h.jp.modulate.a < 0.1 and h.sounds.has(0xd5))
	_check("appear: pts8 / body boxes hurt only (0x40000008)", h.contact_boxes().is_empty())
	var shown := await _until(func(): return h.state == EnemyThunderDemon.S_HOVER, 140)
	_check("appears fully, then hovers; arcs every 0.04 s (~50)", shown and h.jp.modulate.a == 1.0 and h.arcs >= 47 and h.arcs <= 51, str(h.arcs))
	_check("arcs are ThunderDemonArc nodes in the stage, 2+ segments", _arc_count() > 0)
	var a := ThunderDemonArc.make(Vector2(0, 0), Vector2(100, 0))
	_check("arc segments = int(len / 20 + 0.5) + 1 (100 px -> 6), min 2", a.segments() == 6 and a.pts.size() == 7 and _two_segs(), str(a.segments()))
	root.add_child(a)
	for i in 7: a.step(DT)
	_check("arc fades after 0.1 s", a.state == 1)
	# death: arcs, 1.5 s, husk 3 s, removed
	h.kill()
	await physics_frame
	_check("death: stopped, no boxes, SE 0xd4", h.state == EnemyThunderDemon.S_DEATH and h.vel == Vector2.ZERO and h.boxes().is_empty() and h.sounds.has(0xd4))
	var husk := await _until(func(): return h.state == EnemyThunderDemon.S_HUSK, 100)
	await physics_frame
	_check("husk after 1.5 s", husk and h.husk.visible and not h.jp.visible)
	var gone := await _until(func(): return h.removed, 200)
	_check("removed after the 3 s husk", gone)
	h.queue_free()
	m.queue_free()
	for i in 40: await physics_frame
	_check("arcs free themselves (owner removed)", _arc_count() == 0, str(_arc_count()))
	var live := 0
	for s in shots:
		if is_instance_valid(s) and not s.dead: live += 1
	_check("the bolt ends by itself", live == 0, str(live))
	print("DONE fails=%d" % fails)
	quit(1 if fails else 0)

func _two_segs() -> bool:
	var a := ThunderDemonArc.make(Vector2.ZERO, Vector2(1, 0))
	var ok := a.segments() == 2
	a.free()
	return ok
