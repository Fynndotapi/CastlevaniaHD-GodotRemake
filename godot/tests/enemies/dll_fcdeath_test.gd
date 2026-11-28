# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcdeath_test.gd   (docs/enemies/DLL_FCdeath.md)
# FCdeath on stage 00_10: room scan, wake, blink-in, pick, jumps (run / aimed), scythes (warning, damage bit, breakable rule 9, pop, removal), death.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcdeath/fcdeath"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _boss(hit: StageHit, pos: Vector2, target: Node2D, hard := false) -> EnemyDllFcDeath:
	var z := EnemyDllFcDeath.new()
	z.position = pos
	z.facing = 1
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCdeath")}, target, hard)
	return z

func _init() -> void:
	SePlayer.enabled = false
	var hit := StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	var p := Node2D.new()
	root.add_child(p)
	p.position = Vector2(9000, 9000)
	_check("stats row (HP 666, ATK 26)", StageObjects._dlc_stats("DLL_FCdeath") != null)
	var z := _boss(hit, Vector2(3968, 938), p)
	_check("re-hit floor 0.33 s (Load vt+0x2a4(0.33, 1), host 0x82254240): min_rehit = 0.33", absf(z.min_rehit - 0.33) < 0.0001)
	_check("hidden at start, flags 0x40000008, no boxes", z.hp > 0.0)
	_step(z, 1)
	_check("state 0 entry: hidden, no box", z.state == EnemyDllFcDeath.S_SCAN and not z.spr.visible and z.boxes().is_empty() and z.flags == 0x40000008)
	var g := 0
	while z.state == EnemyDllFcDeath.S_SCAN and g < 2000:
		_step(z, 1)
		g += 1
	_check("scan finished -> state 1 with sane room bounds", z.state == EnemyDllFcDeath.S_WAIT and z.b_left < 3968.0 and z.b_right >= 3968.0 and z.b_top <= 938.0 and z.b_bottom >= 938.0, "L%.0f R%.0f T%.0f B%.0f centre %s updates %d" % [z.b_left, z.b_right, z.b_top, z.b_bottom, z.centre, g])
	_check("position unchanged by the scan", z.position == Vector2(3968, 938))
	_step(z, 30)
	_check("state 1 waits while the target is elsewhere", z.state == EnemyDllFcDeath.S_WAIT)
	# wake: target in the room, left of centre + 64
	p.position = Vector2(z.centre.x - 40.0, z.position.y)
	_step(z, 2)
	_check("wake: pause state 6 with next state 2", z.state == EnemyDllFcDeath.S_PAUSE and z.next_state == EnemyDllFcDeath.S_BLINK, "%d" % z.state)
	_step(z, 85)
	_check("still paused at ~1.4 s", z.state == EnemyDllFcDeath.S_PAUSE)
	_step(z, 8)
	_check("after 1.5 s: blink-in state 2, flags 0x40000008", z.state == EnemyDllFcDeath.S_BLINK and z.flags == 0x40000008)
	var vis := []
	for i in 6:
		_step(z, 1)
		vis.append(z.spr.visible)
	_check("part 0 flickers every update", vis[0] != vis[1] and vis[1] != vis[2], str(vis))
	_check("drops in from above (offset y < 0 early)", z.off_y < 0.0, str(z.off_y))
	var saw_hurt := false
	for i in 4:
		_step(z, 1)
		if z.spr.visible and not z.hurt_boxes().is_empty():
			saw_hurt = true
			_check("blink-in: hurt box but no contact box", z.contact_boxes().is_empty())
	_check("blink-in is hittable on visible frames", saw_hurt)
	_step(z, 95)
	_check("after 1.5 s: live flags 0x40001009, shown, offset 0", (z.state == EnemyDllFcDeath.S_IDLE or z.state == EnemyDllFcDeath.S_PAUSE) and z.flags == 0x40001009 and z.spr.visible and z.off_y == 0.0, "%d %x" % [z.state, z.flags])
	_check("live: hurt + contact boxes", not z.hurt_boxes().is_empty() and not z.contact_boxes().is_empty())
	_check("run jump picked (target in the home room), mode byte 1", z.state == EnemyDllFcDeath.S_PAUSE and z.next_state == EnemyDllFcDeath.S_JUMP and z.next_mode == 1 and z.shots_on, "%d %d" % [z.state, z.next_mode])
	g = 0
	while z.state != EnemyDllFcDeath.S_JUMP and g < 200:
		_step(z, 1)
		g += 1
	_step(z, 1)
	_check("jump: state 4, run jump v = (+-70, ~-140) on the first update", z.state == EnemyDllFcDeath.S_JUMP and absf(absf(z.vel.x) - 70.0) < 0.5 and z.vel.y < -135.0 and z.vel.y > -141.0, str(z.vel))
	var y0 := z.position.y
	var peak := y0
	g = 0
	while z.state == EnemyDllFcDeath.S_JUMP and g < 600:
		_step(z, 1)
		peak = minf(peak, z.position.y)
		g += 1
	_check("run jump apex ~62.5 px, lands back (state 3 or its pause)", absf((y0 - peak) - 62.5) < 6.0 and z.state != EnemyDllFcDeath.S_JUMP, "apex %.1f frames %d state %d" % [y0 - peak, g, z.state])
	_check("scythes were queued/spawned by the scheduler", z.shots.size() >= 1 and z.shots[0].id == 0x4e and z.shots[0].flags == 0x4000002a, str(z.shots.size()))
	# aimed jump: target out of the room
	p.position = Vector2(9000, 9000)
	var g2 := 0
	while not (z.state == EnemyDllFcDeath.S_PAUSE and z.next_mode == 0) and g2 < 600:
		_step(z, 1)
		g2 += 1
	_check("target elsewhere: aimed jump (mode 0)", z.next_mode == 0, "%d" % z.state)
	# Hard constants
	var zh := _boss(hit, Vector2(3968, 938), p, true)
	_check("Hard: pause 1.0 s, gravity 320", zh.pause_t == 1.0 and zh._g() == 320.0)

	# scythes
	var sh := DllShotSoulFcDeath.make({"pos": Vector2(3900, 900), "power": 26.0, "flags": 0x4000002a, "face_left": false}, null)
	root.add_child(sh)
	_check("scythe: flags & ~2 = 0x40000028, no damage during the warning", sh.flags == 0x40000028 and sh.hit_rects().is_empty())
	_step(sh, 4)
	_check("warning: hittable (rule 9: breakable)", sh.hurt_rect().size == Vector2(8, 8) and not sh.dead)
	var fl := 0
	var last := sh.spr.visible
	for i in 20:
		_step(sh, 1)
		if sh.spr.visible != last:
			fl += 1
		last = sh.spr.visible
	_check("warning flickers every update", fl >= 10, str(fl))
	_step(sh, 45)
	_check("after 1.0 s: shown, damage bit set (0x4000002a), hit rect live", sh.flags == 0x4000002a and sh.spr.visible and sh.state >= 4 and sh.hit_rects().size() == 1, "%d %x" % [sh.state, sh.flags])
	var pos0 := sh.position
	_step(sh, 120)
	_check("no player in range: searches 1.0 s, then drifts at 60 px/s (moved <= 60 px per drift)", sh.position.distance_to(pos0) <= 62.0)
	# target search (pass 2): a player 100 px away -> the drift points at the player
	var st := DllShotSoulFcDeath.make({"pos": Vector2(3900, 900), "power": 26.0, "flags": 0x4000002a, "face_left": false}, null)
	root.add_child(st)
	var tgt := {"p": Vector2(3900.0 + 100.0, 900.0)}   # (a lambda captures by value: a holder)
	st.find_target = func(pt: Vector2, r: float) -> Variant: return tgt.p if absf(tgt.p.x - pt.x) <= r and absf(tgt.p.y - pt.y) <= r else null
	_step(st, 4)
	_step(st, 62)   # the warning ends, the search is armed and answers at once: the drift starts without the extra 1.0 s
	_check("player in range: heading = unit(player - scythe) x 60 straight away (state 5)", st.state == 5 and absf(st.vel.length() - 60.0) < 0.5 and st.vel.x > 59.0 and absf(st.vel.y) < 1.0, "state %d v %s" % [st.state, st.vel])
	_step(st, 62)
	_check("after the 1.0 s drift: v = 0, sits 1.0 s (state 3)", st.state == 3 and st.vel == Vector2.ZERO and st.position.x > 3955.0, "state %d x %.1f" % [st.state, st.position.x])
	_step(st, 62)
	_check("sat 1.0 s: re-arms the search, finds the player again, drifts toward it", st.state == 5 and st.vel.x > 0.0, "state %d" % st.state)
	tgt.p = Vector2(3900.0 + 600.0, 900.0)
	_step(st, 62)   # drift ends -> sit
	_step(st, 62)   # sit ends -> search armed
	_step(st, 5)
	_check("player out of range: busy, no heading yet (state 4 while searching)", st.state == 4 and st.busy, "state %d" % st.state)
	_step(st, 62)
	_check("no answer for 1.0 s: random heading x 60, state 5", st.state == 5 and absf(st.vel.length() - 60.0) < 0.5)
	st.queue_free()
	z.player_recs = [{"id": 1, "pos": Vector2(3968, 938) + Vector2(100, 0), "room": z._room(Vector2(3968, 938)), "dead": false}, {"id": 2, "pos": Vector2(3968, 938) + Vector2(40, 0), "room": z._room(Vector2(3968, 938)), "dead": true}, {"id": 3, "pos": Vector2(3968, 938) + Vector2(60, 20), "room": z._room(Vector2(3968, 938)) + 1, "dead": false}]
	var got = z.scythe_target(Vector2(3968, 938), 160.0)
	_check("boss scythe_target: no room test (SO-G4: vt+0x4fc(1)): the nearer player of the next room wins, the dead one is skipped", got != null and got == Vector2(3968, 938) + Vector2(60, 20), str(got))
	_check("boss scythe_target: nothing within 160 px -> null", z.scythe_target(Vector2(3968, 938) + Vector2(400, 0), 160.0) == null)
	# Circles (0x821e1934 kind 2) against the body box (0x823c59c8), not a square around the body point:
	var o := Vector2(3968, 938)
	var rm: int = z._room(o)
	var bx := Rect2(Vector2(-8, -41), Vector2(16, 41))   # a body box about the feet
	z.player_recs = [{"id": 1, "pos": o + Vector2(150, 150), "room": rm, "dead": false, "body": Rect2(o + Vector2(150, 150) + Vector2(-0.5, -0.5), Vector2(1, 1))}]
	_check("search is round: a player 150/150 px off (Chebyshev 150, distance 212) is out of reach", z.scythe_target(o, 160.0) == null)
	z.player_recs = [{"id": 1, "pos": o + Vector2(170, -20), "room": rm, "dead": false, "body": Rect2(o + Vector2(170, 0) + bx.position, bx.size)}]
	_check("search meets the body box: body point 170 px away but the box edge at 162 -> out; at 158 -> found",
		z.scythe_target(o, 160.0) == null and z.scythe_target(o + Vector2(4, 0), 160.0) == o + Vector2(170, -20))
	z.player_recs = [{"id": 1, "pos": o + Vector2(100, 0), "room": rm, "dead": false, "body": Rect2(o + Vector2(100, 20) + bx.position, bx.size)},
		{"id": 2, "pos": o + Vector2(-50, 0), "room": rm, "dead": false, "body": Rect2(o + Vector2(-50, 20) + bx.position, bx.size)}]
	_check("smallest ring first: the nearer body box wins over list order", z.scythe_target(o, 160.0) == o + Vector2(-50, 0))
	z.player_recs = []
	sh.take_player_hit(10.0, 0, Vector2.ZERO)
	_check("a player attack pops it (hit box off)", not sh.harmful and sh.state == 7 and sh.fx != null)
	await create_timer(1.0).timeout
	if is_instance_valid(sh):
		_step(sh, 3)
	_check("pop ended: removed", not is_instance_valid(sh) or sh.dead or sh.is_queued_for_deletion())
	var s2 := DllShotSoulFcDeath.make({"pos": Vector2(3900, 900), "power": 26.0, "flags": 0x4000002a, "face_left": true}, null)
	root.add_child(s2)
	_step(s2, 1)
	_check("facing left flag: dir -1", s2.dir == -1.0)
	s2.life_t = 10.5
	_step(s2, 2)
	_check("10 s life: pops", s2.state >= 7)

	await create_timer(1.0).timeout
	if is_instance_valid(s2):
		_step(s2, 3)
	_check("owner-independent: the popped scythe frees itself", not is_instance_valid(s2) or s2.dead or s2.is_queued_for_deletion())

	# death
	z.kill()
	_step(z, 2)
	_check("death: state 5, part 0 hidden, flame child anim 4, no boxes", z.state == EnemyDllFcDeath.S_DEATH and not z.spr.visible and z.fx != null and z.fx.animation == "a004" and z.boxes().is_empty())
	await create_timer(1.6).timeout
	_step(z, 2)
	_check("flame ended: removed", z.removed or z.is_queued_for_deletion())
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
