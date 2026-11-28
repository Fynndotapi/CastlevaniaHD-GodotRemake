# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fclance_test.gd   (docs/enemies/DLL_FClance.md)
# FClance states (patrol / chase / death) on EnemyDllBase.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcarmor/fcarmor"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _lance(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcLance:
	var z := EnemyDllFcLance.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FClance")}, target, hard)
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
	_check("stats row from EnemyParam04", StageObjects._dlc_stats("DLL_FClance") != null)

	# 1. drop, patrol from the start at 30 px/s in the set.dat facing, anim 0
	var z := _lance(hit, Vector2(3250, 640), -1, p)
	_step(z, 3)
	_check("spawn quirk: the drop's last call puts it 8 px into the floor before the first Think, the floor probe reads none, the first update turns it round (set.dat facing -1 -> walks right)", z.dir == 1.0)
	_check("on the floor row (y 640), state 0 (patrol), body registered, flags 0x40000009", absf(z.position.y - 640.0) <= 1.0 and z.state == EnemyDllFcLance.S_PATROL and z.terrain.registered and z.flags == 0x40000009, "y %.2f" % z.position.y)
	_check("anim 0 (walk), walking right: vx +30", z.spr.animation == "a000" and z.dir == 1.0 and absf(z.vel.x - 30.0) < 0.5, str(z.vel))
	var x0 := z.position.x
	_step(z, 60)
	_check("walks 30 px/s (1 s = ~30 px)", absf((z.position.x - x0) - 30.0) < 5.0, "dx %.1f" % (z.position.x - x0))
	# turns every 3..5 s
	var turned_at := -1.0
	var t := 0.0
	var d0 := z.dir
	for i in 400:
		_step(z, 1)
		t += DT
		if z.dir != d0:
			turned_at = t
			break
	_check("turns round after rand(3, 5) s of patrol (minus the 1 s walked)", turned_at > 1.9 and turned_at < 4.2, "t %.2f" % turned_at)

	# 2. alert box: same room, |dx| < 128 and the target point 0..48 px above the feet -> chase
	var za := _lance(hit, Vector2(3250, 640), 1, p)
	_step(za, 3)
	p.position = Vector2(3250 + 128, 640 - 20)
	_step(za, 2)
	_check("dx 128: stays patrol", za.state == EnemyDllFcLance.S_PATROL)
	p.position = Vector2(3250 + 127, 640 - 49)
	_step(za, 2)
	_check("dy 49 above: stays patrol", za.state == EnemyDllFcLance.S_PATROL)
	p.position = Vector2(3250 + 100, 640 - 20)
	_step(za, 2)
	_check("dx 100, 20 px above: chase", za.state == EnemyDllFcLance.S_CHASE, str(za.state))

	# 3. chase: re-aims every 1 s toward the player; Hard 60 px/s
	za.dir = -1.0
	za.facing = -1
	za.vel.x = -30.0
	p.position = Vector2(3250 + 100, 640 - 20)
	_step(za, 62)
	_check("chase re-aims toward the player after 1 s (dir 1)", za.dir == 1.0 and absf(za.vel.x - 30.0) < 0.5, "dir %.0f vx %.1f" % [za.dir, za.vel.x])
	var zh := _lance(hit, Vector2(3250, 640), 1, p, true)
	_step(zh, 3)
	_check("Hard: 60 px/s", absf(zh.vel.x - 60.0) < 0.5, str(zh.vel))

	# 4. lost: 5 s outside the alert box -> back to patrol
	p.position = Vector2(9000, 9000)
	_step(za, 60 * 5 + 20)
	_check("5 s out of the box: back to patrol", za.state == EnemyDllFcLance.S_PATROL, str(za.state))

	# 5. wall / ledge: turns round
	var zw := _lance(hit, Vector2(3395, 640), 1, p)
	_step(zw, 3)
	var turned := false
	for i in 120:
		_step(zw, 1)
		if zw.dir < 0.0:
			turned = true
			break
	_check("wall ahead: turns round", turned, "x %.1f" % zw.position.x)
	var hit2 := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(200, 206):
		hit2.set_type(tx, 40, 3)
	var zl := _lance(hit2, Vector2(3280, 640), 1, p)
	_step(zl, 3)
	var turned2 := false
	for i in 200:
		_step(zl, 1)
		if zl.dir < 0.0:
			turned2 = true
			break
	_check("ledge ahead: turns round before falling", turned2 and zl.position.y < 650.0, "x %.1f y %.1f" % [zl.position.x, zl.position.y])

	# 6. hit in patrol -> chase; death: state 2, flame, removed
	var zd := _lance(hit, Vector2(3250, 640), 1, p)
	_step(zd, 3)
	zd.receive_hit(1.0)
	_step(zd, 2)
	_check("damaged in patrol: -> chase", zd.state == EnemyDllFcLance.S_CHASE, str(zd.state))
	zd.kill()
	_step(zd, 2)
	_check("death: state 2, v 0, part 0 hidden, flame child, gravity + probes off", zd.state == EnemyDllFcLance.S_DYING and zd.vel == Vector2.ZERO and not zd.spr.visible and zd.fx != null and not zd.terrain.gravity_on)
	_check("death: no hurt box", zd.boxes().is_empty())
	await create_timer(0.8).timeout
	_step(zd, 2)
	_check("flame ended: removed", zd.removed or zd.is_queued_for_deletion())

	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
