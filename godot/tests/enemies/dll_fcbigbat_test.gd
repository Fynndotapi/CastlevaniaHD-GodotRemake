# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcbigbat_test.gd   (docs/enemies/DLL_FCbigbat.md)
# Values from the DLL (0x88a91xxx / 0x88a92xxx) and the fireball shot DLL (0x83a11xxx): wake box 192, fly 120 px/s for 0.5 s at the target - (0, 32), hover 1 s,
# dive (wait 1 s, 200 px/s, vy -180/s^2, 1.2 s, never upward), shoot (fireball 150 px/s, 3 s, breakable; Hard +-30 deg), variant 1 (x2 HP, wait 1.5 s),
# player record list, death (FCcommon anim 4) and the effect freed with the owner.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcbigbat/fcbigbat"
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _bat(pos: Vector2, target: Node2D, param := 0, hard := false) -> EnemyDllFcBigbat:
	var b := EnemyDllFcBigbat.new()
	b.position = pos
	b.param = param
	root.add_child(b)
	b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCbigbat")}, target, hard)
	return b

func _step(b: Node, n: int) -> void:
	for i in n:
		b._physics_process(1.0 / 60.0)

func _run_until(b: EnemyDllFcBigbat, s: int, limit := 600) -> int:
	var n := 0
	while b.state != s and n < limit:
		_step(b, 1)
		n += 1
	return n

func _init() -> void:
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(5000, 5000)
	# 1. hang: far target stays; wake inside 192 x 192 (same room)
	var b := _bat(Vector2(100, 100), t)
	_step(b, 3)
	_check("far: hangs", b.state == EnemyDllFcBigbat.S_HANG)
	_check("variant 0 starts in the fly anim, never mirrored", b.spr.animation == "a001" and b.facing == b.art_dir)
	t.position = Vector2(100 + 191, 100 + 191)
	_step(b, 1)
	_check("wake at (191, 191): fly", b.state == EnemyDllFcBigbat.S_FLY, str(b.state))
	_check("player list requested on wake", b.want_players)
	_step(b, 1)
	var want := (Vector2(291, 291 - 32) - Vector2(100, 100)).normalized() * 120.0
	_check("fly v = unit(target - (0, 32) - pos) x 120", b.vel.distance_to(want) < 0.5, "%s %s" % [b.vel, want])
	_check("record list holds the target point", b.player_recs.size() == 1 and b.player_recs[0].pos == t.position)
	var n := _run_until(b, EnemyDllFcBigbat.S_HOVER)
	_check("fly lasts 0.5 s", absi(n - 29) <= 2, str(n))
	var b2 := _bat(Vector2(100, 100), t)
	t.position = Vector2(100 + 192, 100)
	_step(b2, 3)
	_check("dx 192: no wake", b2.state == EnemyDllFcBigbat.S_HANG)
	b2._on_hit_alive()
	_step(b2, 1)
	_check("variant 0: a hit while hanging wakes it", b2.state == EnemyDllFcBigbat.S_FLY, str(b2.state))
	# 2. hover 1 s then dive (target below: 0 < dy < 80, |dx| < 80)
	b.position = Vector2(100, 100)
	b.vel = Vector2.ZERO
	t.position = Vector2(130, 160)
	_step(b, 1)
	n = _run_until(b, EnemyDllFcBigbat.S_DIVE)
	_check("hover 1 s then dive", b.state == EnemyDllFcBigbat.S_DIVE and absi(n - 59) <= 3, str(n))
	_check("dive aims at the record point", b.aim == t.position)
	_step(b, 2)
	_check("dive flaps at anim speed 2, still", b.spr.speed_scale == 2.0 and b.vel == Vector2.ZERO)
	var g := 0
	while b.sub == 0 and g < 120:
		_step(b, 1)
		g += 1
	_check("dive speed 200 toward the aim", b.sub == 1 and absf(b.vel.length() - 200.0) < 0.01, str(b.vel))
	var vy0 := b.vel.y
	_step(b, 30)
	_check("dive: vy falls by 180 / s", absf((b.vel.y - vy0) - (-180.0 * 0.5)) < 1.0, str(b.vel.y - vy0))
	n = _run_until(b, EnemyDllFcBigbat.S_HOVER)
	_check("dive ends after 1.2 s in the hover state, anim speed 1", b.state == EnemyDllFcBigbat.S_HOVER and b.spr.speed_scale == 1.0, str(n))
	var b3 := _bat(Vector2(100, 100), t)
	b3.state = EnemyDllFcBigbat.S_DIVE
	b3.entered = false
	b3.aim = Vector2(200, 0)
	_step(b3, 61)
	_check("dive at a target above goes sideways (never up)", b3.sub == 1 and absf(b3.vel.x - 200.0) < 0.01 and absf(b3.vel.y) < 4.0, str(b3.vel))
	# 3. shoot: target not below -> a fireball at the aim, 150 px/s, then fly again
	var b4 := _bat(Vector2(100, 100), t)
	t.position = Vector2(300, 100)
	b4.tid = t.get_instance_id()
	b4.want_players = true
	_step(b4, 1)
	b4.state = EnemyDllFcBigbat.S_HOVER
	b4.entered = false
	n = _run_until(b4, EnemyDllFcBigbat.S_SHOOT)
	_step(b4, 1)
	_check("shoot: one fireball", b4.shots.size() == 1, str(b4.shots.size()))
	var fb: DllShotFireball = b4.shots[0]
	_check("fireball 150 px/s toward the aim", fb.vel.distance_to(Vector2(150, 0)) < 0.01, str(fb.vel))
	_check("fireball breakable (flags bit 3)", (fb.flags & 8) != 0 and fb.has_method("take_player_hit"))
	n = _run_until(b4, EnemyDllFcBigbat.S_FLY)
	_check("shoot lasts 0.3 s then fly", absi(n - 17) <= 2, str(n))
	var x0 := fb.position.x
	_step(fb, 60)
	_check("fireball moved 150 px in 1 s", absf(fb.position.x - x0 - 150.0) < 1.0, str(fb.position.x - x0))
	_step(fb, 125)
	_check("fireball pops after 3 s (harmless)", fb.state >= 3 and fb.hit_rects().is_empty(), str(fb.state))
	await create_timer(1.0).timeout
	_check("fireball frees itself after the pop", not is_instance_valid(fb))
	var bh := _bat(Vector2(100, 100), t, 0, true)
	bh.aim = Vector2(300, 100)
	bh.state = EnemyDllFcBigbat.S_SHOOT
	bh.entered = false
	_step(bh, 1)
	_check("Hard: three fireballs", bh.shots.size() == 3)
	if bh.shots.size() == 3:
		var a1: float = rad_to_deg(bh.shots[1].vel.angle())
		var a2: float = rad_to_deg(bh.shots[2].vel.angle())
		_check("Hard: +-30 degrees", absf(a1 - 30.0) < 0.1 and absf(a2 + 30.0) < 0.1, "%s %s" % [a1, a2])
	var fb2: DllShotFireball = bh.shots[0]
	fb2.take_player_hit(10.0, 0, Vector2.ZERO)
	_check("a player attack pops the fireball", fb2.state >= 3)
	# 4. variant 1: x2 HP, wait anim, wake -> wait 1.5 s -> fly
	var b5 := _bat(Vector2(100, 100), t, 1)
	var b0 := _bat(Vector2(100, 100), t, 0)
	_step(b5, 1)
	_step(b0, 1)
	_check("variant 1: HP x2", absf(b5.max_hp - 2.0 * b0.max_hp) < 0.01 and b5.hp == b5.max_hp, "%s %s" % [b5.max_hp, b0.max_hp])
	_check("variant 1: wait anim, player list on", b5.spr.animation == "a000" and b5.want_players)
	t.position = Vector2(150, 150)
	_step(b5, 1)
	_check("variant 1 wake -> wait state", b5.state == EnemyDllFcBigbat.S_WAIT, str(b5.state))
	n = _run_until(b5, EnemyDllFcBigbat.S_FLY)
	_check("variant 1 waits 1.5 s, then flies", absi(n - 89) <= 2, str(n))
	# 5. death: FCcommon anim 4, removed at the anim end; effect freed with the owner
	var b6 := _bat(Vector2(100, 100), t)
	_step(b6, 1)
	b6._on_death()
	_step(b6, 1)
	_check("death state 5, part 0 hidden, bossfire shown", b6.state == EnemyDllFcBigbat.S_DEATH and not b6.spr.visible and b6.fx != null and b6.fx.animation == "a004")
	_check("death: player list off", not b6.want_players)
	var fxn := b6.fx
	b6.queue_free()
	await process_frame
	_check("effect freed with the bat", not is_instance_valid(fxn))
	var b7 := _bat(Vector2(100, 100), t)
	_step(b7, 1)
	b7._on_death()
	await create_timer(2.0).timeout
	_check("death ends: removed", b7.done and b7.removed)
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
