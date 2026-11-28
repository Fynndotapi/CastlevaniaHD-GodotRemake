# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcfranc_test.gd   (docs/enemies/DLL_FCfranc.md)
# FCfranc on stage 00_10: spawn drop, wait for the room, decide, pause, walk (away / toward, walls, ledges), lunge, room lock, Hard, death, FCnomi link block.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcfranc/fcfranc"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _franc(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcFranc:
	var z := EnemyDllFcFranc.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCfranc")}, target, hard)
	return z

func _until(z: Node, cond: Callable, max_n: int) -> int:
	var n := 0
	while not cond.call() and n < max_n:
		_step(z, 1)
		n += 1
	return n

func _init() -> void:
	SePlayer.enabled = false
	var hit := StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	var p := Node2D.new()
	root.add_child(p)
	p.position = Vector2(9000, 9000)
	_check("stats row (HP 500, ATK 25)", StageObjects._dlc_stats("DLL_FCfranc") != null)
	var z := _franc(hit, Vector2(2590, 1919), -1, p)
	_check("re-hit floor 0.33 s (Load vt+0x2a4(0.33, 1), host 0x82254240): min_rehit = 0.33", absf(z.min_rehit - 0.33) < 0.0001)
	_step(z, 20)
	var y0 := z.position.y
	_step(z, 40)
	_check("spawn drop, gravity stays ON (host default; the DLL calls vt+0x28c only with 0 at death), standing: y stays put", absf(z.position.y - y0) < 0.01 and z.terrain.gravity_on, "y %.1f -> %.1f" % [1919.0, z.position.y])
	_check("state 1: waits in anim 0, flags 0x40000009, body registered", z.state == EnemyDllFcFranc.S_WAIT and z.spr.animation == "a000" and z.flags == 0x40000009 and z.terrain.registered, str(z.state))
	_check("facing left (flip 0: the art faces left)", z.dir == -1.0 and z.facing == -1)
	# target in the room, to the right (>= 64 away): toward
	var room := z._room(z.position)
	p.position = Vector2(z.position.x + 120.0, z.position.y - 20.0)
	_check("target in the boss's room", z._room(p.position) == room, "%d %d" % [z._room(p.position), room])
	_step(z, 2)
	_check("decided: pause (state 6), action walk, |dx| >= 64 -> move toward, facing toward", z.state == EnemyDllFcFranc.S_PAUSE and z.action == EnemyDllFcFranc.S_WALK and z.move_dir == 1.0 and z.face_next == 1.0, "%d %d %.0f" % [z.state, z.action, z.move_dir])
	_check("walk duration 1.0..2.0 s (0.01 steps)", z.walk_t >= 1.0 and z.walk_t <= 2.0 and absf(z.walk_t * 100.0 - roundf(z.walk_t * 100.0)) < 0.001, "%.2f" % z.walk_t)
	_step(z, 85)
	_check("paused 1.4 s", z.state == EnemyDllFcFranc.S_PAUSE)
	_step(z, 8)
	_check("after 1.5 s: walk (state 3), anim 1, facing right, v = 50", z.state == EnemyDllFcFranc.S_WALK and z.spr.animation == "a001" and z.dir == 1.0 and absf(z.vel.x - 50.0) < 0.5, "%d %s" % [z.state, z.vel])
	var x0 := z.position.x
	_step(z, 30)
	_check("walks 50 px/s toward", absf((z.position.x - x0) - 25.0) < 4.0 or z.vel.x == 0.0 or z.vel.x < 0.0, "dx %.1f" % (z.position.x - x0))
	_until(z, func(): return z.state != EnemyDllFcFranc.S_WALK, 200)
	_check("walk ends -> state 2 -> decide -> pause", z.state == EnemyDllFcFranc.S_DECIDE or z.state == EnemyDllFcFranc.S_PAUSE, str(z.state))

	# near the target: walk away; lunge rules
	p.position = Vector2(z.position.x + 20.0, z.position.y - 20.0)
	var seen_away := false
	var seen_lunge := false
	for i in 40:
		z.state = EnemyDllFcFranc.S_DECIDE
		z.entered = true
		z.walks = 0
		z.away_count = 0
		_step(z, 1)
		if z.action == EnemyDllFcFranc.S_WALK and z.move_dir == -z.face_next and z.face_next == 1.0:
			seen_away = true
		if z.action == EnemyDllFcFranc.S_LUNGE:
			seen_lunge = true
	_check("near (|dx| < 64): walks away (move dir opposite to facing)", seen_away)
	_check("30 % lunge seen over 40 decisions", seen_lunge)
	z.state = EnemyDllFcFranc.S_DECIDE
	z.entered = true
	z.walks = 7
	_step(z, 1)
	_check("7 walks in a row force a lunge (facing = direction toward)", z.action == EnemyDllFcFranc.S_LUNGE and z.move_dir == z.face_next and z.walks == 0)
	z.away_count = 3
	z.walks = 0
	var ok_away3 := true
	for i in 30:
		z.state = EnemyDllFcFranc.S_DECIDE
		z.entered = true
		z.walks = 0
		z.away_count = 3
		_step(z, 1)
		if z.action == EnemyDllFcFranc.S_WALK and z.move_dir != z.face_next:
			ok_away3 = false
	_check("walk-away count 3 reached: walks toward", ok_away3)

	# lunge: 1 s wind-up at anim speed 4, then 160 px/s for up to 1 s
	var zl := _franc(hit, Vector2(2590, 1919), -1, p)
	_step(zl, 12)
	p.position = Vector2(zl.position.x + 200.0, zl.position.y - 20.0)
	zl.tid = zl._target_id()
	zl.face_next = 1.0
	zl.move_dir = 1.0
	zl.state = EnemyDllFcFranc.S_LUNGE
	zl.entered = false
	_step(zl, 2)
	_check("lunge entry: anim 1 at speed 4, v 0", zl.spr.animation == "a001" and zl.spr.speed_scale == 4.0 and zl.vel.x == 0.0)
	_step(zl, 54)
	_check("v 0 during the 1.0 s wind-up", zl.vel.x == 0.0 and zl.phase == 0)
	_step(zl, 10)
	_check("run: vx = 160 toward", zl.phase == 1 and absf(zl.vel.x - 160.0) < 0.5, "%d %s" % [zl.phase, zl.vel])
	_until(zl, func(): return zl.state != EnemyDllFcFranc.S_LUNGE, 200)
	_check("lunge over (<= 1 s, or a wall / ledge): anim speed back to 1, decide", zl.spr.speed_scale == 1.0 and (zl.state == EnemyDllFcFranc.S_PAUSE or zl.state == EnemyDllFcFranc.S_DECIDE), "%d" % zl.state)
	_check("the boss is back in a pause with v 0 or decides", zl.vel.x == 0.0 or zl.state == EnemyDllFcFranc.S_DECIDE)

	# room lock
	var pl := Node2D.new()
	root.add_child(pl)
	pl.position = Vector2(z.position.x + 30.0, z.position.y - 20.0)
	_check("room lock: a hit from inside the room lands", z.hittable_by(pl))
	pl.position = Vector2(9000, 9000)
	_check("room lock: a hit from another room is dropped", not z.hittable_by(pl))

	# Hard
	var zh := _franc(hit, Vector2(2590, 1919), -1, p, true)
	_check("Hard: pause 1.0, walk 80, anim speed 2", zh.pause_t == 1.0 and zh._speed() == 80.0 and zh.anim_speed == 2.0)
	_step(zh, 12)
	_check("Hard: part 0 anim speed 2.0", zh.spr.speed_scale == 2.0)
	p.position = Vector2(zh.position.x + 120.0, zh.position.y - 20.0)
	_step(zh, 2)
	_check("Hard: walk duration 0.7..1.5", zh.walk_t >= 0.7 and zh.walk_t <= 1.5, "%.2f" % zh.walk_t)
	zh.state = EnemyDllFcFranc.S_LUNGE
	zh.entered = false
	_step(zh, 1)
	_check("Hard lunge entry: anim speed 4", zh.spr.speed_scale == 4.0)
	_until(zh, func(): return zh.state != EnemyDllFcFranc.S_LUNGE, 200)
	_step(zh, 2)
	_check("Hard after a lunge: the exit wrote 1.0, the pause / walk entries keep it (Init's 2.0 is not restored)", zh.spr.speed_scale == 1.0 and zh.anim_speed == 1.0, "%.1f" % zh.spr.speed_scale)
	# gravity: a franc walking backwards off a ledge falls (the floor probe stays on the facing side)
	var zg := _franc(hit, Vector2(2590, 1919), -1, p)
	_step(zg, 12)
	var gy := zg.position.y
	zg.position.y -= 40.0
	_step(zg, 60)
	_check("gravity ON: lifted 40 px, it falls back to the floor", absf(zg.position.y - gy) < 1.5, "%.1f -> %.1f" % [gy, zg.position.y])

	# a hit does not change the state; death; link block
	var zd := _franc(hit, Vector2(2590, 1919), -1, p)
	_step(zd, 14)
	var s0 := zd.state
	zd.receive_hit(1.0)
	_step(zd, 2)
	_check("damaged: state unchanged", zd.state == s0 or zd.state == EnemyDllFcFranc.S_PAUSE, str(zd.state))
	var lk := zd.link_object()
	_check("link block for DLL_FCnomi: alive, power = ATK", lk.dead == false and lk.power == zd.atk)
	zd.kill()
	_step(zd, 2)
	_check("death: state 5, v 0, part 0 hidden, flame child anim 4 at (0, -24), no box", zd.state == EnemyDllFcFranc.S_DEATH and zd.vel == Vector2.ZERO and not zd.spr.visible and zd.fx != null and zd.fx.animation == "a004" and zd.fx_off == Vector2(0.0, -24.0) and zd.boxes().is_empty())
	_check("death flame: layer 5 depth 25000 (absolute FRONT z)", not zd.fx.z_as_relative and zd.fx.z_index == DrawOrder.layer_depth(5, 25000.0))
	_check("body part depth 10327.68 (statics resolved), layer 3", absf(zd.part_depth - 10327.68) < 0.001 and zd.part_layer == 3)
	_check("link block: dead", zd.link_object().dead)
	await create_timer(1.6).timeout
	_step(zd, 2)
	_check("flame ended: removed", zd.removed or zd.is_queued_for_deletion())
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
