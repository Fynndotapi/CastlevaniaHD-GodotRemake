# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcbonep_test.gd   (docs/enemies/DLL_FCbonep.md, docs/DLC_ENEMIES.md)
# FCbonep states (wait / aim / flash + fireballs / death) on EnemyDllBase + DllShotFireball (breakable), Hard spread, the 5 s lost timer, death flame frees itself.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcbonep/fcbonep"
const DT := 1.0 / 60.0
var fails := 0
var shots: Array = []

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _bp(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcBonep:
	var z := EnemyDllFcBonep.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	z.spawn_shot = func(s) -> void:
		root.add_child(s)
		shots.append(s)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCbonep")}, target, hard)
	return z

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(190, 216):   # floor row y 640 over x 3040..3455
		hit.set_type(tx, 40, 3)
	var p := Node2D.new()
	root.add_child(p)
	p.position = Vector2(9000, 9000)
	_check("stats row in EnemyParam04", StageObjects._dlc_stats("DLL_FCbonep") != null)

	# 1. spawn drop onto the floor row, state 0, facing from the set.dat flip, art faces right (no mirror when facing right)
	var z := _bp(hit, Vector2(3250, 610), 1, p)
	_check("HP 120 / ATK 18 (EnemyParam04 row)", int(z.max_hp) == 120 and int(z.atk) == 18, "%s %s" % [z.max_hp, z.atk])
	_step(z, 6)
	_check("drops onto the floor (y 640), not airborne, state 0", absf(z.position.y - 640.0) <= 1.0 and not z.airborne and z.state == EnemyDllFcBonep.S_WAIT, "y %.2f s %d" % [z.position.y, z.state])
	_check("gravity on, body registered from frame 0 box", z.terrain.gravity_on and z.terrain.registered)
	_check("facing right: dir 1, not mirrored (art_dir 1)", z.dir == 1.0 and z.facing == z.art_dir)
	_check("visible with a hurt box while waiting", z.spr.visible and not z.hurt_boxes().is_empty())
	var x0 := z.position.x
	_step(z, 30)
	_check("never moves on its own", absf(z.position.x - x0) < 0.01)

	# 2. wake: same room, |dx| < 192, |dy| < 80
	p.position = Vector2(3250 - 192, 640)
	_step(z, 2)
	_check("dx 192: stays in state 0", z.state == EnemyDllFcBonep.S_WAIT)
	p.position = Vector2(3250 - 100, 640 - 80)
	_step(z, 2)
	_check("dy 80: stays in state 0", z.state == EnemyDllFcBonep.S_WAIT)
	p.position = Vector2(3250 - 191, 640 - 79)
	_step(z, 1)
	_check("dx 191, dy 79: state 1", z.state == EnemyDllFcBonep.S_AIM, str(z.state))
	_step(z, 1)
	_check("state 1 entry from state 0: timer = frand(0, 3)", z.timer >= 0.0 and z.timer <= 3.0 + DT)
	_check("turns to the player (left: dir -1, mirrored)", z.dir == -1.0 and z.facing != z.art_dir)

	# 3. the countdown: timer > 3 -> state 2; flash 1.0 s (anim 1), then a fireball on the next update and another 0.5 s later, then state 1 with timer 0
	shots.clear()
	z.timer = 2.99
	_step(z, 1)
	_check("timer passes 3.0: state 2", z.state == EnemyDllFcBonep.S_FIRE, str(z.state))
	_step(z, 1)
	_check("state 2: anim 1 (flash)", z.spr.animation == "a001")
	var n := 0
	while z.sub == 0 and n < 200:
		_step(z, 1)
		n += 1
	_check("flash lasts 1.0 s, then anim 0", absf(n * DT - 1.0) < 2.5 * DT and z.spr.animation == "a000", "%.3f s" % (n * DT))
	_check("no fireball during the flash", shots.is_empty())
	_step(z, 1)
	_check("first fireball on the next update", shots.size() == 1, str(shots.size()))
	var f: DllShotFireball = shots[0]
	_check("fireball at (x, y - 20), flying left at 150 px/s (facing flag), flags 0x4000010a", f.position.distance_to(z.position + Vector2(0, -20)) < 3.0 and absf(f.vel.x + 150.0) < 0.01 and f.vel.y == 0.0 and f.flags == 0x4000010a, "%s %s" % [f.position, f.vel])
	_check("fireball power = ATK", absf(f.atk - z.atk) < 0.01)
	n = 0
	while shots.size() < 2 and n < 100:
		_step(z, 1)
		n += 1
	_check("second fireball 0.5 s later", absf((n) * DT - 0.5) < 2.5 * DT, "%.3f" % (n * DT))
	_step(z, 1)
	_check("after 2 fireballs: state 1, timer restarts at 0 (full 3 s)", z.state == EnemyDllFcBonep.S_AIM and z.timer < 0.05, "s %d t %.3f" % [z.state, z.timer])

	# 4. breakable fireball (rule 9) + 3 s pop
	_check("fireball: breakable (flag bit 3), has a hurt rect", (f.flags & 8) != 0 and f.hurt_rect().size.x > 0.0)
	var g := shots[1] as DllShotFireball
	g.take_player_hit(5.0, 0, Vector2.ZERO)
	_check("fireball: a player attack pops it (box off)", g.state >= 3 and g.hit_rects().is_empty())

	# 5. lost timer: player leaves the range for > 5 s -> state 0
	p.position = Vector2(9000, 9000)
	n = 0
	while z.state != EnemyDllFcBonep.S_WAIT and n < 600:
		_step(z, 1)
		n += 1
	# the lost timer +0x44dc counts only in state 1 and is not reset by the state 2 -> 1 return: 3 s aim + 1.5 s firing (paused) + 2 s aim
	_check("out of range 5 s of state 1: back to state 0 (fires once meanwhile)", z.state == EnemyDllFcBonep.S_WAIT and absf(n * DT - 6.5) < 0.1, "%.3f s" % (n * DT))

	# 6. a hit in state 0 wakes it (state 1, timer frand)
	z._on_hit_alive()
	_step(z, 1)
	_check("hit while waiting: state 1", z.state == EnemyDllFcBonep.S_AIM, str(z.state))

	# 7. Hard: 1.5 s countdown, 3 fireballs per shot (straight, (dir, +-0.4))
	shots.clear()
	var h := _bp(hit, Vector2(3350, 610), 1, p, true)
	h.rng.seed = 7   # the wake timer is frand(0, 1.5): a draw above ~1.42 s fires inside the 6 test steps (random fail); fixed seed
	p.position = Vector2(3420, 640)
	_step(h, 6)
	_check("Hard: wakes", h.state == EnemyDllFcBonep.S_AIM, "state %d timer %.3f" % [h.state, h.timer])
	h.timer = 1.49
	_step(h, 1)
	_check("Hard: countdown 1.5 s", h.state == EnemyDllFcBonep.S_FIRE, str(h.state))
	_step(h, 63)
	_check("Hard: 3 fireballs per shot", shots.size() == 3, str(shots.size()))
	if shots.size() == 3:
		var vy: Array = []
		for s in shots:
			vy.append(snappedf(s.vel.y, 0.1))
		vy.sort()
		var e := 150.0 * 0.4 / sqrt(1.16)
		_check("Hard: spread (1, +-0.4) normalised x 150", absf(vy[0] + e) < 0.2 and vy[1] == 0.0 and absf(vy[2] - e) < 0.2 and shots[0].vel.x > 0.0, str(vy))

	# 8. death: flame (FCcommon anim 3) on part 1, part 0 hidden, gravity off, removed when the flame ends
	var d := _bp(hit, Vector2(3150, 610), 1, p)
	_step(d, 6)
	d._on_death()
	_step(d, 1)
	_check("death: state 3, part 0 hidden, flame shown, gravity off, no boxes", d.state == EnemyDllFcBonep.S_DYING and not d.spr.visible and d.fx != null and not d.terrain.gravity_on and d.boxes().is_empty())
	await create_timer(1.0).timeout
	_step(d, 1)
	_check("death: done and removed after the flame", d.done and d.removed)
	var fx_ref := d.fx
	d.queue_free()
	await process_frame
	_check("effects free themselves with the owner", not is_instance_valid(fx_ref))

	# 9. reset re-runs Load + Init
	p.position = Vector2(9000, 9000)
	z.reset()
	_step(z, 6)
	_check("reset: state 0, visible, gravity on", z.state == EnemyDllFcBonep.S_WAIT and z.spr.visible and z.terrain.gravity_on, "s %d vis %s g %s" % [z.state, z.spr.visible, z.terrain.gravity_on])

	print("RESULT: ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails > 0 else 0)
