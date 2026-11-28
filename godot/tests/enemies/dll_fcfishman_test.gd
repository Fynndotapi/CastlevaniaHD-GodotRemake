# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcfishman_test.gd   (docs/enemies/DLL_FCfishman.md)
# DLL_FCfishman. Part A on the real 00_10 grid: a water pit (surface row y 3360 / 3376 = type 8 / 4, floor y 3392) under a bridge (solid row y 3296, tiles 211..217):
# wake ring, hidden until the probe leaves the water, 3 splash drops, jump through the bridge, landing on it. Part B on a clean floor made at x 6080..6239 (row y 3200,
# walls at both ends, tiles 380 and 390): walk / chase / shoot / Hard values, water re-entry (HP restored, zone respawn x), out-of-room timer, hit -> state 3, death flame, reset.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcfishman/fcfishman"
const DT := 1.0 / 60.0
const PIT_Y := 3392.0
const FLOOR_Y := 3200.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)
		for c in e.get_parent().get_children():
			if c is FishmanDrop:
				c._physics_process(DT)

func _run_until(e: EnemyDllFcFishman, s: int, limit := 900) -> int:
	var n := 0
	while e.state != s and n < limit:
		_step(e, 1)
		n += 1
	return n

func _fish(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcFishman:
	var e := EnemyDllFcFishman.new()
	e.position = pos
	e.facing = facing
	e.hit = hit
	e.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(e)
	e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCfishman")}, target, hard)
	return e

func _ground(e: EnemyDllFcFishman, s: int) -> void:   # put a fish on the clean floor in a walking state with its body registered (as after a landing)
	e.state = s
	e.entered = false
	e.spr.visible = true
	e.flags = 0x40000009
	e.terrain.register_rect(-5, -30, 6, 1)
	e.terrain.gravity_on = true
	e.p_wall_l_ofs = Vector2(-8.0, -14.0)
	e.p_wall_r_ofs = Vector2(8.0, -14.0)
	e.p_floor = false
	e.p_ceil = false
	e.rect_reg = true

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(9000, 9000)
	_check("grid: water tiles over the pit floor, a bridge above", hit.type_at(3470 >> 4, 3368 >> 4) & 8 != 0 and hit.type_at(3470 >> 4, 3400 >> 4) == 3 and hit.type_at(3470 >> 4, 3300 >> 4) == 3)

	# A1. state 0 in the pit: hidden, lists clear, no spawn drop, gravity off, flags 0x40000008
	var f := _fish(hit, Vector2(3470, PIT_Y), 1, t)
	_step(f, 3)
	_check("starts in state 0, part hidden, no boxes", f.state == EnemyDllFcFishman.S_WAIT and not f.spr.visible and f.boxes().is_empty())
	_check("gravity off, nothing registered, no drop (y unchanged)", not f.terrain.gravity_on and not f.terrain.registered and f.position.y == PIT_Y, "y %.1f" % f.position.y)
	_check("flags 0x40000008 (contact only); the (0, -18) probe is in the water", f.flags == 0x40000008 and f.r_tile & 8 != 0, str(f.r_tile))

	# A2. wake ring 128 < |dx| < 144, |dy| < 160, same room
	for dx in [128.0, 144.0, 100.0, 200.0]:
		t.position = Vector2(3470 + dx, PIT_Y)
		_step(f, 2)
		_check("dx %d: no wake" % dx, f.state == EnemyDllFcFishman.S_WAIT)
	t.position = Vector2(3470 + 135, PIT_Y - 160)
	_step(f, 2)
	_check("dy 160: no wake", f.state == EnemyDllFcFishman.S_WAIT)
	t.position = Vector2(3470 - 143.5, PIT_Y - 96)   # on the bridge (y 3296), 96 above
	_step(f, 1)
	_check("dx -143.5, dy -96: wakes (state 1)", f.state == EnemyDllFcFishman.S_JUMP)

	# A3. jump: faces the target, v = (0, -350), vy += 500 dt; hidden while the probe is in the water, then shown with 3 splash drops
	_step(f, 1)
	_check("faces the target (left), flags 0x40000009", f.dir == -1.0 and f.facing == -1 and f.flags == 0x40000009)
	_check("still hidden: the probe point is in the water", not f.spr.visible and f.drops.is_empty())
	var n := 0
	while not f.spr.visible and n < 60:
		_step(f, 1)
		n += 1
	_check("shown once the probe leaves the water (~14 px up), 3 drops at (x, y - 16)", f.spr.visible and f.drops.size() == 3 and f.position.y < PIT_Y - 13.0 and f.position.y > PIT_Y - 30.0 and absf(f.drops[0].position.y - (f.position.y - 16.0)) < 12.0, "n %d y %.1f drops %d" % [n, f.position.y, f.drops.size()])
	var vs: Array = f.drops.map(func(d): return d.vel)
	_check("drop velocities (24, -250) (48, -120) (-48, -120) at creation", absf(vs[0].x - 24.0) < 0.01 and absf(vs[1].x - 48.0) < 0.01 and absf(vs[2].x + 48.0) < 0.01 and vs[0].y <= -230.0 and vs[0].y >= -250.0 and absf(vs[0].y - vs[1].y + 130.0) < 0.01, str(vs))
	var dr := f.drops.duplicate()
	var y0 := PIT_Y
	var top := f.position.y
	while f.vel.y < 0.0 and n < 300:
		_step(f, 1)
		top = minf(top, f.position.y)
		n += 1
	_check("rises ~114..122 px (350^2 / 1000 with the one-frame mover lag) in ~0.7 s, through the bridge", y0 - top > 110.0 and y0 - top < 123.0 and n > 38 and n < 46, "rise %.1f n %d" % [y0 - top, n])
	_check("non-Hard keeps the jump anim", f.spr.animation == "a001")
	n = 0
	while f.state == EnemyDllFcFishman.S_JUMP and n < 300:
		_step(f, 1)
		n += 1
	_check("lands on the bridge (y 3296) in state 3 or 4", (f.state == EnemyDllFcFishman.S_CHASE or f.state == EnemyDllFcFishman.S_SHOOT) and absf(f.position.y - 3296.0) <= 1.0, "state %d y %.1f" % [f.state, f.position.y])
	_step(f, 12)
	_check("splash drops freed after 1.0 s", dr.all(func(d): return not is_instance_valid(d) or d.is_queued_for_deletion()))
	_check("body rect registered, gravity on, wall probes (-8, -14) / (8, -14), floor / ceiling slots off", f.terrain.registered and f.terrain.gravity_on and f.rect_reg and f.p_wall_r_ofs == Vector2(8, -14) and f.p_wall_l_ofs == Vector2(-8, -14) and not f.p_floor and not f.p_ceil)
	f.queue_free()

	# B. clean floor
	for tx in range(380, 390):
		for ty in range(194, 200):
			hit.set_grid_type(tx, ty, 0)
		hit.set_type(tx, 200, 3)
	for ty in range(190, 200):
		hit.set_type(380, ty, 3)
		hit.set_type(390, ty, 3)
	var g := _fish(hit, Vector2(6130, FLOOR_Y), 1, t)
	_step(g, 2)
	_ground(g, EnemyDllFcFishman.S_CHASE)
	t.position = Vector2(6230, FLOOR_Y)
	_step(g, 2)
	_check("chase: faces the player (right) and walks 60 px/s", g.dir == 1.0 and absf(g.vel.x - 60.0) < 0.5 and g.spr.animation == "a000", str(g.vel))
	var cx := g.position.x
	n = _run_until(g, EnemyDllFcFishman.S_SHOOT)
	_check("chase lasts 1.0 s then shoots", absi(n - 58) <= 3, str(n))
	_check("walked ~60 px", absf((g.position.x - cx) - 60.0) < 6.0, "dx %.1f" % (g.position.x - cx))
	_step(g, 2)
	_check("shoot: still, attack pose (anim 2)", g.vel.x == 0.0 and g.spr.animation == "a002")
	n = 0
	while g.shots.is_empty() and n < 60:
		_step(g, 1)
		n += 1
	_check("fireball after 0.3 s at (x + 6, y - 24)", absi(n - 18) <= 3 and g.shots.size() == 1 and absf(g.shots[0].position.y - (g.position.y - 24.0)) < 0.01 and absf(g.shots[0].position.x - (g.position.x + 6.0)) < 0.01, "n %d" % n)
	var s0: DllShotFireball = g.shots[0]
	_check("fireball 150 px/s level toward the facing, breakable (flags 0x4000010a), power = ATK", absf(s0.vel.x - 150.0) < 0.01 and s0.vel.y == 0.0 and (s0.flags & 8) != 0 and s0.atk == g.atk)
	n = _run_until(g, EnemyDllFcFishman.S_CHASE)
	_check("0.3 s after the shot: back to state 3", absi(n - 18) <= 3, str(n))
	g.queue_free()

	# B2. Hard: speed 120, chase 0.5 s, two shots (level + (dir, -0.5)), plus a 45 degree shot while falling out of a jump
	var h := _fish(hit, Vector2(6200, FLOOR_Y), -1, t, true)
	_step(h, 2)
	_ground(h, EnemyDllFcFishman.S_CHASE)
	t.position = Vector2(6110, FLOOR_Y)
	_step(h, 2)
	_check("Hard: walks 120 px/s toward the player (left)", absf(h.vel.x + 120.0) < 0.5, str(h.vel))
	n = _run_until(h, EnemyDllFcFishman.S_SHOOT)
	_check("Hard: chase 0.5 s", absi(n - 28) <= 3, str(n))
	n = 0
	while h.shots.size() < 2 and n < 80:
		_step(h, 1)
		n += 1
	_check("Hard: two shots, level then (dir, -0.5) at 150 px/s", h.shots.size() == 2 and h.shots[0].vel.distance_to(Vector2(-150, 0)) < 0.01 and h.shots[1].vel.distance_to(Vector2(-1, -0.5).normalized() * 150.0) < 0.01, str(h.shots.map(func(s): return s.vel)))
	h.queue_free()
	var j := _fish(hit, Vector2(6200, FLOOR_Y), 1, t, true)
	_step(j, 2)
	j.state = EnemyDllFcFishman.S_WAIT
	j.entered = false
	t.position = Vector2(6200 - 135, FLOOR_Y)
	_step(j, 4)
	var anim2 := false
	var fired_vy := -999.0
	n = 0
	while j.state == EnemyDllFcFishman.S_JUMP and n < 300:
		_step(j, 1)
		anim2 = anim2 or j.spr.animation == "a002"
		if j.fired and fired_vy < -900.0:
			fired_vy = j.vel.y
		n += 1
	_check("Hard jump: attack pose near the apex, one shot when the fall starts", anim2 and j.shots.size() == 1 and fired_vy >= 0.0 and fired_vy < 12.0, str(fired_vy))
	_check("Hard falling shot: 45 degrees down toward the facing", j.shots[0].vel.distance_to(Vector2(-1, 1).normalized() * 150.0) < 0.01, str(j.shots[0].vel))
	j.queue_free()

	# B3. water under the (0, -18) probe: a type 8 tile at (387, 198) -> HP back to max, 3 drops, state 6 (hidden, 3 s), back to the start spot / a zone x, then state 0
	hit.set_type(387, 198, 8)
	var w := _fish(hit, Vector2(6200, FLOOR_Y), 1, t)
	_step(w, 2)
	w.start = Vector2(6200, FLOOR_Y)
	w.hp = 1.0
	_ground(w, EnemyDllFcFishman.S_WALK)
	w.entered = true
	w.dir = 1.0
	w.vel.x = 60.0
	w.position = Vector2(6200, FLOOR_Y)
	w._prev_pos = w.position
	t.position = Vector2(6200, FLOOR_Y - 400)
	var nd := w.drops.size()
	_step(w, 1)
	_check("water under the probe: state 6, HP back to max, 3 drops", w.state == EnemyDllFcFishman.S_SPLASH and w.hp == w.max_hp and w.drops.size() == nd + 3, "state %d hp %.1f" % [w.state, w.hp])
	w.position.x = 6150.0
	_step(w, 2)
	_check("state 6: hidden, flags 0x40000008, lists clear, gravity off, back at the start spot", not w.spr.visible and w.flags == 0x40000008 and not w.terrain.registered and not w.terrain.gravity_on and w.position == Vector2(6200, FLOOR_Y), str(w.position))
	n = _run_until(w, EnemyDllFcFishman.S_WAIT)
	_check("hidden for 3 s, then state 0", absi(n - 180) <= 3, str(n))
	var zw := _fish(hit, Vector2(6200, FLOOR_Y), 1, t)   # via the air: new x in the zone, start y
	_step(zw, 2)
	zw.has_zone = true
	zw.zone_rect = Rect2(6100.0, FLOOR_Y - 6.0, 130.0, 6.0)
	zw.start = Vector2(6200, FLOOR_Y)
	zw.position = Vector2(6200, FLOOR_Y)
	zw.state = EnemyDllFcFishman.S_FALL
	zw.entered = true
	zw.terrain.register_rect(-5, -30, 6, 1)
	_step(zw, 1)
	_step(zw, 1)
	_check("state 5 into water: state 6 at a random x of the zone, start y", zw.state == EnemyDllFcFishman.S_SPLASH and zw.position.x >= 6100.0 and zw.position.x <= 6230.0 and zw.position.y == FLOOR_Y, str(zw.position))
	zw.queue_free()
	w.queue_free()
	hit.set_type(387, 198, 0)

	# B4. out of the player's room for > 5 s: state 3 -> 2; state 2 turns round on entry and walks; near the player (128 x 128) -> 3; a hit in state 2 -> 3
	var r := _fish(hit, Vector2(6150, FLOOR_Y), 1, t)
	_step(r, 2)
	var far := Vector2(100, 100)
	r.room_at = func(p: Vector2) -> int: return 7 if p.x > 6000.0 else 3   # the player is in another room
	t.position = far
	_ground(r, EnemyDllFcFishman.S_CHASE)
	_step(r, 2)
	n = _run_until(r, EnemyDllFcFishman.S_WALK, 900)
	_check("out of the room: after 5 s in state 3 (5 cycles of walk 1 s + shot 0.6 s) -> state 2", n > 440 and n < 520, str(n))
	var d0 := r.dir
	_step(r, 2)
	_check("state 2 turns round on entry and walks at 60", r.dir == -d0 and absf(absf(r.vel.x) - 60.0) < 0.5, "%s %s" % [d0, r.dir])
	r.room_at = func(_p: Vector2) -> int: return 7
	t.position = r.position + Vector2(127, 0)
	_step(r, 2)
	_check("player within 128 x 128 in the room: state 3", r.state == EnemyDllFcFishman.S_CHASE)
	r.state = EnemyDllFcFishman.S_WALK
	r.entered = true
	t.position = far
	_step(r, 1)
	r._on_hit_alive()
	_step(r, 1)
	_check("a hit in state 2 wakes state 3", r.state == EnemyDllFcFishman.S_CHASE)
	r.out_t = 3.0
	r._on_hit_alive()
	_check("every damaged flag zeroes the out-of-room timer", r.out_t == 0.0)
	r.queue_free()

	# B5. wall turn (right wall = tile 390 = x 6240, probe at x + 8)
	var q := _fish(hit, Vector2(6200, FLOOR_Y), 1, t)
	_step(q, 2)
	_ground(q, EnemyDllFcFishman.S_WALK)
	q.entered = true
	q.dir = 1.0
	q.vel.x = 60.0
	t.position = Vector2(6200, FLOOR_Y - 400)
	var turned := false
	for i in 120:
		_step(q, 1)
		if q.dir < 0.0:
			turned = true
			break
	_check("turns at the wall (probe x + 8 reaches 6240)", turned and q.position.x > 6225.0 and q.position.x < 6240.0, "x %.1f" % q.position.x)
	q.queue_free()

	# B6. fall off an edge: state 5 -> 3 on landing
	hit.set_type(385, 200, 0)
	hit.set_type(386, 200, 0)
	var e := _fish(hit, Vector2(6150, FLOOR_Y), 1, t)
	_step(e, 2)
	_ground(e, EnemyDllFcFishman.S_WALK)
	e.entered = true
	e.dir = 1.0
	e.vel.x = 60.0
	t.position = Vector2(6100, FLOOR_Y - 400)
	n = _run_until(e, EnemyDllFcFishman.S_FALL, 200)
	_check("walks off the edge: state 5 (jump anim, vx 0)", e.state == EnemyDllFcFishman.S_FALL, str(n))
	e.queue_free()

	# B7. death: part 0 hidden, flame (child, freed with the fish), removed at the flame's end; reset -> state 6
	var k := _fish(hit, Vector2(6180, FLOOR_Y), 1, t)
	_step(k, 2)
	k._on_death()
	_step(k, 2)
	_check("death: state 7, part 0 hidden, flame shown", k.state == EnemyDllFcFishman.S_DEATH and not k.spr.visible and k.fx != null and k.fx.visible)
	await create_timer(0.6).timeout   # the flame anim runs on engine frames
	_step(k, 2)
	_check("flame ends: done / removed", k.done and k.removed)
	k.reset()
	_check("reset: state 6 (hidden 3 s then 0), done off, flame freed", k.state == EnemyDllFcFishman.S_SPLASH and not k.done and k.fx == null)
	var fx_owner := _fish(hit, Vector2(6180, FLOOR_Y), 1, t)
	_step(fx_owner, 2)
	fx_owner._on_death()
	_step(fx_owner, 2)
	var flame: AnimatedSprite2D = fx_owner.fx
	fx_owner.free()
	_check("the death flame is a child: freed with its owner", not is_instance_valid(flame))

	# C. drops free themselves 1.0 s after the splash even when the fish is gone
	var holder := _fish(hit, Vector2(3470, PIT_Y), 1, t)
	_step(holder, 2)
	holder._splash()
	var dr2 := holder.drops.duplicate()
	holder.free()
	_check("3 drops exist after the fish is removed", dr2.size() == 3 and dr2.all(func(d): return is_instance_valid(d)))
	await create_timer(1.3).timeout
	_check("drops of a removed fish free themselves (1.0 s)", dr2.all(func(d): return not is_instance_valid(d)))
	quit(1 if fails > 0 else 0)
