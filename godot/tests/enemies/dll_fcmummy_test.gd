# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcmummy_test.gd   (docs/enemies/DLL_FCmummy.md)
# FCmummy states (wait / decide / pause / turn + throw / walk / throw / death) on EnemyDllBase, gravity off.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcmummy/fcmummy"
const DT := 1.0 / 60.0
var th := TestHarness.new(self)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _mummy(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcMummy:
	var z := EnemyDllFcMummy.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCmummy")}, target, hard)
	return z

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(190, 216):
		hit.set_type(tx, 40, 3)
	for ty in range(30, 40):
		hit.set_type(213, ty, 3)
		hit.set_type(190, ty, 3)
	var p := Node2D.new()
	root.add_child(p)
	p.position = Vector2(9000, 9000)
	th.check("stats row from EnemyParam04", StageObjects._dlc_stats("DLL_FCmummy") != null)
	var ca := CharacterAttack.new()
	var mm := _mummy(hit, Vector2(3250, 640), 1, p)
	th.check("re-hit floor 0.33 s (Load vt+0x2a4(0.33, 1), host 0x82254240): a 0.1 s weapon re-hit time is raised to 0.33, a 1 s one stays", mm.min_rehit == 0.33 and absf(ca._rehit_for(mm, 0.1) - 0.33) < 0.001 and absf(ca._rehit_for(mm, 1.0) - 1.0) < 0.001, "%s" % ca._rehit_for(mm, 0.1))
	mm.queue_free()

	# 1. spawn drop: +8 px per call until the floor; gravity stays off (Load never raises +0x229)
	var z := _mummy(hit, Vector2(3250, 640), 1, p)
	_step(z, 12)
	th.check("placed on the floor row: the drop's one call (+8 px, the airborne flag is still clear) is pushed out again by the base resolve, gravity stays ON (host default; the DLL never calls vt+0x28c)", absf(z.position.y - 640.0) <= 1.0 and z.terrain.gravity_on, "y %.2f" % z.position.y)
	var y0 := z.position.y
	_step(z, 30)
	th.check("y stays put", absf(z.position.y - y0) < 0.01, "y %.2f" % z.position.y)
	th.check("state 1: waits in anim 0 while the target is in another room", z.state == EnemyDllFcMummy.S_WAIT and z.spr.animation == "a000" and z.flags == 0x40000009 and z.terrain.registered, str(z.state))

	# 2. target in the room: decision -> pause 2 s (state 7) -> turn + throw 1 s (state 4) -> walk -> throw 1 s (state 5) -> decide (2) -> pause ...
	p.position = Vector2(z.position.x + 100.0, z.position.y - 20.0)
	th.check("the target is in the mummy's room", z._room(z.position) == z._room(p.position), "%d %d" % [z._room(z.position), z._room(p.position)])
	_step(z, 2)
	th.check("decided: state 7 (pause), queued state 4, walk time 0.5..2.0", z.state == EnemyDllFcMummy.S_PAUSE and z.next_state == EnemyDllFcMummy.S_TURN and z.walk_t >= 0.5 and z.walk_t <= 2.0, "%d %d %.2f" % [z.state, z.next_state, z.walk_t])
	_step(z, 60)
	th.check("1 s later still paused", z.state == EnemyDllFcMummy.S_PAUSE)
	_step(z, 65)
	th.check("after 2 s: state 4 (turn + throw), attack anim 2", z.state == EnemyDllFcMummy.S_TURN and z.spr.animation == "a002", str(z.state))
	th.check("turned to the picked direction", z.dir == z.turn_dir)
	_step(z, 50)
	th.check("no throw before 1 s", z.shots.is_empty() and z.state == EnemyDllFcMummy.S_TURN)
	_step(z, 12)
	th.check("throw after 1 s: one spec (type 0, id 0x4c, flags 0x4000000a, pos y - 24, power x 1.2), then walk (state 3, anim 1)", z.shots.size() == 1 and z.shots[0].id == 0x4c and z.shots[0].type == 0 and z.shots[0].flags == 0x4000000a and absf(z.shots[0].pos.y - (z.position.y - 24.0)) < 0.5 and z.state == EnemyDllFcMummy.S_WALK and z.spr.animation == "a001", "%d shots, state %d" % [z.shots.size(), z.state])
	th.check("walking at 50 px/s in its direction", absf(absf(z.vel.x) - 50.0) < 0.5 and signf(z.vel.x) == z.dir, str(z.vel))
	var wt := z.walk_t
	_step(z, int(wt * 60.0) + 4)
	th.check("walk time over: state 5 (throw), anim 2", z.state == EnemyDllFcMummy.S_THROW and z.spr.animation == "a002", str(z.state))
	_step(z, 64)
	th.check("second throw, then decide (state 2 -> pause again)", z.shots.size() == 2 and (z.state == EnemyDllFcMummy.S_DECIDE or z.state == EnemyDllFcMummy.S_PAUSE), "%d shots, state %d" % [z.shots.size(), z.state])
	_step(z, 3)
	th.check("state 2 decided: pause with a queued state 4", z.state == EnemyDllFcMummy.S_PAUSE and z.next_state == EnemyDllFcMummy.S_TURN, "%d %d" % [z.state, z.next_state])
	p.position = Vector2(9000, 9000)
	_step(z, 130)
	_step(z, 3)
	# target gone: the next decision (state 2 after the next throw) queues state 1; check via a fresh mummy below

	# 3. Hard: 100 px/s, 3 shots (0, -0.3, -0.6), pause 1.5 s
	p.position = Vector2(3350, 620)
	var zh := _mummy(hit, Vector2(3250, 640), 1, p, true)
	var g := 0
	while zh.state != EnemyDllFcMummy.S_PAUSE and g < 40:
		_step(zh, 1)
		g += 1
	var t := 0.0
	while zh.state != EnemyDllFcMummy.S_TURN and t < 3.0:
		_step(zh, 1)
		t += DT
	th.check("Hard: pause 1.5 s", absf(t - 1.5) < 0.1, "t %.2f" % t)
	_step(zh, 62)
	th.check("Hard: three specs with the table velocities", zh.shots.size() == 3 and zh.shots[1].vel == Vector2(1.0, -0.3) and zh.shots[2].vel == Vector2(1.0, -0.6), str(zh.shots.size()))
	th.check("each spec builds a DllShotSoulFcMummy (power ATK x 1.2, Hard velocities in the move)", zh.shot_nodes.size() == 3 and zh.shot_nodes.all(func(n): return is_instance_valid(n) and absf(n.atk - float(zh.atk) * 1.2) < 0.01) and zh.shot_nodes[2].move.y < 0.0)
	th.check("Hard: walks 100 px/s, walk time rand(0.3, 1.5)", absf(absf(zh.vel.x) - 100.0) < 0.5 and zh.walk_t >= 0.3 and zh.walk_t <= 1.5, "%s %.2f" % [zh.vel, zh.walk_t])

	# 4. wall / ledge ahead during the walk: turns round
	p.position = Vector2(9000, 9000)
	var zw := _mummy(hit, Vector2(3395, 640), 1, p)
	_step(zw, 14)
	zw.state = EnemyDllFcMummy.S_WALK
	zw.entered = false
	zw.walk_t = 5.0
	zw.dir = 1.0
	var turned := false
	for i in 200:
		_step(zw, 1)
		if zw.dir < 0.0:
			turned = true
			break
	th.check("wall ahead: turns round", turned, "x %.1f" % zw.position.x)
	var hit2 := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(200, 206):
		hit2.set_type(tx, 40, 3)
	var zl := _mummy(hit2, Vector2(3280, 640), 1, p)
	_step(zl, 14)
	zl.state = EnemyDllFcMummy.S_WALK
	zl.entered = false
	zl.walk_t = 9.0
	zl.dir = 1.0
	zl._turn(1.0)
	var turned2 := false
	for i in 300:
		_step(zl, 1)
		if zl.dir < 0.0:
			turned2 = true
			break
	th.check("ledge ahead: turns round before falling", turned2 and absf(zl.position.y - 640.0) < 12.0, "x %.1f y %.1f" % [zl.position.x, zl.position.y])

	# 5. a hit does not change the state; death: state 6 from any state, flame (FCcommon anim 4) child, removed at its end
	var zd := _mummy(hit, Vector2(3250, 640), 1, p)
	_step(zd, 14)
	var s0 := zd.state
	zd.receive_hit(1.0)
	_step(zd, 2)
	th.check("damaged: state unchanged", zd.state == s0, str(zd.state))
	zd.kill()
	_step(zd, 2)
	th.check("death: state 6, v 0, part 0 hidden, flame child anim 4 at (0, -24)", zd.state == EnemyDllFcMummy.S_DYING and zd.vel == Vector2.ZERO and not zd.spr.visible and zd.fx != null and zd.fx.animation == "a004" and zd.fx_off == Vector2(0.0, -24.0))
	th.check("death: no hurt box", zd.boxes().is_empty())
	th.check("death entry: gravity off (vt+0x28c)", not zd.terrain.gravity_on)
	var zf := _mummy(hit, Vector2(3250, 640), 1, p)
	_step(zf, 14)
	zf.kill()
	_step(zf, 2)
	var y_dead := zf.position.y
	for tx in range(150, 230):   # remove the floor row under the dying mummy
		hit.set_type(tx, 40, 0)
	_step(zf, 30)
	th.check("death: floor removed -> the dying mummy stays where it died", absf(zf.position.y - y_dead) < 0.01, "%.2f -> %.2f" % [y_dead, zf.position.y])
	await create_timer(1.6).timeout
	_step(zd, 2)
	th.check("flame ended: removed, child freed", zd.removed or zd.is_queued_for_deletion())

	th.finish()
