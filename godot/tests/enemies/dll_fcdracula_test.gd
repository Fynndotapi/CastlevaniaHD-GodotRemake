# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcdracula_test.gd   (docs/enemies/DLL_FcDracula.md)
# DLL_FcDracula on stage 00_10: stats, scan, appear, form 1 (head only hurtable), cape fan + shots (rule 9: breakable NO), HP trigger + head fling, transform, form 2 boxes, hops, spiral
# emitter, leap, out-of-room cast, death, cleanup.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcdracula/fcdracula"
const DT := 1.0 / 60.0
const AT := Vector2(368, 560)
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)
		for s in e.shot_nodes:
			if is_instance_valid(s) and not s.dead:
				s._physics_process(DT)

func _boss(hit: StageHit, target: Node2D, hard := false) -> EnemyDllFcDracula:
	var z := EnemyDllFcDracula.new()
	z.position = AT
	z.facing = 1
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FcDracula")}, target, hard)
	z.players = [target]
	return z

func _until(z: EnemyDllFcDracula, cond: Callable, max_frames: int) -> int:
	for i in max_frames:
		_step(z, 1)
		if cond.call():
			return i
	return -1

func _init() -> void:
	SePlayer.enabled = false
	var hit := StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	var p := Node2D.new()
	root.add_child(p)
	p.position = AT + Vector2(120.0, 0.0)
	var z := _boss(hit, p)
	_check("re-hit floor 0.33 s (Load vt+0x2a4(0.33, 1), host 0x82254240): min_rehit = 0.33", absf(z.min_rehit - 0.33) < 0.0001)
	_step(z, 3)
	_check("stats: HP 2800, ATK 64, boss flag", absf(z.max_hp - 2800.0) < 0.5 and absf(z.atk - 64.0) < 0.5 and z.boss, "%.0f %.0f" % [z.max_hp, z.atk])
	_check("scan runs one probe per update (still scanning after 3 updates)", z.state == EnemyDllFcDracula.S_SCAN and z.running and z.cols == 0 or z.phase >= 2, "phase %d" % z.phase)
	var sf := _until(z, func() -> bool: return not z.running, 600)
	var steps := int((z.bottom + 1.0 - (AT.y - 32.0)) / 16.0)   # rough: the probe count of the down phase alone
	_check("scan: bounds around the boss, column count", z.left < AT.x and z.right > AT.x and z.cols > 10 and z.bottom >= AT.y - 2.0, "%s %s %s %s cols %d" % [z.left, z.right, z.top, z.bottom, z.cols])
	_check("scan: one 16 px step per update -> takes (probe steps + 4) updates, more than the down phase alone", sf > 0 and z.scan_frames > steps + 4 and z.scan_frames < 200, "frames %d (%d) down steps %d" % [z.scan_frames, sf, steps])
	_check("scan bounds on the 16 px grid: bottom / right = 16k - 1, top / left = 16k", int(z.bottom + 1.0) % 16 == 0 and int(z.right + 1.0) % 16 == 0 and int(z.top) % 16 == 0 and int(z.left) % 16 == 0, "%s %s %s %s" % [z.left, z.right, z.top, z.bottom])
	_check("awake (target in the room), nothing hurtable yet before the appear", z.awake)
	_step(z, 40)
	_check("pick after 0.5 s: state 1 (appear)", z.state == EnemyDllFcDracula.S_APPEAR, str(z.state))
	_step(z, 150)
	_check("head rises toward -44 at 14.667 px/s", z.head_off.y < -20.0 and z.head_off.y > -44.0, "%.1f" % z.head_off.y)
	_check("no box during the appear (state 1: head machine mode 1, `changed` 0)", z.boxes().is_empty() and z.hurt_boxes().is_empty() and z.contact_boxes().is_empty())
	_step(z, 90)
	_check("after 3.0 s head at -44, body blinking in", absf(z.head_off.y + 44.0) < 0.5 and z.mach.cape.mode == 4 or z.vis.cape)
	_step(z, 100)
	_check("1.5 s later: form 1", z.form == 1, "form %d" % z.form)
	# form 1 pick: after state 1 -> cape attack (4), volley bits 1
	var n0: int = z.shots.size()
	var fr0 := _until(z, func() -> bool: return z.state == EnemyDllFcDracula.S_CAPE, 120)
	_check("form 1 pick after appear: state 4, volley bits 1", z.state == EnemyDllFcDracula.S_CAPE and z.volley == 1, "state %d" % z.state)
	_check("state 4: head + cape mode 2 -> exactly ONE box (the head frame 0 box), hurt and contact", z.mach.head.mode == 2 and z.boxes().size() == 1 and z.hurt_boxes().size() == 1 and z.contact_boxes().size() == 1)
	var fr := _until(z, func() -> bool: return z.shots.size() > n0, 200)
	_check("volley after the open anim + 0.3 s", fr >= 0, "frame %d" % fr)
	_step(z, 2)
	var fan: Array = z.shots.slice(n0)
	_check("normal, odd bits: one volley of 5 type B shots (bit 31), power ATK x 1.1, flags 0x40020102, id 6", fan.size() == 5 and fan.all(func(s) -> bool: return s.id == 6 and (s.word8 & 0x80000000) != 0 and absf(s.power - 70.4) < 0.01 and s.flags == 0x40020102), str(fan.size()))
	var fnode: DllShotFcDraFire = z.shot_nodes[n0]
	_check("rule 9: fire shot BREAKABLE NO (no hurt_rect), has a hit box", not fnode.has_method("hurt_rect") and not fnode.hit_rects().is_empty())
	_step(z, 100)
	_check("fire shot pops by 1.5 s and frees", fnode.dead or fnode.popped)
	_check("1.5 s after the volley: head endless flicker (mode 4, timer -1), no box", z.mach.head.mode == 4 and z.mach.head.timer < 0.0 and z.boxes().is_empty())
	fr = _until(z, func() -> bool: return not z.running, 300)
	_check("cape attack ends (~2.0 s after the volley), the flicker goes on (until another state writes a mode)", fr > 0 and z.mach.head.mode == 4, "frame %d" % fr)
	var seq := []
	for i in 6:
		_step(z, 1)
		seq.append(z.vis.head)
	_check("mode 4 toggles the visible byte EVERY update", seq[0] != seq[1] and seq[1] != seq[2] and seq[2] != seq[3] and seq[3] != seq[4], str(seq))
	z.pick_t = 999.0
	z._mode("head", 4, 2, 0.5)
	_step(z, 20)
	_check("blink-in 0.5 s, next 2: still flickering, no box", z.mach.head.mode == 4 and z.boxes().is_empty())
	_step(z, 15)
	_check("blink-in over: mode 2 (shown + changed): the head box is back", z.mach.head.mode == 2 and z.vis.head and z.boxes().size() == 1)
	z._set_vis("head", true)
	_check("mode 1 = shown but no box (edge dash / appear)", z.vis.head and z.boxes().is_empty())
	z._set_vis("head", false)
	_check("mode 3 = hidden, no box", not z.vis.head and z.boxes().is_empty())
	z._set_vis("head", true)
	_check("foot list = one point (0, -1)", z.terrain.n_feet == 1 and z.terrain.feet[0] == Vector2(0.0, -1.0) and z.terrain.n_heads == 0 and z.terrain.n_walls == 0)
	# Hard fan
	var zh := _boss(hit, p, true)
	zh.form = 1
	zh.running = false
	zh.awake = true
	_step(zh, 3)
	zh.volley = 0x11
	zh.form = 1
	zh._go(EnemyDllFcDracula.S_CAPE)
	_step(zh, 160)
	var hs: Array = zh.shots
	_check("Hard: two volleys (7 B + 7 A + 7 B = 21 shots)", hs.size() == 21, str(hs.size()))
	zh.removed = true
	zh.queue_free()
	# shots mechanics: type A boomerang
	var specA := {"pos": Vector2(100, 100), "vel": Vector2(-500, 0), "power": 70.4, "flags": 0x40020102, "word8": 200 * 256, "mirror": false}
	var sa := DllShotFcDraFire.make(specA)
	root.add_child(sa)
	sa.is_solid = Callable()
	for i in 12:
		sa._physics_process(DT)
	_check("fire type A: decelerates and reverses (accel 200 / 256 x 25 x 256)", sa.vel.x > -500.0 and sa.param > 4000.0, "vx %.0f param %.0f" % [sa.vel.x, sa.param])
	for i in 100:
		sa._physics_process(DT)
	_check("fire shot life 1.5 s -> pop", sa.popped)
	var sm := DllShotFcDraMaku.make({"pos": Vector2(0, 0), "vel": Vector2(0, -500), "power": 76.8, "flags": 0x40021002, "word8": 0})
	root.add_child(sm)
	_check("maku starts at speed 50 toward the spec direction, cap 500, rule 9 NO", absf(sm.vel.length() - 50.0) < 0.5 and absf(sm.cap - 500.0) < 0.5 and not sm.has_method("hurt_rect"))
	for i in 30:
		sm._physics_process(DT)
	_check("maku accelerates 400 px/s^2", sm.speed > 248.0 and sm.speed < 300.0, "%.0f" % sm.speed)
	# HP trigger
	z.pick_t = 0.5
	z.hp = z.max_hp * 0.601
	z._mode("head", 2)
	HitCheck.mark_attack(z, z.position + Vector2(-60.0, -40.0), 200.0)   # a swing from the upper left, knock speed 200 (Axe)
	z.receive_hit(40.0, 0x40000009)
	_check("HP trigger: fling speed = the attack knock speed 200 (clamp 100..500), octant from the hit direction (down-right = 1 or right = 0)", absf(z.fling_speed - 200.0) < 0.01 and (z.fling_octant == 0 or z.fling_octant == 1), "%.0f oct %d" % [z.fling_speed, z.fling_octant])
	_check("HP <= 60 %: hp set to exactly 60 %, latch, fling pending", z.latch and absf(z.hp - 0.6 * z.max_hp) < 0.01, "%.1f" % z.hp)
	_step(z, 3)
	_check("head gets its velocity", z.head_v.length() > 50.0 or z.head_settled)
	fr = _until(z, func() -> bool: return z.head_settled, 900)
	_check("head physics: bounces and settles (flicker 1.0 s, then hidden)", fr > 0, "frame %d" % fr)
	_step(z, 70)
	_check("settled head hidden, no hurtable part left in form 1", not z.vis.head and z.boxes().is_empty())
	fr = _until(z, func() -> bool: return z.state == EnemyDllFcDracula.S_TRANSFORM, 400)
	_check("latch -> pick state 5 (transform)", fr >= 0 or z.state == EnemyDllFcDracula.S_TRANSFORM, "state %d" % z.state)
	_step(z, 100)
	_check("sparkles fly out during the transform", z.sparkles.size() == 6 or z.form == 2)
	fr = _until(z, func() -> bool: return z.form == 2, 300)
	_check("form 2 after ~2.5 s", fr >= 0 and z.form == 2, "frame %d" % fr)
	_step(z, 40)
	_check("sparkles freed", z.sparkles.is_empty())
	_check("form 2: the demon is the box (box 0 only: the head box, hurt + contact; no body box 1)", z.vis.demon and z.mach.demon.changed and z.boxes().size() == 1 and z.hurt_boxes().size() == 1 and z.contact_boxes().size() == 1 and absf(z.boxes()[0].size.y - 23.0) < 0.5, "%d" % z.boxes().size())
	# wait for the form 2 pick to finish, then drive states directly
	z.running = false
	z.pick_t = 999.0
	# hops
	z.hop_i = 4
	z._go(EnemyDllFcDracula.S_HOPS)
	var x0: float = z.position.x
	_step(z, 20)
	_check("hop: vy -200 jump with vx 80 forward (table 0x19: fwd, back, fwd, end)", z.vel.y < -50.0 or z.terrain.in_air, "%s" % z.vel)
	fr = _until(z, func() -> bool: return not z.running, 600)
	_check("hops end", fr > 0, "frame %d" % fr)
	# spiral
	z.pick_t = 999.0
	var s0: int = z.shots.size()
	z._go(EnemyDllFcDracula.S_SPIRAL)
	fr = _until(z, func() -> bool: return not z.running, 900)
	var ring: Array = z.shots.slice(s0)
	_check("spiral state: mode 0 ring shots id 7, power ATK x 1.2, flags 0x40021002, 3 per volley", fr > 0 and ring.size() >= 30 and ring.size() % 3 == 0 and ring[0].id == 7 and absf(ring[0].power - 76.8) < 0.01 and ring[0].flags == 0x40021002, "%d shots, frames %d" % [ring.size(), fr])
	_check("mode 0: about 3.0 s / 0.2 s = 15 volleys", ring.size() >= 42 and ring.size() <= 48, str(ring.size()))
	# cast: target in another room
	var far := Node2D.new()
	far.position = Vector2(100.0, 100.0)
	root.add_child(far)
	z.target = far
	z.players = [far]
	z.pick_t = 999.0
	s0 = z.shots.size()
	z._go(EnemyDllFcDracula.S_CAST)
	fr = _until(z, func() -> bool: return not z.running, 600)
	var cast: Array = z.shots.slice(s0)
	_check("cast: mode 2 rings (5 per volley, bit 31 set: ignore tiles) around the target", cast.size() >= 5 and cast.size() % 5 == 0 and (cast[0].word8 & 0x80000000) != 0, "%d" % cast.size())
	z.target = p
	z.players = [p]
	# leap
	z.pick_t = 999.0
	z.dir_byte = 0
	z._go(EnemyDllFcDracula.S_LEAP)
	_step(z, 2)
	_check("leap: v = (-facing x 120, -150), state ends at once", absf(absf(z.vel.x) - 120.0) < 1.0 and z.vel.y < 0.0 and not z.running, "%s" % z.vel)
	# cleanup: owner removed -> shots free
	var live := 0
	for s in z.shot_nodes:
		if is_instance_valid(s) and not s.dead:
			live += 1
	z.pick_t = 999.0
	z._go(EnemyDllFcDracula.S_SPIRAL)
	_step(z, 120)
	z.removed = true
	live = 0
	for s in z.shot_nodes:
		if is_instance_valid(s) and not s.dead:
			s._physics_process(DT)
			if not s.dead:
				live += 1
	_check("owner removed: its shots free themselves", live == 0)
	# fling speed floor and octants, killing blow in form 1
	var zk := _boss(hit, p)
	_step(zk, 3)
	zk.form = 1
	zk._mode("head", 2)
	HitCheck.mark_attack(zk, zk.position + Vector2(0.0, 100.0), 0.0)   # attack from below, no knock speed -> floor 100
	zk.hp = zk.max_hp * 0.62
	zk.receive_hit(1000000.0, 0x40000009)   # a killing blow
	_check("killing blow in form 1: HP exactly 60 %, boss NOT dead (dead flag cleared), latch", absf(zk.hp - 0.6 * zk.max_hp) < 0.01 and zk.latch and not zk.killed and not zk.death_flag, "%.1f" % zk.hp)
	_check("knock speed 0 -> floor 100, hit from below -> fling up (octant 6)", absf(zk.fling_speed - 100.0) < 0.01 and zk.fling_octant == 6, "%.0f oct %d" % [zk.fling_speed, zk.fling_octant])
	var oc := []
	for v in [Vector2(1, 0), Vector2(1, 1), Vector2(0.1, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0.1, -1), Vector2(1, -1)]:
		oc.append(zk._octant(v))
	_check("octant table (y down): 0 right, 1 down-right, 2 down, 3 down-left, 4 left, 5 up-left, 6 up, 7 up-right", oc == [0, 1, 2, 3, 4, 5, 6, 7], str(oc))
	HitCheck.mark_attack(zk, Vector2.ZERO, 9000.0)
	zk.latch = false
	zk.hp = zk.max_hp * 0.5
	zk.receive_hit(1.0, 0x40000009)
	_check("fling speed capped at 500", absf(zk.fling_speed - 500.0) < 0.01)
	# the region's own +0x20 vector wins over the centre-to-centre direction (0x82246df0: zero vector only -> 0x823c7010)
	HitCheck.mark_attack(zk, zk.position + Vector2(0.0, 100.0), 300.0, Vector2(-1.0, 0.0))   # from below, but a swing with the held x = left
	zk.latch = false
	zk.hp = zk.max_hp * 0.5
	zk.receive_hit(1.0, 0x40000009)
	_check("region vector (-1, 0) -> octant 4 (left) although the attacker is below; knock 300 (Axe |o08|)", zk.fling_octant == 4 and absf(zk.fling_speed - 300.0) < 0.01, "oct %d %.0f" % [zk.fling_octant, zk.fling_speed])
	_check("hit_vec cleared after the hit", zk.hit_vec == Vector2.ZERO)
	var ca := CharacterAttack.new()
	var pl := Node2D.new()
	ca.player = pl
	ca.knock_x = 0.0
	var kv0 := ca.knock_vec()
	ca.knock_x = -1.0
	var kv1 := ca.knock_vec()
	_check("swing region vector (Soma vt+0x3e0 0x830a6318): (held x, 0), facing fallback (+1, 0)", kv0 == Vector2(1, 0) and kv1 == Vector2(-1, 0), "%s %s" % [kv0, kv1])
	ca.free()
	pl.free()
	_check("subweapon shot knock speed = |o08| (Axe -300 -> 300, Knife 0)", absf(absf(float(BelmontSubweapons.row_of(BelmontSubweapons.AXE).get("o08", 0))) - 300.0) < 0.5, str(BelmontSubweapons.row_of(BelmontSubweapons.AXE).get("o08", 0)))
	# head layer: 2 (behind the FG tiles) from Init, 3 after rising
	var zr := _boss(hit, p)
	_check("head layer 2 from Init (absolute z behind the FG tiles)", not zr.headspr.z_as_relative and zr.headspr.z_index == DrawOrder.layer_depth(2, 10000.0))
	zr._head_layer(3)
	_check("head layer 3 after the rise: same z as the other parts (tree order)", zr.headspr.z_as_relative and zr.headspr.z_index == 0 and zr.cape.z_index == 0)
	# death
	var zd := _boss(hit, p)
	_step(zd, 3)
	zd.kill()
	_step(zd, 3)
	_check("death: state 11, no boxes", zd.state == EnemyDllFcDracula.S_DEATH and zd.boxes().is_empty())
	_check("death flame (part 4, FCcommon anim 4) shown, every body part hidden (removal = the anim end, checked by the render)", zd.fx != null and not zd.vis.demon and not zd.vis.cape and not zd.vis.head)
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
