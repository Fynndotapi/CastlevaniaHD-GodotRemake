# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcpanther_test.gd   (docs/enemies/DLL_FCpanther.md, docs/DLC_ENEMIES.md)
# FCpanther states (wait / run / low leap / high leap (Hard) / death) on EnemyDllBase.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcpanther/fcpanther"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _pan(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcPanther:
	var z := EnemyDllFcPanther.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCpanther")}, target, hard)
	return z

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(190, 216):   # floor row y 640 over x 3040..3455
		hit.set_type(tx, 40, 3)
	for ty in range(30, 40):     # wall columns at x 3408 (right) and x 3040 (left)
		hit.set_type(213, ty, 3)
		hit.set_type(190, ty, 3)
	var p := Node2D.new()
	root.add_child(p)
	p.position = Vector2(9000, 9000)
	_check("stats row: HP / ATK from EnemyParam04", StageObjects._dlc_stats("DLL_FCpanther") != null)

	# 1. drop, waiting in state 0
	var z := _pan(hit, Vector2(3250, 620), 1, p)
	_step(z, 3)
	_check("first frames: on the floor row (y 640), state 0, gravity on, body registered", absf(z.position.y - 640.0) <= 1.0 and z.state == EnemyDllFcPanther.S_WAIT and z.terrain.gravity_on and z.terrain.registered, "y %.2f s %d" % [z.position.y, z.state])
	_check("hit flags 0x40000069, flame offset (0, -8)", z.flags == 0x40000069 and z.fx_off == Vector2(0, -8))
	_check("hurt box while waiting (part 0 box -11 -11 22 11)", not z.hurt_boxes().is_empty())

	# 2. wake: same room, |dx| < 80, |dy| < 128
	p.position = Vector2(3250 + 80, 640)
	_step(z, 2)
	_check("dx 80: stays in wait", z.state == EnemyDllFcPanther.S_WAIT)
	p.position = Vector2(3250 + 79, 640 - 127)
	_step(z, 2)
	_check("dx 79, dy 127: wakes to run", z.state == EnemyDllFcPanther.S_RUN, str(z.state))

	# 3. run at 150 px/s in the facing direction (does not turn to the player)
	p.position = Vector2(3250 - 60, 640)
	_step(z, 2)
	_check("run: +150 px/s in the set.dat facing, never re-faces the player", z.dir == 1.0 and absf(z.vel.x - 150.0) < 0.5, str(z.vel))
	var x0 := z.position.x
	_step(z, 30)
	_check("0.5 s = ~75 px", absf((z.position.x - x0) - 75.0) < 8.0, "dx %.1f" % (z.position.x - x0))

	# 4. walls: the wall probe is 8 px out but the body rect (box -11..11) is pushed out to 11 px: against a flush wall the probe stays 3 px short and the
	# panther presses on (INFERRED consequence of the CONFIRMED probe offsets 8 / body rect 11); the turn itself (0x88291f90) comes from the lost timer
	var zw := _pan(hit, Vector2(3380, 620), 1, p)
	p.position = Vector2(3340, 640)
	_step(zw, 3)
	_step(zw, 120)
	_check("flush wall: pressed against it, probe (x + 8) stays short of the wall tile", zw.position.x > 3390.0 and zw.position.x < 3398.0 and zw.r_wall_r == 0 and zw.state == EnemyDllFcPanther.S_RUN, "x %.1f" % zw.position.x)
	zw.home_room = -99   # away from the home room: the lost timer turns it round once a second
	_step(zw, 2)
	_check("lost timer: away from the home room -> turns (dir -1, flip, vx -150), timer 1 s", zw.dir < 0.0 and zw.facing == -1 and absf(zw.vel.x + 150.0) < 0.5 and zw.lost > 0.9, "dir %.0f lost %.2f vx %.0f" % [zw.dir, zw.lost, zw.vel.x])
	_step(zw, 61)
	_check("1 s later: turns again", zw.dir > 0.0, "dir %.0f" % zw.dir)
	var zt := _pan(hit, Vector2(3250, 620), -1, p)
	p.position = Vector2(3200, 640)
	_step(zt, 3)
	_step(zt, 2)
	var tx0 := zt.position.x
	_step(zt, 20)
	_check("facing left: runs left, floor probe (-18, 6)", zt.dir == -1.0 and zt.position.x < tx0 - 40.0 and zt.p_floor_ofs == Vector2(-18, 6), "x %.1f" % zt.position.x)

	# 5. ledge: no floor ahead -> low leap (vy -120), lands in run; the first landing reverses
	var hit2 := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(200, 206):
		hit2.set_type(tx, 40, 3)
	for tx in range(206, 222):
		hit2.set_type(tx, 45, 3)
	p.position = Vector2(3200, 640)
	var zj := _pan(hit2, Vector2(3260, 620), 1, p)
	_step(zj, 3)
	_step(zj, 1)
	var leaped := false
	var vy_min := 0.0
	var back := false
	for i in 900:
		_step(zj, 1)
		if zj.state == EnemyDllFcPanther.S_LEAP:
			leaped = true
			vy_min = minf(vy_min, zj.vel.y)
		if leaped and zj.state == EnemyDllFcPanther.S_RUN:
			back = true
			break
	_check("ledge: low leap (state 2, vy starts -120) then run", leaped and back and vy_min <= -119.0, "vy_min %.0f" % vy_min)
	_step(zj, 2)
	_check("first run entry after a low leap reverses the direction", zj.turned_after_leap and zj.dir == -1.0, "dir %.0f" % zj.dir)

	# 6. Hard high leap: player 40..80 px above and |dx| < 60 in the same room (vy -250); normal mode never does it
	for mode in [false, true]:
		var zh := _pan(hit, Vector2(3250, 620), 1, p, mode)
		p.position = Vector2(3250 + 20, 640 - 60)
		_step(zh, 3)
		p.position = Vector2(3250 + 20, 640 - 60)
		var high := false
		var vy_h := 0.0
		for i in 12:
			_step(zh, 1)
			p.position = Vector2(zh.position.x + 20.0, zh.position.y - 60.0)
			if zh.state == EnemyDllFcPanther.S_HIGH:
				high = true
				vy_h = minf(vy_h, zh.vel.y)
		_check("high leap %s" % ("Hard: yes (vy -250 less one frame of gravity)" if mode else "normal: never"), high == mode and (not mode or vy_h <= -239.0), "high %s vy %.0f" % [high, vy_h])

	# 7. damaged in wait wakes it; death: state 4, gravity off, flame at (0, -8), removed
	p.position = Vector2(9000, 9000)
	var zd := _pan(hit, Vector2(3250, 620), 1, p)
	_step(zd, 3)
	zd.receive_hit(1.0)
	_step(zd, 2)
	_check("damaged in wait: -> run", zd.state == EnemyDllFcPanther.S_RUN, str(zd.state))
	zd.kill()
	_step(zd, 2)
	_check("death: state 4, velocity 0, part 0 hidden, flame child, gravity + probes off", zd.state == EnemyDllFcPanther.S_DYING and zd.vel == Vector2.ZERO and not zd.spr.visible and zd.fx != null and not zd.terrain.gravity_on and not zd.p_floor)
	_check("death: no hurt box", zd.boxes().is_empty())
	await create_timer(0.8).timeout
	_step(zd, 2)
	_check("flame ended: removed", zd.removed or zd.is_queued_for_deletion())
	_check("flame child is a child of the owner (frees with it)", zd.fx == null or zd.fx.get_parent() == zd)

	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
