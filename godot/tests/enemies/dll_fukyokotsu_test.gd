# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fukyokotsu_test.gd   (docs/enemies/DLL_FuKyokotsu.md)
# Values from the DLL (0x89211880 .. 0x89215348): room probes grow 8 px per update, 16 ceiling positions at left + 16 + 32 k, patrol bounds = walls -+ 172, links to DLL_FuDokugan (416, 1624) and
# DLL_FuRyukibi (608, 688), hold 1.5 s (Hard 1.0), patrol 20 px/s (Hard 40), the 1.5 s tick -> two hops (vy -250, 0.2 s gaps) or the katana order (1.5 s, 0.5 s steps, 1.0 s tail),
# six katana slots (3.8 s, Hard 2.8), rain (3 s accumulator, 1.5 s, 5 s run, schedule tables), souls (9 s), death (29 effects at 0.1 s + 4 final, SE 0x35).
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_kyokotsu/kyokotsu"
const DT := 1.0 / 60.0
var fails := 0

class Comp extends Node2D:
	var pub_dead := false
	var pub_pos := Vector2.ZERO

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: EnemyBase, n: int) -> void:
	for i in n:
		e._physics_process(DT)

var finds: Array = []
var comps := {}

func _find(n: String, pt: Vector2, _me: Node) -> Node2D:
	finds.append([n, pt])
	return comps.get(n, null)

func _k(pos: Vector2, target: Node2D, hard := false) -> EnemyDllFuKyokotsu:
	var z := EnemyDllFuKyokotsu.new()
	z.position = pos
	z.facing = 1
	z.room_at = func(p: Vector2) -> int: return 1 if p.y < 5000.0 else 2
	z.find_enemy = _find
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuKyokotsu")}, target, hard)
	return z

func _probe_hit(d: EnemyDllFuKyokotsu) -> void:   # the four probes find the walls / ceiling / floor
	d.p_wall_l_ofs.x = -24.0
	d.p_wall_r_ofs.x = 1000.0
	d.p_ceil_ofs.y = -40.0
	d.p_floor_ofs.y = 8.0
	d.r_wall_l = 4
	d.r_wall_r = -2
	d.r_ceil = 3
	d.r_floor = -1

func _to_patrol(d: EnemyDllFuKyokotsu, t: Node2D) -> void:   # init pass, links, then the target in the room and the hold
	_step(d, 2)
	_probe_hit(d)
	_step(d, 8)
	t.position = Vector2(500, 300)
	_step(d, 100)

func _init() -> void:
	SePlayer.enabled = false
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(9000, 9000)   # other room
	var d := _k(Vector2(400, 300), t)
	_step(d, 1)
	_check("state 0 sub 1: the four room probes are on at (-8, -16), (8, -16), (0, -24), (0, -8)", d.state == 0 and d.sub == 1 and d.p_wall_l and d.p_wall_r and d.p_ceil and d.p_floor and d.p_wall_l_ofs == Vector2(-8, -16) and d.p_wall_r_ofs == Vector2(8, -16) and d.p_ceil_ofs == Vector2(0, -24) and d.p_floor_ofs == Vector2(0, -8), "%s %s %s %s" % [d.p_wall_l_ofs, d.p_wall_r_ofs, d.p_ceil_ofs, d.p_floor_ofs])
	d.r_wall_l = 0
	d.r_wall_r = 0
	d.r_ceil = 0
	d.r_floor = 0
	_step(d, 3)
	_check("each probe grows 8 px per update while it finds nothing", d.p_wall_l_ofs.x == -8.0 - 24.0 and d.p_wall_r_ofs.x == 8.0 + 24.0 and d.p_ceil_ofs.y == -24.0 - 24.0 and d.p_floor_ofs.y == -8.0 + 24.0, "%s %s %s %s" % [d.p_wall_l_ofs, d.p_wall_r_ofs, d.p_ceil_ofs, d.p_floor_ofs])
	_probe_hit(d)
	_step(d, 1)
	var lx := -24.0 + 4.0 + d.position.x
	var rx := 1000.0 - 2.0 + d.position.x
	_check("bounds = left wall + 172 and right wall - 172; probes off", is_equal_approx(d.bound_l, lx + 172.0) and is_equal_approx(d.bound_r, rx - 172.0) and not d.p_wall_l and not d.p_floor, "%s %s" % [d.bound_l, d.bound_r])
	_check("16 ceiling positions at left + 16 + 32 k, y = ceiling + 32", d.rain_pos.size() == 16 and is_equal_approx(d.rain_pos[0].x, lx + 16.0) and is_equal_approx(d.rain_pos[15].x, lx + 16.0 + 32.0 * 15.0) and is_equal_approx(d.rain_pos[3].y, d.position.y - 40.0 + 3.0 + 32.0), "%s" % [d.rain_pos[0]])
	_step(d, 10)
	_check("no companion found: stays in state 0 and asks for DLL_FuDokugan at (416, 1624)", d.state == 0 and finds.size() > 0 and finds[0][0] == "DLL_FuDokugan" and finds[0][1] == Vector2(416, 1624), str(finds.slice(0, 1)))
	var dok := Comp.new()
	var ryu := Comp.new()
	comps = {"DLL_FuDokugan": dok, "DLL_FuRyukibi": ryu}
	root.add_child(dok)
	root.add_child(ryu)
	_step(d, 10)
	var asked_r := false
	for f in finds:
		if f[0] == "DLL_FuRyukibi" and f[1] == Vector2(608, 688):
			asked_r = true
	_check("both links found -> state 1; DLL_FuRyukibi asked at (608, 688)", d.state == EnemyDllFuKyokotsu.S_WAIT and d.comp[0] == dok and d.comp[1] == ryu and asked_r and d.ryukibi_found, "%s" % d.state)
	_step(d, 10)
	_check("wait: the target is in another room", d.state == EnemyDllFuKyokotsu.S_WAIT)
	t.position = Vector2(500, 300)
	_step(d, 2)
	_check("target in the room -> hold (state 4)", d.state == EnemyDllFuKyokotsu.S_HOLD, str(d.state))
	_step(d, 85)
	_check("hold lasts 1.5 s", d.state == EnemyDllFuKyokotsu.S_HOLD)
	_step(d, 8)
	_check("then the patrol (state 2)", d.state == EnemyDllFuKyokotsu.S_PATROL, str(d.state))
	# patrol
	d.bound_l = -1e6
	d.bound_r = 1e6
	d.busy = true   # keep the scheduler quiet while the speed is measured
	var x0 := d.position.x
	d.dir = 1.0
	_step(d, 60)
	_check("patrol speed 20 px/s", absf((d.position.x - x0) - 20.0) < 1.0, str(d.position.x - x0))
	d.bound_r = d.position.x - 1.0
	_step(d, 1)
	_check("turns at the right bound (dir -1, flip)", d.dir < 0.0 and d.facing == -1, str(d.dir))
	d.bound_r = 1e6
	d.bound_l = d.position.x + 1.0
	_step(d, 1)
	_check("turns at the left bound", d.dir > 0.0)
	d.bound_l = -1e6
	d.busy = false
	# katana slots: the first update makes slots 0..3 (4 / 5 only with a soul), with records {id 0x58, mode 1, pos = body + anchor, flags 0x400010a2}
	var ks: Array = d.shot_log.filter(func(s: Dictionary) -> bool: return s.id == 0x58 and s.mode == 1)
	_check("katana slots 0..3 made at once (3.8 s timers start full), records {type 0, id 0x58, mode 1, flags 0x400010a2, life 5}", ks.size() == 4 and ks[0].flags == 0x400010a2 and ks[0].type == 0 and ks[0].life == 5.0 and ks[0].slot == 0 and ks[3].slot == 3, str(ks.size()))
	_check("record position = body + anchor (36, -16)", ks[0].pos.is_equal_approx(Vector2(d.position.x, d.position.y) + Vector2(36, -16)) or absf(ks[0].pos.y - (d.position.y - 16.0)) < 1.0, str(ks[0].pos))
	_check("slots 4 / 5 wait for a soul", not d.slots[4].active and not d.slots[5].active)
	var kat: Array = d.shots.filter(func(q) -> bool: return q is DllShotFumaKatana and q.mode == 1)
	_check("host katana objects built since 2026-11-08: one DllShotFumaKatana per mode 1 record, sharing the slot record", kat.size() == 4 and kat[0].slot == d.slots[0] and kat[3].slot == d.slots[3], str(kat.size()))
	var s0: DllShotFumaKatana = kat[0]
	for i in 130:
		for q in kat:
			if is_instance_valid(q) and not q.dead:
				q._physics_process(DT)
	_check("after the 2 s materialise the katanas write the ready byte: slots 0..3 ready, so the order can start", d.slots[0].ready and d.slots[1].ready and d.slots[2].ready and d.slots[3].ready and s0.state == 2, "%s %d" % [d.slots[0].ready, s0.state])
	for q in kat:
		q.free()
	for sl in d.slots:
		sl.ready = false
	d.souls = 1
	_step(d, 1)
	_check("one soul: slots 4 and 5 are made too", d.slots[4].active and d.slots[5].active)
	d.souls = 0
	# katana consumed by the host: a free slot counts 3.8 s
	d.slots[0].active = false
	var n_a := d.shot_log.size()
	_step(d, 60 * 3)
	_check("a free slot waits 3.8 s before a new katana", d.shot_log.size() == n_a)
	_step(d, 60)
	_check("the new katana comes after 3.8 s", d.shot_log.size() == n_a + 1 and d.slots[0].active)
	# tick: not all ready -> 1.5 s then two hops
	d.busy = false
	d.tick_clock = 0.0
	d.hop_req = false
	d.hop_active = false
	d.hop_count = 0
	d.vel = Vector2.ZERO
	var ticks := 0
	while not d.hop_req and ticks < 200:
		_step(d, 1)
		ticks += 1
	_check("tick every 1.5 s: katanas not ready -> hop requested and busy", d.hop_req and d.busy and ticks >= 88 and ticks <= 95, str(ticks))
	var started := 0
	while not d.hop_active and started < 200:
		_step(d, 1)
		started += 1
	_check("hops start 1.5 s later", started >= 85 and started <= 95, str(started))
	var jumps := 0
	var vy_seen := 0.0
	for i in 400:
		var before := d.hop_count
		_step(d, 1)
		if d.hop_count > before:
			jumps += 1
			vy_seen = d.vel.y
			d.vel.y = -1.0
			for j in 5:
				_step(d, 1)
			d.vel.y = 0.0   # land (no terrain in this test)
		if not d.hop_active:
			break
	_check("two hops with vy -250, then busy clears", jumps == 2 and vy_seen == -250.0 and not d.busy and not d.hop_req, "%s %s %s" % [jumps, vy_seen, d.busy])
	# the katana order: all six ready (souls 1 for 4 / 5) -> sides, 1.5 s, one slot per 0.5 s in the pattern order, 1.0 s tail
	d.souls = 1
	_step(d, 1)
	for s in d.slots:
		s.ready = true
	d.busy = false
	d.hop_req = false
	d.hop_active = false
	d.vel = Vector2.ZERO
	t.position = Vector2(100000, 300)
	d.tick_clock = 1.5
	_step(d, 1)
	_check("all ready at the tick: the order is pending, busy", d.seq_pending and d.busy and absf(d.seq_timer - 1.5) < 0.02, "%s %s %s" % [d.seq_pending, d.busy, d.seq_timer])
	var order: Array = []
	var pat := d.seq_pattern
	var go_seen := {}
	for i in 60 * 6:
		_step(d, 1)
		for k in 6:
			if d.slots[k].go and not go_seen.has(k):
				go_seen[k] = i
				order.append(k)
		if not d.busy:
			break
	var exp: Array = []
	for j in 6:
		exp.append(EnemyDllFuKyokotsu.ORDER[pat * 6 + j])
	_check("the six katanas go in the pattern order (pattern %d)" % pat, order == exp, "%s vs %s" % [order, exp])
	var gaps_ok := true
	for j in range(1, 6):
		var g: int = go_seen[exp[j]] - go_seen[exp[j - 1]]
		if g < 28 or g > 32:
			gaps_ok = false
	_check("0.5 s between the katanas", gaps_ok, str(go_seen))
	_check("busy clears 1.0 s after the sixth", not d.busy and not d.seq_running)
	_check("sides = +-1 (the chosen player is far to the right)", d.slots[0].side == 1.0, str(d.slots[0].side))
	d.souls = 0
	# souls: Dokugan dies -> soul 1, Ryukibi dies -> soul 2
	dok.pub_dead = true
	dok.pub_pos = Vector2(3000, 1000)
	var logn := d.shot_log.size()
	_step(d, 60)
	_check("soul 1 released: wisps at the companion", d.soul_state[0] == 2 and d.soul_count[0] >= 9, "%s %s" % [d.soul_state[0], d.soul_count[0]])
	_step(d, 60 * 9)
	_check("soul 1 arrives after 9 s: souls 1, visible", d.souls == 1 and d.soul_vis[0] and d.soul_state[0] == 4, "%s %s" % [d.souls, d.soul_state[0]])
	var wisps := 0
	var flash := {}
	for s in d.shot_log.slice(logn):
		if s.id == 0x59 and s.mode == 0x24:
			wisps += 1
		if s.id == 0x59 and s.mode == 5:
			flash = s
	_check("exactly 20 wisp records (id 0x59, mode 0x24)", wisps == 20, str(wisps))
	_check("arrival flash at (3952, 1120)", flash.get("pos", Vector2.ZERO) == Vector2(3952, 1120), str(flash))
	_step(d, 120)
	var anchor := d.position + Vector2(-d.dir * 32.0, -48.0)
	_check("soul 1 follows to (-dir x 32, -48)", d.soul_pos[0].distance_to(anchor) < 40.0, "%s %s" % [d.soul_pos[0], anchor])
	ryu.pub_dead = true
	ryu.pub_pos = Vector2(608, 688)
	_step(d, 60 * 10)
	_check("soul 2 arrives after 9 s: souls 2", d.souls == 2 and d.soul_vis[1], str(d.souls))
	# rain: souls >= 2, player in the room: 3 s accumulator, 1.5 s delay, a 5 s run, one shot per position when its table time passes
	d.busy = true   # no ticks in the way
	d.rain_acc = 0.0
	d.rain_armed = false
	d.rain_running = false
	var rg := 0
	while not d.rain_armed and rg < 400:
		_step(d, 1)
		rg += 1
	_check("rain armed after 3 s with both souls and a player in the room", d.rain_armed and rg >= 170 and rg <= 190, str(rg))
	var r0 := d.shot_log.size()
	var run := 0
	while not d.rain_running and run < 200:
		_step(d, 1)
		run += 1
	_check("the run starts 1.5 s later", run >= 85 and run <= 95, str(run))
	var tab: Array = EnemyDllFuKyokotsu.RAIN_NORMAL[d.rain_pattern]
	_step(d, 60 * 6)
	var rain: Array = d.shot_log.slice(r0).filter(func(s: Dictionary) -> bool: return s.id == 0x58 and s.mode == 2)
	var want := 0
	for u in 16:
		if tab[u] < 5.0:
			want += 1
	_check("rain pattern %d: one shot per scheduled position (%d), mode 2, flags 0x400010a2" % [d.rain_pattern, want], rain.size() == want and rain[0].flags == 0x400010a2, str(rain.size()))
	_check("the rain ends after 5 s (disarmed, positions re-armed)", not d.rain_running and not d.rain_armed and not d.rain_pos[0].fired)
	# death
	var dd := _k(Vector2(400, 300), t)
	_to_patrol(dd, t)
	dd.kill()
	var before := root.get_child_count()
	_step(dd, 1)
	_check("death: state 3, published dead flag, katana slots told, anim frozen", dd.state == EnemyDllFuKyokotsu.S_DYING and dd.pub_dead and dd.slots[0].dying and dd.spr.speed_scale == 0.0, str(dd.state))
	var fxn: Array = []
	for i in 400:
		await physics_frame
		_step(dd, 1)
		for c in root.get_children():
			if c is AnimatedSprite2D and not c is EnemyBase and c.get_parent() == root and not fxn.has(c):
				fxn.append(c)
		if dd.done:
			break
	_check("29 random effects then the 4 final ones (33)", dd.effects_made == 33, str(dd.effects_made))
	_check("SE 0x35 with every effect (29 + 1)", dd.sounds.count(0x35) == 30, str(dd.sounds.count(0x35)))
	_check("done after ~3 s: hidden, removed", dd.done and dd.removed and not dd.spr.visible, str(dd.clock))
	for i in 120:
		await physics_frame
	var left := fxn.filter(func(c): return is_instance_valid(c) and not c.is_queued_for_deletion())
	_check("every effect frees itself", left.is_empty() and fxn.size() >= 33, "%s %s" % [left.size(), fxn.size()])
	# Hard
	var h := _k(Vector2(400, 300), t, true)
	_to_patrol(h, t)
	_check("Hard: hold 1.0 s, speed 40, slot timer 2.8", h.hold_dur == 1.0 and h._speed() == 40.0 and h.slots[0].timer <= 2.8 + 0.001, "%s %s" % [h.hold_dur, h._speed()])
	_check("draw: part 0 at layer 3 / depth 10000 (regular enemy band), the two soul parts at the record default 25000 (effect band z 6, absolute)", h.z_index == DrawOrder.layer_depth(3, 10000.0) and h.soul_sprite[0].z_index == DrawOrder.EFFECT_ORTHO and not h.soul_sprite[0].z_as_relative and h.pal_row == 0, "%s %s" % [h.z_index, h.soul_sprite[0].z_index])
	print("fails: ", fails)
	quit(fails)
