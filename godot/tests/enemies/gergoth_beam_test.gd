# Headless test: godot --headless --path godot --script res://tests/enemies/gergoth_beam_test.gd   (roadmap M7/10 part 3)
# The laser through the real stage: StageObjects wires spawn_shot, Gergoth is woken by a hit, forced into state 8 and stepped by hand;
# a live EnemyGergothBeam must land in stage.bones and hurt the player through PlayerDamage.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0
func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	GameInput.setup()
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	so.set_physics_process(false)
	var g := so.boss as EnemyGergoth
	g.set_physics_process(false)
	g.jp.set_process(false)
	var pd := PlayerDamage.new()
	p.add_child(pd)
	pd.setup(p, so)
	pd.set_physics_process(false)
	p.damage = pd
	p.position = g.position + Vector2(-200, -60)
	p.fx = p.position.x
	p.fy = p.position.y
	g.receive_hit(1.0)   # wake
	var t := 0.0
	while t < 20.0 and g.state != EnemyGergoth.S_IDLE:
		so._physics_process(DT); g._physics_process(DT); g.jp._process(DT); t += DT
	_check("awake and idle", g.state == EnemyGergoth.S_IDLE, "state=%d" % g.state)
	g.facing = -1
	g._enter(EnemyGergoth.S_LASER)
	t = 0.0
	while t < 8.0 and g.beams_n == 0:
		so._physics_process(DT); g._physics_process(DT); g.jp._process(DT); t += DT
	_check("beam fired after the 2.5 s charge", g.beams_n == 1 and t >= 2.5 and t < 6.0, "t=%.2f beams=%d state=%d" % [t, g.beams_n, g.state])
	var beams: Array = so.bones.filter(func(b): return is_instance_valid(b) and b is EnemyGergothBeam)
	_check("one live beam in stage.bones, made at the charge start (0x824e1558), harmless while it grows", beams.size() == 1 and not beams[0].harmful and not beams[0].dead, str(beams.size()))
	var t1 := 0.0
	while t1 < 0.6:   # state 3 grow 0.5 s: +0x1c4 is set only at the end of the grow (0x824e18c8)
		so._physics_process(DT); g._physics_process(DT); g.jp._process(DT); t1 += DT
		for bb in beams: bb._physics_process(DT)
	beams = so.bones.filter(func(b): return is_instance_valid(b) and b is EnemyGergothBeam)
	_check("0.6 s after the shot the beam hurts (state 4)", beams.size() == 1 and beams[0].harmful and beams[0].state == EnemyGergothBeam.S_HOLD, str(beams.size()))
	if beams.size() == 1:
		var b: EnemyGergothBeam = beams[0]
		var hp0 := p.hp
		var r = HitCheck.first(b.hit_rects(), p.body_rect())
		_check("beam boxes overlap the player", r != null, "mouth=%s dir=%s" % [b.position, b.dir])
		_check("mouth is above the floor", b.position.y < g.position.y - 40.0, "mouth y %.0f floor y %.0f" % [b.position.y, g.position.y])
		pd._physics_process(DT)
		_check("the beam hurts the player", p.hp < hp0, "hp %s -> %s" % [hp0, p.hp])
	# beam timeline (0x824e18c8, RE 2026-11-14): state 2 hw 71, grow 0.5 s to 48 (harmless), hold until Gergoth's stop 70 ticks after the shot,
	# fade 1.0 s (hw 24 v - 1, still hurting), after-glow 2.0 s (harmless), then off
	var bm := EnemyGergothBeam.new()
	bm.position = Vector2(100, 300)
	root.add_child(bm)
	var dt := 1.0 / 60.0
	bm._physics_process(dt)
	var a0 := bm.half_width()
	var h0 := bm.harmful
	while bm.state == EnemyGergothBeam.S_GROW:
		bm._physics_process(dt)
	_check("hw 71 at the shot (harmless), 48 after 0.5 s (hurting)", absf(a0 - 71.0) < 0.01 and not h0 and absf(bm.half_width() - 48.0) < 0.01 and bm.harmful, "%s %s" % [a0, bm.half_width()])
	bm._physics_process(dt)
	_check("visual scale s = (hw + 1) / 24", absf(bm.s - 49.0 / 24.0) < 1e-4, str(bm.s))
	while bm.state == EnemyGergothBeam.S_HOLD:
		bm._physics_process(dt)
	_check("Gergoth's stop 70 ticks after the shot starts the fade", absf(bm.age - 70.0 / 60.0) < 2.5 / 60.0, str(bm.age))
	for i in 30:
		bm._physics_process(dt)
	_check("fade: hw ~23 half way, still hurting", absf(bm.half_width() - 23.0) < 1.0 and bm.harmful and not bm.hit_rects().is_empty(), str(bm.half_width()))
	for i in 31:
		bm._physics_process(dt)
	_check("after the 1 s fade: after-glow state 6, harmless", bm.state == EnemyGergothBeam.S_AFTER and not bm.harmful and bm.hit_rects().is_empty(), str(bm.state))
	bm._physics_process(dt)
	_check("after-glow: 3 x 64 es10_04 sparkles along the beam", bm.after.size() == 192, str(bm.after.size()))
	for i in 125:
		bm._physics_process(dt)
	_check("off 2.0 s after the fade", bm.dead, str(bm.state))
	# strip shape (0x824e3d20): A / B straight above / below C = start + 32 d, 4096 long, no wall clip
	var sb := EnemyGergothBeam.new()
	sb.position = Vector2(0, 0)
	sb.dir = Vector2(1, 1).normalized()
	root.add_child(sb)
	for i in 32:
		sb._physics_process(dt)
	var rs: Array = sb.hit_rects()
	var c0: Vector2 = sb.rec_c
	_check("strip anchor C = start + 32 d, ends vertical (+-48 in y at C)", c0.distance_to(Vector2(32, 32) / sqrt(2.0)) < 0.01 and rs.any(func(q: Rect2) -> bool: return q.has_point(c0 + Vector2(0, -47))) and rs.any(func(q: Rect2) -> bool: return q.has_point(c0 + Vector2(0, 47))), str(c0))
	_check("strip length 4096 along d", rs.any(func(q: Rect2) -> bool: return q.has_point(c0 + sb.dir * 4090.0)), "")
	# charge (state 1): no hurt, charge scale c grows, 32 particles, glow effects
	var cb := EnemyGergothBeam.new()
	cb.position = Vector2(200, 200)
	root.add_child(cb)
	cb.start_charge()
	for i in 90:
		cb._physics_process(dt)
	var on := cb.parts.filter(func(q): return q.on).size()
	_check("charge: harmless, c grows (0x824e5760), particles spawned within 1 s", not cb.harmful and cb.c >= 1.0 and on >= 20, "c=%.2f on=%d" % [cb.c, on])
	var glows := root.get_children().filter(func(n): return n is FxSprite)
	_check("charge: additive p_es10 glow effects at the charge point (0x824e8b90)", glows.size() > 5 and glows[0].position == cb.charge_pt, str(glows.size()))
	cb.fire()
	cb._physics_process(dt)
	_check("fire: charge visuals off, state 3 grow", cb.state == EnemyGergothBeam.S_GROW and cb.parts.all(func(q): return not q.on), str(cb.state))
	cb.stop()
	cb._physics_process(dt)
	_check("stop during the grow fades from the current timer (> 2)", cb.state == EnemyGergothBeam.S_FADE and cb.half_width() > 48.0, str(cb.half_width()))
	var ch2 := EnemyGergothBeam.new()
	root.add_child(ch2)
	ch2.start_charge()
	ch2._physics_process(dt)
	ch2.stop()
	ch2._physics_process(dt)
	_check("stop while charging: ends at once without a strip (timer 0)", ch2.state == EnemyGergothBeam.S_AFTER and not ch2.harmful and ch2.after.is_empty(), str(ch2.state))
	cb.cancel(); sb.cancel(); ch2.cancel()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
