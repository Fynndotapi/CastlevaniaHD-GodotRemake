# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcaxe_test.gd   (docs/enemies/DLL_FCaxe.md)
# FCaxe states (wait / patrol + throw / death) on EnemyDllBase + the thrown boomerang axe (DllShotAxe).
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcarmor/fcarmor"
const DT := 1.0 / 60.0
var fails := 0
var shots: Array = []

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _axe(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcAxe:
	var z := EnemyDllFcAxe.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	z.spawn_shot = func(s) -> void:
		root.add_child(s)
		shots.append(s)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCaxe")}, target, hard)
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
	_check("stats row from EnemyParam04", StageObjects._dlc_stats("DLL_FCaxe") != null)

	# 1. drop + wait; wake: same room, |dx| < 256, |dy| < 256
	var z := _axe(hit, Vector2(3250, 620), 1, p)
	_step(z, 3)
	_check("on the floor row (y 640), state 0, body registered, flags default 0x40000009", absf(z.position.y - 640.0) <= 1.0 and z.state == EnemyDllFcAxe.S_WAIT and z.terrain.registered and z.flags == 0x40000009, "y %.2f" % z.position.y)
	_check("anim 1 (axe walk) looped from Load", z.spr.animation == "a001")
	p.position = Vector2(3250 + 256, 640)
	_step(z, 2)
	_check("dx 256: stays", z.state == EnemyDllFcAxe.S_WAIT)
	p.position = Vector2(3250 + 255, 640 - 40)
	_step(z, 2)
	_check("dx 255, dy 40: wakes -> patrol", z.state == EnemyDllFcAxe.S_PATROL, str(z.state))

	# 2. patrol: pause 0.2 s then walk 0.2 s at 40 px/s toward a player beyond 96 px; faces the player each update
	p.position = Vector2(3250 + 200, 640)
	_step(z, 30)
	_check("faces the player (dir 1, flip)", z.dir == 1.0 and z.facing == 1)
	var seen_walk := false
	var x0 := z.position.x
	for i in 90:
		_step(z, 1)
		if z.sub == 1:
			seen_walk = true
			_step(z, 1)
			_check("walk right at 40 px/s", absf(z.vel.x - 40.0) < 0.5)
			break
	_check("walks toward a far player", seen_walk and z.mv == 1.0)
	_step(z, 60)
	_check("moved toward the player", z.position.x > x0)
	var zr := _axe(hit, Vector2(3250, 620), 1, p)
	p.position = Vector2(3250 + 50, 640)
	_step(zr, 3)
	var left_walk := false
	for i in 120:
		_step(zr, 1)
		if zr.sub == 2:
			left_walk = true
			_step(zr, 1)
			break
	_check("player 50 px ahead: retreats (walk left, vx -40)", left_walk and zr.mv == -1.0 and absf(zr.vel.x + 40.0) < 0.5)

	# 3. throw: period 5 s, axe at (x, y - 5 or y - 23), flags 0x4000002a
	shots.clear()
	var zt := _axe(hit, Vector2(3250, 620), 1, p)
	p.position = Vector2(3250 + 150, 640)
	_step(zt, 3)
	_step(zt, 2)
	zt.throw_t = 4.99
	_step(zt, 2)
	_check("throws one axe when the timer passes 5 s", shots.size() == 1, str(shots.size()))
	var a: DllShotAxe = shots[0]
	var hy := zt.position.y - a.position.y
	_check("axe height 5 or 23 above the feet, dir 1, flags 0x4000002a, power = ATK", (absf(hy - 5.0) < 1.0 or absf(hy - 23.0) < 1.0) and a.dir == 1.0 and a.flags == 0x4000002a and a.atk == zt.atk, "hy %.1f" % hy)

	# 4. the axe alone: out 1.6 s at 80, decelerate 0.3 s, return at -80, caught at the owner
	var ow := Node2D.new()
	ow.position = Vector2(3000, 640)
	root.add_child(ow)
	var ax := DllShotAxe.make(Vector2(3000, 635), false, 10.0, ow, func() -> bool: return false, RandomNumberGenerator.new())
	root.add_child(ax)
	_step(ax, 5)
	_check("state 0: vx +80", ax.state == 0 and absf(ax.vel.x - 80.0) < 0.5)
	_step(ax, 96)
	_check("after 1.6 s: ~128 px out, state 1", absf(ax.position.x - 3000.0 - 128.0) < 6.0 and ax.state == 1, "x %.1f s %d" % [ax.position.x, ax.state])
	_step(ax, 19)
	_check("0.3 s later: state 2, vx -80", ax.state == 2 and absf(ax.vel.x + 80.0) < 2.0, "s %d vx %.1f" % [ax.state, ax.vel.x])
	var caught := false
	for i in 400:
		_step(ax, 1)
		if ax.dead:
			caught = true
			break
	_check("returns and is caught at the owner (removed, no flame)", caught and ax.position.x < 3006.0 and ax.fx == null, "x %.1f" % ax.position.x)
	var flag := [false]
	var ax2 := DllShotAxe.make(Vector2(3000, 635), false, 10.0, ow, func() -> bool: return flag[0], RandomNumberGenerator.new())
	root.add_child(ax2)
	_step(ax2, 130)
	flag[0] = true
	_step(ax2, 400)
	_check("owner dead: passes the owner without being caught", not ax2.dead and ax2.position.x < 2900.0, "x %.1f s %d" % [ax2.position.x, ax2.state])
	_step(ax2, 71)
	_check("10 s life: pop (hit box off, flame part 1)", ax2.state >= 4 and not ax2.harmful and ax2.fx != null, "s %d" % ax2.state)
	var ax3 := DllShotAxe.make(Vector2(3000, 300), false, 10.0, ow, func() -> bool: return false, RandomNumberGenerator.new())
	root.add_child(ax3)
	_step(ax3, 3)
	_check("hit box 9 x 9, flag bit 3 (breakable)", ax3.hit_rects().size() == 1 and ax3.hurt_rect().size == Vector2(9, 9) and (ax3.flags & 8) != 0)
	ax3.take_player_hit(5.0, 0, Vector2.ZERO)
	_check("a player attack: hit box off at once", ax3.hit_rects().is_empty())
	_step(ax3, 2)
	_check("pops (state >= 4, flame child)", ax3.state >= 4 and ax3.fx != null, "s %d" % ax3.state)
	await create_timer(0.8).timeout
	if is_instance_valid(ax3):
		_step(ax3, 3)
	_check("flame ended: shot freed", not is_instance_valid(ax3) or ax3.dead or ax3.is_queued_for_deletion())

	# 5. wall: blocked -> the other direction next
	var zw := _axe(hit, Vector2(3395, 620), 1, p)
	p.position = Vector2(3500, 640)
	_step(zw, 3)
	var flipped := false
	for i in 400:
		_step(zw, 1)
		if zw.mv < 0.0:
			flipped = true
			break
	_check("wall ahead: next walk goes the other way", flipped, "mv %.0f pick %d x %.1f" % [zw.mv, zw.pick, zw.position.x])

	# 6. lost timer: out of the zone 5 s -> state 0
	var zl := _axe(hit, Vector2(3250, 620), 1, p)
	p.position = Vector2(3260, 640)
	_step(zl, 6)
	_check("awake near the player", zl.state == EnemyDllFcAxe.S_PATROL)
	p.position = Vector2(9000, 9000)
	_step(zl, 60 * 5 + 20)
	_check("5 s away: back to wait", zl.state == EnemyDllFcAxe.S_WAIT, str(zl.state))

	# 7. hit wakes it; death: flag +0x44e8, flame, removed
	var zd := _axe(hit, Vector2(3250, 620), 1, p)
	_step(zd, 3)
	zd.receive_hit(1.0)
	_step(zd, 2)
	_check("damaged in wait: -> patrol", zd.state == EnemyDllFcAxe.S_PATROL, str(zd.state))
	zd.kill()
	_step(zd, 2)
	_check("death: state 2, v 0, part 0 hidden, flame child, gravity + probes off, owner flag set", zd.state == EnemyDllFcAxe.S_DYING and zd.vel == Vector2.ZERO and not zd.spr.visible and zd.fx != null and not zd.terrain.gravity_on and zd.owner_flag)
	await create_timer(0.8).timeout
	_step(zd, 2)
	_check("flame ended: removed", zd.removed or zd.is_queued_for_deletion())

		# hit slots (read 2026-11-15): tile -> vt+0x38 pops; player contact -> vt+0x44 = blr (flies on)
	var ta := DllShotAxe.make(Vector2(100, 100), false, 10.0, null, Callable(), RandomNumberGenerator.new())
	ta.is_solid = func(p: Vector2) -> bool: return p.x >= 120.0
	root.add_child(ta)
	for i in 30: ta._physics_process(1.0 / 60.0)
	_check("axe: a solid tile at its point pops it (vt+0x38)", ta.state >= 3, str(ta.state))
	_check("axe: player contact does nothing (vt+0x44 = blr): no on_player_hit", not ta.has_method("on_player_hit"))
	ta.queue_free()
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
