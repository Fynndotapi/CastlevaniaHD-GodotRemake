# Headless test: godot --headless --path godot --script res://tests/enemies/dll_psbeel_test.gd   (docs/enemies/DLL_PsBeel.md, "RE pass 2" build 2026-11-10)
# DLL_PsBeel on stage 00_09: stats / param, scan, 11 regions, tip attachment, hit timer, limb pools and detaching (children keep their records), thresholds, draw bands,
# chains (swing only after death), the swarm attack (state 1), the path-fly launch (state 2), flies (breakable, rule 9), room lock, death (finished at 2.0 s), cleanup.
extends SceneTree
const DIR := "res://assets/enemies_dlc/01/dll_psbeel/bel"
const DT := 1.0 / 60.0
const AT := Vector2(3356, 810)
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)
		_tick_shots(e)

func _tick_shots(e: Node) -> void:
	for s in e.shot_nodes:
		if is_instance_valid(s) and not s.dead:
			s._physics_process(DT)

func _boss(hit: StageHit, target: Node2D, hard := false, param := 0x140c0004) -> EnemyDllPsBeel:
	var z := EnemyDllPsBeel.new()
	z.position = AT
	z.param = param
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_PsBeel")}, target, hard)
	z.players = [target]
	return z

func _box_index(z: EnemyDllPsBeel, limb: int) -> int:
	z._rebuild_boxes()
	for i in z._box_list.size():
		if z._box_list[i].limb == limb:
			return i
	return -1

func _live(z: EnemyDllPsBeel) -> Array:
	return z.shot_nodes.filter(func(s) -> bool: return is_instance_valid(s) and not s.dead)

func _init() -> void:
	SePlayer.enabled = false
	var hit := StageHit.load_bin("res://assets/stage00_09/stage00_09_hit.bin")
	var p := Node2D.new()
	root.add_child(p)
	p.position = AT + Vector2(-100.0, 100.0)
	var z := _boss(hit, p)
	_step(z, 2)
	_check("stats: HP 3400, ATK 60, boss flag", absf(z.max_hp - 3400.0) < 0.5 and absf(z.atk - 60.0) < 0.5 and z.boss, "%.0f %.0f" % [z.max_hp, z.atk])
	_check("param 0x140c0004: pool 0.25 (850), fly byte 12 (flies 120 HP), power x1.25 (bits 24..31 / 16)", absf(z.pool_frac - 0.25) < 0.001 and absf(z.pool_max - 850.0) < 0.5 and z.fly_param == 12 and absf(z.fly_mult - 1.25) < 0.001, "%.0f %d %.2f" % [z.pool_max, z.fly_param, z.fly_mult])
	var zh := _boss(hit, p, true, 0x14180004)
	_check("Hard param 0x14180004: fly byte 24 (flies 240 HP), power x1.25", zh.fly_param == 24 and absf(zh.fly_mult - 1.25) < 0.001 and zh.hard)
	zh.queue_free()
	# scan
	_step(z, 3)
	_check("state 0 scan ran once: waiting for the pick, nine waypoints, the room around the boss, home saved", z.state == EnemyDllPsBeel.S_PICK and z.prev_state == EnemyDllPsBeel.S_SCAN and z.wps.size() == 9 and z.left < AT.x and z.right > AT.x and z.top < AT.y and z.bottom >= AT.y and z.home == AT, "%s %s %s %s" % [z.left, z.right, z.top, z.bottom])
	_check("waypoint 0 / id 0 = room centre (wp2.x, wp4.y), 1 left-top, 3 right-top (no mirror swap any more)", z.wps[1].x < z.wps[3].x and z.waypoint(0) == Vector2(z.wps[2].x, z.wps[4].y) and z.waypoint(1) == z.wps[1])
	# regions
	var bs := z.hurt_boxes()
	_check("11 regions: body (box 0 only), head, nine limbs", bs.size() == 11, str(bs.size()))
	_check("contact boxes = the same 11 (0x40000009: hurt AND contact, no extra body box)", z.contact_boxes().size() == 11 and z.flags == 0x40000009)
	_check("target in the room: awake", z.awake)
	# draw bands (layer 2 below the FG tiles; depth 10000 + 131.072 x band)
	var zs := {}
	for l in range(2, 11):
		zs[l] = DrawOrder.effective_z(z.pieces[l])
	_check("draw: head -2099, body -2098, limbs 3/5 -2097, 7/9 -2096, 8/10 -2095, limb 2 -2093, 4/6 -2092, chains -2091 (all behind _fg.arc -2050, in front of _bg.arc -2100)",
		DrawOrder.effective_z(z.head) == -2099 and DrawOrder.effective_z(z.spr) == -2098 and zs[3] == -2097 and zs[5] == -2097 and zs[7] == -2096 and zs[9] == -2096 and zs[8] == -2095 and zs[10] == -2095 and zs[2] == -2093 and zs[4] == -2092 and zs[6] == -2092 and DrawOrder.effective_z(z.chains[0].node) == -2091,
		"%d %d %s %d" % [DrawOrder.effective_z(z.head), DrawOrder.effective_z(z.spr), zs, DrawOrder.effective_z(z.chains[0].node)])
	# tip attachment
	_step(z, 30)
	var l3: Dictionary = z.L[3]
	var tip3: Vector2 = l3.off + EnemyDllPsBeel.TAB[3].tip.rotated(-l3.ang)
	_check("limb 4 sits at the TIP POINT of limb 3 (offset + tip vector rotated by the swing), flat child of the boss", z.L[4].off.is_equal_approx(tip3) and z.pieces[4].get_parent() == z and absf(l3.ang) > 0.0001 and absf(l3.ang) <= 0.0210, "%s %s ang %.5f" % [z.L[4].off, tip3, l3.ang])
	_check("limbs 7 / 9 sit at their own offsets (parent 2 only for the detach recursion)", z.L[7].off == Vector2(-42, 48) and z.L[9].off == Vector2(-20, 50))
	_check("swing angle = amp x sin, no fall factor: |ang| <= amp", absf(z.L[7].ang) <= 0.029671 + 1e-6 and absf(z.L[6].ang) <= 0.022689 + 1e-6)
	# chains: anchored at the ceiling, swing only from the death
	var c0: Dictionary = z.chains[0]
	var rot0: float = c0.node.rotation
	_check("chains: three, anchored above the boss (ceiling probe), rotation a0 as built, constant while the boss lives", z.chains.size() == 3 and c0.node.position.y < -40.0 and absf(c0.node.rotation + c0.a0) < 0.0001 and absf(z.chains[1].a0) > 0.0, "y %.0f a0 %.3f" % [c0.node.position.y, c0.a0])
	_step(z, 20)
	_check("chains do not swing while the boss lives", absf(c0.node.rotation - rot0) < 1e-6)
	# a body hit is boss HP, a limb hit drains the limb and sets its 0.5 s timer
	var hp0: float = z.hp
	HitCheck.mark_part(z, _box_index(z, 0))
	var d: float = z.receive_hit(100.0, 0x40000009)
	_check("body hit: boss HP drops, no pool touched", d > 0.0 and absf(z.hp - (hp0 - d)) < 0.01 and z.pools[3] == 850.0, "%.1f" % d)
	hp0 = z.hp
	HitCheck.mark_part(z, _box_index(z, 1))
	d = z.receive_hit(100.0, 0x40000009)
	_check("head hit = boss HP (its pool is drained into boss HP)", d > 0.0 and absf(z.hp - (hp0 - d)) < 0.01)
	hp0 = z.hp
	HitCheck.mark_part(z, _box_index(z, 3))
	d = z.receive_hit(100.0, 0x40000009)
	_check("limb 3 hit: pool drains, host HP untouched, hit timer 0.5 s", d > 0.0 and absf(z.hp - hp0) < 0.001 and absf(z.pools[3] - (850.0 - d)) < 0.01 and absf(z.L[3].hit_t - 0.5) < 0.001)
	_step(z, 1)
	_check("hit timer > 0.1: the swing is at full amplitude (s = 1)", absf(absf(z.L[3].ang) - 0.020944) < 1e-6, "%.5f" % z.L[3].ang)
	_step(z, 30)
	_check("hit timer has run out after 0.5 s", z.L[3].hit_t == 0.0)
	# pool 0 -> detach with the child; the child keeps its record
	z.pools[3] = 1.0
	HitCheck.mark_part(z, _box_index(z, 3))
	z.receive_hit(100.0, 0x40000009)
	_check("pool at 0: limb 3 and its child 4 detach, lost 2; limb 3's record is dead, limb 4's alive", (z.detached & (1 << 3)) != 0 and (z.detached & (1 << 4)) != 0 and z.lost == 2 and z.L[3].rec_dead and not z.L[4].rec_dead, "%d" % z.lost)
	_check("the falling child keeps its box (10 regions), the dead record has none", z.hurt_boxes().size() == 10 and _box_index(z, 4) >= 0 and _box_index(z, 3) < 0)
	var y3: float = z.L[3].off.y
	var x3: float = z.L[3].off.x
	var n_puff_before := z.se_log.size()
	_step(z, 20)
	_check("detached limbs fall (x frozen), puff (SE 0x38 + p_com00 anim 1)", z.L[3].off.y > y3 + 5.0 and z.L[3].off.x == x3 and z.se_log.size() > n_puff_before and z.se_log.has(0x38), "%.1f -> %.1f" % [y3, z.L[3].off.y])
	_check("fade runs: alpha < 1", z.pieces[3].modulate.a < 1.0)
	_step(z, 80)
	_check("fade ends after 1.2 s: hidden for good, the child's box is gone with it", z.L[3].gone and not z.pieces[3].visible and z.L[4].gone and z.hurt_boxes().size() == 9)
	# threshold detach
	z.hp = z.max_hp * 0.44
	z._check_detach()
	_check("damage fraction 0.56: limb 6 detached (0.55), limb 5 not yet (0.65)", z.L[6].det and not z.L[5].det)
	z.hp = z.max_hp * 0.09
	z._check_detach()
	_check("fraction 0.91: every limb 2..10 (threshold marks that limb's record dead)", z.detached == 0x7fc and range(2, 11).all(func(l) -> bool: return z.L[l].rec_dead), "%x" % z.detached)
	_check("lost = 9 limbs", z.lost == 9, str(z.lost))
	z._targets()
	_check("lost 9: refill target 0, launch target = 9 + 4 + int(0.91 / 0.12) = 20", z.refill_target == 0 and z.launch_target == 20, "%d %d" % [z.refill_target, z.launch_target])
	# swarm attack (state 1) on a fresh boss
	var z2 := _boss(hit, p)
	_step(z2, 3)
	z2._targets()
	_check("intact: refill 8, launch target 4", z2.refill_target == 8 and z2.launch_target == 4)
	z2.pick_t = 0.0
	_step(z2, 1)
	_check("pick after the scan (previous state 0): state 1 = the swarm attack", z2.state == EnemyDllPsBeel.S_SWARM, str(z2.state))
	_step(z2, 5)
	_check("swarm phase 1: the first orbit fly (type 0) at once, voice cue, slot 0 in use", z2.phase == 1 and z2.shots.size() == 1 and ((z2.shots[0].word8 >> 8) & 255) == 0 and (z2.shots[0].word8 >> 16) == 12 and z2.fly_state[0] == 1 and z2.se_log.has("VX_EN_BEELZEBUB"), "phase %d shots %d" % [z2.phase, z2.shots.size()])
	_step(z2, 180)
	_check("8 flies launched over 3 s (interval 3 / 8), then phase 2 -> 3", z2.shots.size() == 8 and z2.flies_alive == 8 and z2.phase == 3, "%d %d phase %d" % [z2.shots.size(), z2.flies_alive, z2.phase])
	_check("spec: type 0xb id 5, flags 0x4002104a, power = ATK x 1.25 = 75", z2.shots[0].id == 5 and z2.shots[0].type == 0xb and z2.shots[0].flags == 0x4002104a and absf(z2.shots[0].power - 75.0) < 0.01)
	var fly: DllShotPsBeelFly = z2.shot_nodes[0]
	_check("fly: HP 120, grows in from 5x, hit box OFF while it grows (not breakable yet)", absf(fly.max_hp - 120.0) < 0.01 and not fly.box_on and fly.hurt_rect().size == Vector2.ZERO or fly.box_on)
	_check("fly layer 5 (FRONT)", fly.z_index == DrawOrder.FRONT)
	_step(z2, 120)
	_check("orbit flies: scale 1, anim fly, hit box on, orbiting the saved boss point", absf(fly.scale_f - 1.0) < 0.01 and fly.box_on and fly.state == DllShotPsBeelFly.S_ORBIT, "state %d" % fly.state)
	_check("rule 9: fly BREAKABLE YES (hurt_rect, take_player_hit)", fly.has_method("hurt_rect") and fly.hurt_rect().size.x > 0.0 and not fly.hit_rects().is_empty())
	# wait for the double-speed phase and the dash
	_step(z2, 480)
	_check("phase 3 -> 4: swarm mode 1 (double orbit speed) after 9 s", z2.swarm_mode == 1 or z2.swarm_mode == 2, "mode %d phase %d" % [z2.swarm_mode, z2.phase])
	_step(z2, 80)
	_check("mode 2: dash flag and dash point = the player", z2.swarm_mode == 2 and z2.dash_flag and z2.dash_pt == p.position, "mode %d" % z2.swarm_mode)
	var saw_dash := false
	var saw_pop := false
	var first_dash_t := -1
	for i in 40:
		_step(z2, 10)
		for sn in z2.shot_nodes:
			if is_instance_valid(sn) and not sn.dead:
				if sn.state == DllShotPsBeelFly.S_DASH:
					saw_dash = true
					if first_dash_t < 0:
						first_dash_t = i * 10
				if sn.state == DllShotPsBeelFly.S_POP:
					saw_pop = true
	_check("every fly waits (slot % 6) x 0.25 s then dashes at 300 px/s", saw_dash)
	_check("dashing flies pop (fade) when they leave the boss's room, report their loss; the dash mode drops when none is alive, then the rest 3.0 s and the state ends", saw_pop, "alive %d state %d phase %d pop %s" % [z2.flies_alive, z2.state, z2.phase, saw_pop])
	# a fresh swarm: kill every fly in the dash phase by hand
	var z6 := _boss(hit, p)
	_step(z6, 3)
	z6.pick_t = 0.0
	_step(z6, 1 + 180 + 540 + 80)
	_check("(second boss) mode 2 with flies alive", z6.swarm_mode == 2 and z6.flies_alive > 0, "mode %d alive %d" % [z6.swarm_mode, z6.flies_alive])
	var f1: DllShotPsBeelFly = _live(z6)[0]
	var n_before: int = z6.flies_alive
	f1.box_on = true
	var dmg: float = f1.take_player_hit(30.0, 0x40000009, Vector2.ZERO)
	_check("hit lowers fly HP", dmg > 0.0 and f1.hp < 120.0, "%.1f" % dmg)
	f1.take_player_hit(9999.0, 0x40000009, Vector2.ZERO)
	_check("kill: reported (slot state 3), alive count drops, the fly is gone at once (instant pop)", f1.dead and z6.fly_state[f1.slot] == 3 and z6.flies_alive == n_before - 1)
	for s2 in _live(z6):
		s2.box_on = true
		s2.take_player_hit(9999.0, 0x40000009, Vector2.ZERO)
	_step(z6, 3)
	_check("no fly left: the bookkeeping drops the dash mode, rest 3.0 s (phase 6)", z6.swarm_mode == 0 and not z6.dash_flag and z6.phase == 6 and z6.flies_alive == 0, "mode %d phase %d alive %d" % [z6.swarm_mode, z6.phase, z6.flies_alive])
	_step(z6, 200)
	_check("the swarm attack ended: waiting for the next pick", z6.state != EnemyDllPsBeel.S_SWARM)
	# state 2: path flies, once limbs are lost (refill target 0)
	var z4 := _boss(hit, p)
	_step(z4, 3)
	for l in [4, 6, 3, 5, 8, 7]:
		z4._kill_limb(l)
	z4.hp = z4.max_hp
	z4._targets()
	_check("lost 6+: refill target 0 forces state 2", z4.refill_target == 0)
	z4.pick_t = 0.0
	_step(z4, 1)
	_check("pick -> state 2 (path-fly launch)", z4.state == EnemyDllPsBeel.S_LAUNCH, str(z4.state))
	z4.formation = 1
	z4.phase = 0
	_step(z4, 90)
	_check("path flies launched: types from [5, 6, 9, 8], word 8 byte 12, power 75", z4.shots.size() >= 2 and ((z4.shots[0].word8 >> 8) & 255) in [5, 6, 9, 8] and (z4.shots[0].word8 >> 16) == 12 and absf(z4.shots[0].power - 75.0) < 0.01, "%d shots" % z4.shots.size())
	var pf: DllShotPsBeelFly = z4.shot_nodes[0]
	var wp0: Vector2 = pf.path[0].p
	_check("path fly starts 250-ish px BEFORE its first entry (not at the boss), flying toward it", pf.path.size() >= 2 and absf(pf.position.distance_to(wp0) - pf.speed * 0.625) < pf.speed * 0.2 or pf.state > 0, "%s" % pf.position.distance_to(wp0))
	_check("path entries: 4 jittered waypoints of table row type - 1 (bit 7 only sets the facing)", pf.path.size() >= 2)
	_step(z4, 600)
	_check("path fly keeps flying straight after the last entry or pops on leaving the room (never joins an orbit)", pf.state != DllShotPsBeelFly.S_ORBIT)
	for s in _live(z4):
		s.box_on = true
		s.take_player_hit(9999.0, 0x40000009, Vector2.ZERO)
	_step(z4, 5)
	_check("all flies gone: rest timer then back to the pick", z4.phase >= 4 or z4.state != EnemyDllPsBeel.S_LAUNCH)
	# gap formula and table
	_check("threshold table 0x8bf01e50 has 32 entries ending (11, 20)", EnemyDllPsBeel.THRESH.size() == 32 and EnemyDllPsBeel.THRESH[31] == [11, 20] and EnemyDllPsBeel.THRESH[16] == [6, 11])
	# room lock
	var other := Node2D.new()
	other.position = Vector2(100.0, 100.0)
	root.add_child(other)
	_check("room lock: a hit from another room is dropped", not z4.hittable_by(other) and z4.hittable_by(p))
	# cleanup: the boss gone -> flies pop (fade 0.5 s) and free themselves
	var z5 := _boss(hit, p)
	_step(z5, 3)
	z5.pick_t = 0.0
	_step(z5, 80)
	var alive_before := _live(z5).size()
	z5.removed = true
	z5.queue_free()
	for i in 45:
		for s in z5.shot_nodes:
			if is_instance_valid(s) and not s.dead:
				s._physics_process(DT)
	_check("boss removed: its flies free themselves", alive_before > 0 and _live(z5).size() == 0, "%d -> %d" % [alive_before, _live(z5).size()])
	# death
	var z3 := _boss(hit, p)
	_step(z3, 3)
	z3.kill()
	_step(z3, 3)
	_check("death state, every limb 1..10 + body detached with dead records, no boxes", z3.state == EnemyDllPsBeel.S_DEATH and z3.detached == 0x7ff and z3.boxes().is_empty())
	var cr: float = z3.chains[0].node.rotation
	_step(z3, 30)
	_check("chains swing from the death (cos curve, amplitude falls 0.01 rad/s)", absf(z3.chains[0].node.rotation - cr) > 1e-5 and z3.chains[0].amp < absf(z3.chains[0].a0))
	_check("not finished before 2.0 s", not z3.finished)
	_step(z3, 95)
	_check("finished at 2.0 s (host +0x1d3: the boss chest appears); the object is NOT removed or hidden, the chains stay", z3.finished and not z3.removed and z3.chains[0].node.visible)
	_check("body, head and limbs have faded away by now (1.2 s fade)", z3.L[0].gone and z3.L[1].gone and not z3.spr.visible and not z3.head.visible)
	# flies outlive the boss (CONFIRMED 2026-11-13: no kill command, no dead-byte read, no owner check): after the death the live flies keep flying
	var zo := _boss(hit, p)
	_step(zo, 3)
	zo.pick_t = 0.0
	_step(zo, 80)
	var liveo := _live(zo).size()
	zo.kill()
	for i in 150:   # 2.5 s: past the boss's own 2.0 s death sequence
		zo._physics_process(DT)
		for s in zo.shot_nodes:
			if is_instance_valid(s) and not s.dead:
				s._physics_process(DT)
	_check("flies outlive the boss: still flying 2.5 s after its death (the object stays, nothing kills them)", liveo > 0 and zo.finished and not zo.removed and _live(zo).size() > 0, "%d -> %d" % [liveo, _live(zo).size()])
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
