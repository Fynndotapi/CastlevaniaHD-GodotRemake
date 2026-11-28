# Headless test: godot --headless --path godot --script res://tests/enemies/moldy_corpse_parts_test.gd   (docs/enemies/matan0.md "Effect parts")
# Moldy Corpse thread parts 0x8232fa00, death cap pieces 0x8232ff80 + smoke 0x82330600, damaged hook 0x8232f958; every effect frees itself and
# nothing stays after the enemy is removed.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _corpse(at: Vector2, face: int, target: Node2D) -> EnemyMoldyCorpse:
	var m := EnemyMoldyCorpse.new()
	m.position = at
	m.facing = face
	root.add_child(m)
	m.setup("res://assets/enemies/matan0", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/matan0/enemy.json")), target)
	return m

func _of(cls) -> Array:
	return root.get_children().filter(func(n): return is_instance_of(n, cls) and not n.is_queued_for_deletion())

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(2000, 100)   # far: the corpse stays where we put it
	root.add_child(target)

	# --- damaged hook 0x8232f958
	var h := _corpse(Vector2(300, 100), 1, target)
	for i in 3: await physics_frame
	_check("hook: dormant", h.state == EnemyMoldyCorpse.S_WAIT, str(h.state))
	h.receive_hit(1.0)
	_check("hook: hit while dormant -> rise (state 2)", h.state == EnemyMoldyCorpse.S_RISE, str(h.state))
	h.state = EnemyMoldyCorpse.S_STAND
	h.t = 0.5
	h.receive_hit(1.0)
	_check("hook: hit while standing -> walk, timer 0", h.state == EnemyMoldyCorpse.S_WALK and h.t == 0.0, "%d %f" % [h.state, h.t])
	h.queue_free()
	for i in 3: await physics_frame
	for p in _of(MoldPart): p.queue_free()
	await physics_frame

	# --- threads: armed on the first Think in state 3, one flight each
	var m := _corpse(Vector2(400, 100), 1, target)
	m.rng.seed = 7
	for i in 3: await physics_frame
	_check("no threads while dormant", _of(MoldPart).is_empty())
	m.state = EnemyMoldyCorpse.S_STAND
	await physics_frame
	var th := _of(MoldPart)
	_check("4 thread parts at state 3", th.size() == 4, str(th.size()))
	var ok_start := true
	var ok_look := true
	for p in th:
		ok_start = ok_start and absf(p.position.y - (m.position.y - 15.0)) < 4.0 and absf(p.position.x - m.position.x) < 3.0
		ok_look = ok_look and p.z_index == DrawOrder.ENEMY_BACK and p.flip_h == true and p.texture.get_size() == Vector2(8, 8)
	_check("threads start at body + (0, -15)", ok_start, str(th.map(func(p): return p.position)))
	_check("threads: frame 50 (8 x 8), behind the body, mirrored like Init (facing right)", ok_look)
	var x0: Array = th.map(func(p): return p.position.x)
	var y0: Array = th.map(func(p): return p.position.y)
	for i in 5: await physics_frame
	var left: bool = th[0].position.x < x0[0] and th[1].position.x < x0[1]
	var right: bool = th[2].position.x > x0[2] and th[3].position.x > x0[3]
	_check("threads 0 / 1 start left, 2 / 3 right (fan -40 / -20 / 20 / 40 deg)", left and right, str(th.map(func(p): return p.position.x - x0[th.find(p)])))
	for i in 55: await physics_frame
	# every record starts with sway -1 (ctor +0x28): all headings swing left first, bounce at -45 deg
	_check("all threads swing left first (sway -1)", th.all(func(p): return p.sway == 1 or p.ang < deg_to_rad(15.0)), str(th.map(func(p): return rad_to_deg(p.ang))))
	_check("threads rise", th.all(func(p): return p.position.y < m.position.y - 15.0 - 20.0), str(th.map(func(p): return p.position.y - m.position.y)))
	_check("full alpha before t > 200", th.all(func(p): return p.modulate.a == 1.0))
	var n := 61
	var faded := false
	while not _of(MoldPart).is_empty() and n < 400:
		await physics_frame
		n += 1
		if n == 260:
			faded = th.all(func(p): return is_instance_valid(p) and p.modulate.a < 1.0 and p.modulate.a > 0.5)
	_check("fading after call 250", faded)
	_check("threads gone after 282 calls (fade 8 per call from t > 200)", n == 282, str(n))
	m.state = EnemyMoldyCorpse.S_WALK
	for i in 30: await physics_frame
	_check("threads are not re-armed", _of(MoldPart).is_empty())

	# --- death: cap pieces fly, burst into smoke, SE 0x64 twice
	SePlayer.played.clear()
	m.vel = Vector2.ZERO
	m.kill()
	await physics_frame   # death sub 0: caps armed
	var caps := _of(MoldPart)
	_check("2 cap pieces at death", caps.size() == 2, str(caps.size()))
	var c4: MoldPart = caps.filter(func(p): return p.idx == 4)[0] if caps.size() == 2 else null
	var c5: MoldPart = caps.filter(func(p): return p.idx == 5)[0] if caps.size() == 2 else null
	if c4 == null or c5 == null:
		print("DONE fails=", fails + 1)
		quit(1)
		return
	_check("cap 4 = frame 53 at body + (-2 dir, -25), cap 5 = frame 52 at + (3 dir, -25)",
		c4.texture.get_size() == Vector2(24, 29) and c5.texture.get_size() == Vector2(16, 24)
		and c4.position.is_equal_approx(m.position + Vector2(-2, -25)) and c5.position.is_equal_approx(m.position + Vector2(3, -25)),
		"%s %s" % [c4.position - m.position, c5.position - m.position])
	_check("caps drawn below the threads (depth 0.8 < 1.1)", c4.z_index == DrawOrder.ENEMY_BACK - 1)
	var y4 := c4.position.y
	var burst4 := -1
	var burst5 := -1
	var top4 := 0.0
	var x4 := c4.position.x
	var dx4 := 0.0
	var bursts_at4 := -1
	for k in range(1, 40):
		await physics_frame
		if k == 22:
			bursts_at4 = _of(FxBurst).size()
		if burst4 < 0 and is_instance_valid(c4) and not c4.is_queued_for_deletion():
			top4 = c4.position.y
			dx4 = c4.position.x - x4
		if burst4 < 0 and (not is_instance_valid(c4) or c4.is_queued_for_deletion()):
			burst4 = k
		if burst5 < 0 and (not is_instance_valid(c5) or c5.is_queued_for_deletion()):
			burst5 = k
	_check("cap 4 bursts on its 22nd flying frame (t = 21 > 20)", burst4 == 22, str(burst4))
	_check("cap 5 bursts at t > 20 + rand(5, 10) (flying frame 27..32)", burst5 >= 27 and burst5 <= 32, str(burst5))
	_check("cap 4 burst = 3 smoke emitters", bursts_at4 == 3, str(bursts_at4))
	_check("cap 4 flies up ~45..55 px and back (away from the facing)", y4 - top4 > 40.0 and y4 - top4 < 60.0 and dx4 < 0.0, "up %f dx %f" % [y4 - top4, dx4])
	_check("SE 0x64 once per cap", SePlayer.played.count(SePlayer.cue(0x64)) == 2, str(SePlayer.played))
	var puffs := _of(FxSprite)
	_check("smoke puffs live (3 x 20 per cap, short lives already spent)", puffs.size() > 30 and puffs.size() <= 120, str(puffs.size()))
	var ok_puff := puffs.all(func(s): return s.animation == "a033" and s.vel.y <= -10.0 and s.vel.y >= -50.0 and s.life >= 0.2 and s.life <= 1.08 and s.z_index == DrawOrder.EFFECT_ORTHO and s.scale == Vector2.ONE)
	_check("smoke puffs: ani_smoke02, rising 10..50 px/s, life 0.2..1.08 s, scale 1, depth 25000", ok_puff)
	for i in 120: await physics_frame
	_check("smoke gone 2 s after the burst", _of(FxSprite).is_empty() and _of(FxBurst).is_empty(), str(_of(FxSprite).size()))

	# --- owner removed mid-effect: threads + caps + smoke all free themselves
	var m2 := _corpse(Vector2(800, 100), -1, target)
	for i in 3: await physics_frame
	m2.state = EnemyMoldyCorpse.S_STAND
	await physics_frame
	m2.kill()
	for i in 24: await physics_frame   # cap 4 has burst, cap 5 still flying, threads alive
	_check("mid-effect: threads + cap alive, smoke live", _of(MoldPart).size() == 5 and not _of(FxSprite).is_empty(), "%d %d" % [_of(MoldPart).size(), _of(FxSprite).size()])
	_check("mid-effect: unflipped parts for a left-facing corpse", _of(MoldPart).filter(func(p): return p.idx < 4).all(func(p): return not p.flip_h))
	m2.queue_free()
	for i in 3: await physics_frame
	_check("enemy removed: its parts are freed", _of(MoldPart).is_empty(), str(_of(MoldPart).size()))
	for i in 120: await physics_frame
	_check("enemy removed: nothing left after 2 s", _of(FxSprite).is_empty() and _of(FxBurst).is_empty() and _of(MoldPart).is_empty(), str(root.get_children().map(func(c): return c.get_class())))

	# --- reset frees the parts and re-arms the threads (fresh object)
	var m3 := _corpse(Vector2(1200, 100), 1, target)
	for i in 3: await physics_frame
	m3.state = EnemyMoldyCorpse.S_STAND
	await physics_frame
	m3.reset()
	await physics_frame
	_check("reset frees the parts", _of(MoldPart).is_empty())
	m3.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails else 0)
