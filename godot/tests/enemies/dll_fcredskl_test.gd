# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcredskl_test.gd   (docs/enemies/DLL_FCredskl.md)
# FCredskl: bone pile -> revive -> hops toward the player -> collapse when unaware; death anim, Reset revives it at its death spot at once (prev state 4).
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcskl/fcskl"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _red(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcRedSkl:
	var z := EnemyDllFcRedSkl.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCredskl")}, target, hard)
	return z

func _until(z: EnemyDllFcRedSkl, cond: Callable, n: int) -> int:
	for i in n:
		z._physics_process(DT)
		if cond.call():
			return i
	return -1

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
	_check("stats row (HP / ATK from EnemyParam04)", StageObjects._dlc_stats("DLL_FCredskl") != null)

	var z := _red(hit, Vector2(3250, 620), 1, p)
	_step(z, 3)
	_check("first frames: on the floor row, state 0 (pile), anim 5 held", absf(z.position.y - 640.0) <= 1.5 and z.state == EnemyDllFcRedSkl.S_PILE and z.spr.animation == "a005" and z.anim_speed == 0.0, "y %.2f s %d" % [z.position.y, z.state])
	_check("pile has no box (frame 5: boxes empty)", z.boxes().is_empty())
	p.position = Vector2(3250 + 80, 640)
	_step(z, 2)
	_check("dx 80: no wake", z.state == EnemyDllFcRedSkl.S_PILE)
	p.position = Vector2(3250 + 79, z.position.y - 63)   # relative to the resting y (641: the exact snap rect puts the feet 1 px lower than the old INFERRED one)
	_step(z, 2)
	_check("dx 79, dy 63: revive (state 1)", z.state == EnemyDllFcRedSkl.S_REVIVE, str(z.state))
	var n := _until(z, func() -> bool: return z.state == EnemyDllFcRedSkl.S_ACTIVE, 120)
	_check("revive anim 5 = 26 ticks (0.43 s), then active", n >= 20 and n <= 32, "frames %d" % n)
	_step(z, 1)
	_check("active: hops at once toward the player (vx +50, vy 64 start)", z.sub == 1 and z.dir == 1.0 and absf(z.vel.x - 50.0) < 0.5, str(z.vel))
	var x0 := z.position.x
	var m := _until(z, func() -> bool: return z.sub == 0, 120)
	_check("hop lasts the 0.4 s anim = ~20 px", m >= 20 and m <= 30 and absf(z.position.x - x0 - 20.0) < 5.0, "frames %d dx %.1f" % [m, z.position.x - x0])
	_check("stays on the floor", absf(z.position.y - 640.0) <= 2.5, "y %.1f" % z.position.y)
	_check("after the hop: still, wait 1 s", z.vel == Vector2.ZERO and z.sub == 0)
	_step(z, 50)
	_check("1 s later (not yet): still waiting", z.sub == 0)
	_step(z, 14)
	_check("period over: next hop", z.sub == 1)

	# Hard: vx 100, anim speed 2, period 0.2
	var zh := _red(hit, Vector2(3200, 620), 1, p, true)
	_step(zh, 3)
	p.position = Vector2(3230, 640)
	_until(zh, func() -> bool: return zh.state == EnemyDllFcRedSkl.S_ACTIVE, 120)
	_step(zh, 1)
	_check("Hard: vx 100, anim speed 2.0", zh.sub == 1 and absf(zh.vel.x - 100.0) < 0.5 and absf(zh.anim_speed - 2.0) < 0.01, str(zh.vel))

	# wall: hops right into the wall column x 3408 -> turns
	var zw := _red(hit, Vector2(3380, 620), 1, p)
	_step(zw, 3)
	p.position = Vector2(3395, 640)
	_until(zw, func() -> bool: return zw.state == EnemyDllFcRedSkl.S_ACTIVE, 120)
	p.position = Vector2(3500, 640)
	var turned := false
	for i in 600:
		_step(zw, 1)
		if zw.dir < 0.0:
			turned = true
			break
	_check("wall ahead: turns around", turned, "x %.1f" % zw.position.x)

	# collapse: player in another room for 5 s -> state 3 (anim 4) -> pile
	p.position = Vector2(9000, 9000)
	_step(z, 60 * 6)
	_check("unaware > 5 s: collapse (state 3 or already the pile)", z.state == EnemyDllFcRedSkl.S_COLLAPSE or z.state == EnemyDllFcRedSkl.S_PILE, str(z.state))
	_step(z, 130)
	_check("collapse anim 4 over (107 ticks): pile again", z.state == EnemyDllFcRedSkl.S_PILE and z.spr.animation == "a005", "s %d" % z.state)

	# death: hit kill while active -> state 4, die anim, removed; reset revives at the death spot, prev 4 -> revive at once
	var zd := _red(hit, Vector2(3250, 620), 1, p)
	_step(zd, 3)
	p.position = Vector2(3290, 640)
	_until(zd, func() -> bool: return zd.state == EnemyDllFcRedSkl.S_ACTIVE, 120)
	_step(zd, 5)
	var died_at := zd.position
	zd.receive_hit(9999.0)
	_step(zd, 2)
	_check("death: state 4, anim 4 (die frames)", zd.state == EnemyDllFcRedSkl.S_DYING and zd.spr.animation == "a004" and zd.saved_ok)
	var k := _until(zd, func() -> bool: return zd.removed, 300)
	_check("die anim ends (6 + 10 + 91 ticks): removed", k > 90 and k < 130, "frames %d" % k)
	p.position = Vector2(9000, 9000)
	zd.spawn_pos = Vector2(3250, 620)
	zd.position = Vector2(3333, 620)   # the zone's respawn placement: the DLL Reset puts it back at the death spot
	zd.reset()
	_check("reset: at the death spot, state 0, alive, prev state 4", zd.position == zd.saved_pos and absf(zd.saved_pos.x - died_at.x) < 4.0 and zd.state == EnemyDllFcRedSkl.S_PILE and zd.hp > 0.0 and not zd.removed and zd.prev_state == EnemyDllFcRedSkl.S_DYING)
	_step(zd, 3)
	_check("revives at once although the player is far", zd.state == EnemyDllFcRedSkl.S_REVIVE or zd.state == EnemyDllFcRedSkl.S_ACTIVE, str(zd.state))
	for c in root.get_children():
		if c != p: c.queue_free()
	await process_frame
	await process_frame
	_check("no node left behind", root.get_children().size() == 1, str(root.get_child_count()))
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
